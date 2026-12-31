//
//  RealElement+Interpolation.swift
//  MUSE
//
//  Polynomial (Horner/vDSP), Chebyshev (SIMD Clenshaw), table interpolation,
//  periodic wavetable lookup, and Fritsch–Carlson monotone cubic Hermite splines.
//

import Darwin
import MKL
import simd

// MARK: - Generic Helpers & Convenience Aliases on RealElement

extension RealElement {
    /// Convenience alias accepting `ascendingCoeffs:` label for $c_0 + c_1 x + \dots + c_P x^P$.
    @inlinable @inline(__always) @_transparent
    public static func EvaluatePolynomialAscending(
        ascendingCoeffs: UnsafePointer<Self>, coeffInc: Int, degree: Int,
        x: UnsafePointer<Self>, inc incx: Int,
        y: UnsafeMutablePointer<Self>, inc incy: Int,
        length: Int
    ) {
        EvaluatePolynomialAscending(coeffs: ascendingCoeffs, coeffInc: coeffInc, degree: degree,
                                    x: x, inc: incx, y: y, inc: incy, length: length)
    }

    @inlinable
    package static func _computeMonotoneCubicSlopesGeneric(
        xs: UnsafePointer<Self>,
        ys: UnsafePointer<Self>,
        slopes: UnsafeMutablePointer<Self>,
        count: Int
    ) {
        guard count > 0 else { return }
        switch count {
        case 1:
            slopes[0] = .zero
            return
        case 2:
            let h = xs[1] - xs[0]
            let secant = (h != .zero) ? ((ys[1] - ys[0]) / h) : .zero
            slopes[0] = secant
            slopes[1] = secant
            return
        default:
            break
        }

        let segCount = count - 1
        withUnsafeTemporaryAllocation(of: Self.self, capacity: 2 * segCount) { buf in
            let h = buf.baseAddress.unsafelyUnwrapped
            let delta = h.advanced(by: segCount)

            for k in 0..<segCount {
                let hk = xs[k + 1] - xs[k]
                h[k] = hk
                delta[k] = (hk != .zero) ? ((ys[k + 1] - ys[k]) / hk) : .zero
            }

            // Interior knots: Brodlie / Fritsch–Butland weighted harmonic mean
            let two = Self(2)
            let three = Self(3)
            let nine = Self(9)
            for k in 1..<segCount {
                let d0 = delta[k - 1]
                let d1 = delta[k]
                if d0 == .zero || d1 == .zero || ((d0 > .zero) != (d1 > .zero)) {
                    slopes[k] = .zero
                } else {
                    let h0 = h[k - 1]
                    let h1 = h[k]
                    let w1 = two * h1 + h0
                    let w2 = h1 + two * h0
                    slopes[k] = (w1 + w2) / (w1 / d0 + w2 / d1)
                }
            }

            // Shape-preserving 3-point endpoint slopes
            do {
                let h0 = h[0], h1 = h[1]
                let d0 = delta[0], d1 = delta[1]
                var m0 = ((two * h0 + h1) * d0 - h0 * d1) / (h0 + h1)
                if d0 == .zero || ((m0 > .zero) != (d0 > .zero)) {
                    m0 = .zero
                } else if ((d0 > .zero) != (d1 > .zero)) && abs(m0) > abs(three * d0) {
                    m0 = three * d0
                }
                slopes[0] = m0
            }

            do {
                let hn1 = h[segCount - 1], hn2 = h[segCount - 2]
                let dn1 = delta[segCount - 1], dn2 = delta[segCount - 2]
                var mn = ((two * hn1 + hn2) * dn1 - hn1 * dn2) / (hn1 + hn2)
                if dn1 == .zero || ((mn > .zero) != (dn1 > .zero)) {
                    mn = .zero
                } else if ((dn1 > .zero) != (dn2 > .zero)) && abs(mn) > abs(three * dn1) {
                    mn = three * dn1
                }
                slopes[count - 1] = mn
            }

            // Fritsch–Carlson circle condition alpha^2 + beta^2 <= 9 on every interval
            for k in 0..<segCount {
                let dk = delta[k]
                if dk == .zero {
                    slopes[k] = .zero
                    slopes[k + 1] = .zero
                } else {
                    let alpha = slopes[k] / dk
                    let beta = slopes[k + 1] / dk
                    let radSq = simd.fma(alpha, alpha, beta * beta)
                    if radSq > nine {
                        let tau = three / radSq.squareRoot()
                        slopes[k] = tau * alpha * dk
                        slopes[k + 1] = tau * beta * dk
                    }
                }
            }
        }
    }

    @inlinable
    package static func _evaluateCubicHermiteGeneric(
        xs: UnsafePointer<Self>,
        ys: UnsafePointer<Self>,
        slopes: UnsafePointer<Self>,
        knotCount: Int,
        x: UnsafePointer<Self>, inc incx: Int,
        y: UnsafeMutablePointer<Self>, inc incy: Int,
        length: Int
    ) {
        guard length > 0 else { return }
        if knotCount <= 0 {
            Zero(x: y, inc: incy, length: length)
            return
        }
        if knotCount == 1 {
            Fill(x: ys[0], y: y, inc: incy, length: length)
            return
        }

        let xFirst = xs[0]
        let xLast = xs[knotCount - 1]
        let yFirst = ys[0]
        let yLast = ys[knotCount - 1]
        let maxSeg = knotCount - 2
        let two = Self(2)
        let three = Self(3)

        var seg = 0
        for i in 0..<length {
            let xq = x[i * incx]
            if xq <= xFirst {
                y[i * incy] = yFirst
                continue
            }
            if xq >= xLast {
                y[i * incy] = yLast
                continue
            }

            // Hot-segment check before binary search
            if xq < xs[seg] || xq >= xs[seg + 1] {
                if seg + 1 <= maxSeg && xq >= xs[seg + 1] && xq < xs[seg + 2] {
                    seg += 1
                } else {
                    var lo = 0
                    var hi = knotCount - 1
                    while hi - lo > 1 {
                        let mid = (lo + hi) >> 1
                        if xs[mid] <= xq {
                            lo = mid
                        } else {
                            hi = mid
                        }
                    }
                    seg = min(lo, maxSeg)
                }
            }

            let x0 = xs[seg]
            let h = xs[seg + 1] - x0
            if h <= .zero {
                y[i * incy] = ys[seg]
                continue
            }
            let t = (xq - x0) / h
            let y0 = ys[seg]
            let dy = ys[seg + 1] - y0
            let hm0 = h * slopes[seg]
            let hm1 = h * slopes[seg + 1]
            let c3 = (hm0 + hm1) - two * dy
            let c2 = three * dy - (two * hm0 + hm1)
            let acc = simd.fma(t, simd.fma(t, c3, c2), hm0)
            y[i * incy] = simd.fma(t, acc, y0)
        }
    }
}

// MARK: - Float32 Implementations

extension Float32 {
    @inlinable
    public static func EvaluatePolynomial(
        descendingCoeffs: UnsafePointer<Float32>, coeffInc: Int, degree: Int,
        x: UnsafePointer<Float32>, inc incx: Int,
        y: UnsafeMutablePointer<Float32>, inc incy: Int,
        length: Int
    ) {
        guard length > 0 else { return }
        if degree < 0 {
            Zero(x: y, inc: incy, length: length)
        } else if degree == 0 {
            Fill(x: descendingCoeffs[0], y: y, inc: incy, length: length)
        } else {
            vDSP_poly(descendingCoeffs, coeffInc, x, incx, y, incy, length, degree)
        }
    }

    @inlinable
    public static func EvaluatePolynomialAscending(
        coeffs: UnsafePointer<Float32>, coeffInc: Int, degree: Int,
        x: UnsafePointer<Float32>, inc incx: Int,
        y: UnsafeMutablePointer<Float32>, inc incy: Int,
        length: Int
    ) {
        guard length > 0 else { return }
        if degree < 0 {
            Zero(x: y, inc: incy, length: length)
        } else if degree == 0 {
            Fill(x: coeffs[0], y: y, inc: incy, length: length)
        } else {
            let count = degree + 1
            withUnsafeTemporaryAllocation(of: Float32.self, capacity: count) { rev in
                let rp = rev.baseAddress.unsafelyUnwrapped
                for k in 0..<count {
                    rp[k] = coeffs[(degree - k) * coeffInc]
                }
                vDSP_poly(rp, 1, x, incx, y, incy, length, degree)
            }
        }
    }

    @inlinable
    public static func EvaluateChebyshev(
        coeffs: UnsafePointer<Float32>, count: Int,
        x: UnsafePointer<Float32>, inc incx: Int,
        y: UnsafeMutablePointer<Float32>, inc incy: Int,
        length: Int
    ) {
        guard length > 0 else { return }
        switch count {
        case ..<1:
            Zero(x: y, inc: incy, length: length)
            return
        case 1:
            Fill(x: coeffs[0], y: y, inc: incy, length: length)
            return
        case 2:
            FMA(x: x, inc: incx, scalarY: coeffs[1], scalarZ: coeffs[0], w: y, inc: incy, length: length)
            return
        default:
            break
        }

        var idx = 0
        if incx == 1 && incy == 1 {
            let rawX = UnsafeRawPointer(x)
            let rawY = UnsafeMutableRawPointer(y)
            let cLast = SIMD8<Float32>(repeating: coeffs[count - 1])
            let cPrev = SIMD8<Float32>(repeating: coeffs[count - 2])
            let c0Vec = SIMD8<Float32>(repeating: coeffs[0])
            let twoVec = SIMD8<Float32>(repeating: 2.0)

            while idx + 8 <= length {
                let byteOff = idx &* MemoryLayout<Float32>.stride
                let xv = rawX.loadUnaligned(fromByteOffset: byteOff, as: SIMD8<Float32>.self)
                let twoX = xv * twoVec
                var b2 = cLast
                var b1 = cPrev.addingProduct(twoX, b2)
                if count > 3 {
                    for k in stride(from: count - 3, through: 1, by: -1) {
                        let ck = SIMD8<Float32>(repeating: coeffs[k])
                        let b0 = (ck - b2).addingProduct(twoX, b1)
                        b2 = b1
                        b1 = b0
                    }
                }
                let outVec = (c0Vec - b2).addingProduct(xv, b1)
                rawY.storeBytes(of: outVec, toByteOffset: byteOff, as: SIMD8<Float32>.self)
                idx += 8
            }
        }

        let cLastS = coeffs[count - 1]
        let cPrevS = coeffs[count - 2]
        let c0S = coeffs[0]
        while idx < length {
            let xv = x[idx * incx]
            let twoX = 2.0 * xv
            var b2 = cLastS
            var b1 = Darwin.fmaf(twoX, b2, cPrevS)
            if count > 3 {
                for k in stride(from: count - 3, through: 1, by: -1) {
                    let b0 = Darwin.fmaf(twoX, b1, coeffs[k] - b2)
                    b2 = b1
                    b1 = b0
                }
            }
            y[idx * incy] = Darwin.fmaf(xv, b1, c0S - b2)
            idx += 1
        }
    }

    @inlinable @inline(__always) @_transparent
    public static func LinearInterpolate(
        table: UnsafePointer<Float32>, tableLength: Int,
        indices: UnsafePointer<Float32>, inc incIndex: Int,
        result: UnsafeMutablePointer<Float32>, inc incResult: Int,
        length: Int
    ) {
        guard length > 0 && tableLength > 0 else { return }
        vDSP_lint(table, indices, incIndex, result, incResult, length, tableLength)
    }

    @inlinable @inline(__always) @_transparent
    public static func QuadraticInterpolate(
        table: UnsafePointer<Float32>, tableLength: Int,
        indices: UnsafePointer<Float32>, inc incIndex: Int,
        result: UnsafeMutablePointer<Float32>, inc incResult: Int,
        length: Int
    ) {
        guard length > 0 && tableLength > 0 else { return }
        vDSP_qint(table, indices, incIndex, result, incResult, length, tableLength)
    }

    @inlinable
    public static func LookupPeriodicLinear(
        table: UnsafePointer<Float32>, tableLength: Int,
        phase01: UnsafePointer<Float32>, inc incPhase: Int,
        result: UnsafeMutablePointer<Float32>, inc incResult: Int,
        length: Int
    ) {
        guard length > 0 else { return }
        if tableLength <= 0 {
            Zero(x: result, inc: incResult, length: length)
            return
        }
        if tableLength == 1 {
            Fill(x: table[0], y: result, inc: incResult, length: length)
            return
        }

        let fLen = Float32(tableLength)
        var idx = 0
        if incPhase == 1 {
            let rawP = UnsafeRawPointer(phase01)
            let lenVec = SIMD8<Float32>(repeating: fLen)
            let oneVec = SIMD8<Float32>(repeating: 1.0)
            let zeroVec = SIMD8<Float32>.zero
            while idx + 8 <= length {
                let pv = rawP.loadUnaligned(fromByteOffset: idx &* MemoryLayout<Float32>.stride, as: SIMD8<Float32>.self)
                var u = pv - pv.rounded(.down)
                u.replace(with: zeroVec, where: (u .>= oneVec) .| .!(u .>= zeroVec))
                var pos = u * lenVec
                pos.replace(with: zeroVec, where: pos .>= lenVec)
                for lane in 0..<8 {
                    let s = pos[lane]
                    let i0 = Int(s)
                    let i1 = (i0 &+ 1 == tableLength) ? 0 : (i0 &+ 1)
                    let frac = s - Float32(i0)
                    let y0 = table[i0]
                    result[(idx &+ lane) * incResult] = Darwin.fmaf(frac, table[i1] - y0, y0)
                }
                idx += 8
            }
        }

        while idx < length {
            let p = phase01[idx * incPhase]
            var u = p - Darwin.floorf(p)
            if !(u >= 0.0) || u >= 1.0 { u = 0.0 }
            var pos = u * fLen
            if pos >= fLen { pos = 0.0 }
            let i0 = Int(pos)
            let i1 = (i0 &+ 1 == tableLength) ? 0 : (i0 &+ 1)
            let frac = pos - Float32(i0)
            let y0 = table[i0]
            result[idx * incResult] = Darwin.fmaf(frac, table[i1] - y0, y0)
            idx += 1
        }
    }

    @inlinable
    public static func ComputeMonotoneCubicSlopes(
        xs: UnsafePointer<Float32>,
        ys: UnsafePointer<Float32>,
        slopes: UnsafeMutablePointer<Float32>,
        count: Int
    ) {
        _computeMonotoneCubicSlopesGeneric(xs: xs, ys: ys, slopes: slopes, count: count)
    }

    @inlinable
    public static func EvaluateCubicHermite(
        xs: UnsafePointer<Float32>,
        ys: UnsafePointer<Float32>,
        slopes: UnsafePointer<Float32>,
        knotCount: Int,
        x: UnsafePointer<Float32>, inc incx: Int,
        y: UnsafeMutablePointer<Float32>, inc incy: Int,
        length: Int
    ) {
        _evaluateCubicHermiteGeneric(xs: xs, ys: ys, slopes: slopes, knotCount: knotCount,
                                     x: x, inc: incx, y: y, inc: incy, length: length)
    }
}

// MARK: - Float64 Implementations

extension Float64 {
    @inlinable
    public static func EvaluatePolynomial(
        descendingCoeffs: UnsafePointer<Float64>, coeffInc: Int, degree: Int,
        x: UnsafePointer<Float64>, inc incx: Int,
        y: UnsafeMutablePointer<Float64>, inc incy: Int,
        length: Int
    ) {
        guard length > 0 else { return }
        if degree < 0 {
            Zero(x: y, inc: incy, length: length)
        } else if degree == 0 {
            Fill(x: descendingCoeffs[0], y: y, inc: incy, length: length)
        } else {
            vDSP_poly(descendingCoeffs, coeffInc, x, incx, y, incy, length, degree)
        }
    }

    @inlinable
    public static func EvaluatePolynomialAscending(
        coeffs: UnsafePointer<Float64>, coeffInc: Int, degree: Int,
        x: UnsafePointer<Float64>, inc incx: Int,
        y: UnsafeMutablePointer<Float64>, inc incy: Int,
        length: Int
    ) {
        guard length > 0 else { return }
        if degree < 0 {
            Zero(x: y, inc: incy, length: length)
        } else if degree == 0 {
            Fill(x: coeffs[0], y: y, inc: incy, length: length)
        } else {
            let count = degree + 1
            withUnsafeTemporaryAllocation(of: Float64.self, capacity: count) { rev in
                let rp = rev.baseAddress.unsafelyUnwrapped
                for k in 0..<count {
                    rp[k] = coeffs[(degree - k) * coeffInc]
                }
                vDSP_poly(rp, 1, x, incx, y, incy, length, degree)
            }
        }
    }

    @inlinable
    public static func EvaluateChebyshev(
        coeffs: UnsafePointer<Float64>, count: Int,
        x: UnsafePointer<Float64>, inc incx: Int,
        y: UnsafeMutablePointer<Float64>, inc incy: Int,
        length: Int
    ) {
        guard length > 0 else { return }
        switch count {
        case ..<1:
            Zero(x: y, inc: incy, length: length)
            return
        case 1:
            Fill(x: coeffs[0], y: y, inc: incy, length: length)
            return
        case 2:
            FMA(x: x, inc: incx, scalarY: coeffs[1], scalarZ: coeffs[0], w: y, inc: incy, length: length)
            return
        default:
            break
        }

        var idx = 0
        if incx == 1 && incy == 1 {
            let rawX = UnsafeRawPointer(x)
            let rawY = UnsafeMutableRawPointer(y)
            let cLast = SIMD4<Float64>(repeating: coeffs[count - 1])
            let cPrev = SIMD4<Float64>(repeating: coeffs[count - 2])
            let c0Vec = SIMD4<Float64>(repeating: coeffs[0])
            let twoVec = SIMD4<Float64>(repeating: 2.0)

            while idx + 4 <= length {
                let byteOff = idx &* MemoryLayout<Float64>.stride
                let xv = rawX.loadUnaligned(fromByteOffset: byteOff, as: SIMD4<Float64>.self)
                let twoX = xv * twoVec
                var b2 = cLast
                var b1 = cPrev.addingProduct(twoX, b2)
                if count > 3 {
                    for k in stride(from: count - 3, through: 1, by: -1) {
                        let ck = SIMD4<Float64>(repeating: coeffs[k])
                        let b0 = (ck - b2).addingProduct(twoX, b1)
                        b2 = b1
                        b1 = b0
                    }
                }
                let outVec = (c0Vec - b2).addingProduct(xv, b1)
                rawY.storeBytes(of: outVec, toByteOffset: byteOff, as: SIMD4<Float64>.self)
                idx += 4
            }
        }

        let cLastS = coeffs[count - 1]
        let cPrevS = coeffs[count - 2]
        let c0S = coeffs[0]
        while idx < length {
            let xv = x[idx * incx]
            let twoX = 2.0 * xv
            var b2 = cLastS
            var b1 = Darwin.fma(twoX, b2, cPrevS)
            if count > 3 {
                for k in stride(from: count - 3, through: 1, by: -1) {
                    let b0 = Darwin.fma(twoX, b1, coeffs[k] - b2)
                    b2 = b1
                    b1 = b0
                }
            }
            y[idx * incy] = Darwin.fma(xv, b1, c0S - b2)
            idx += 1
        }
    }

    @inlinable @inline(__always) @_transparent
    public static func LinearInterpolate(
        table: UnsafePointer<Float64>, tableLength: Int,
        indices: UnsafePointer<Float64>, inc incIndex: Int,
        result: UnsafeMutablePointer<Float64>, inc incResult: Int,
        length: Int
    ) {
        guard length > 0 && tableLength > 0 else { return }
        vDSP_lint(table, indices, incIndex, result, incResult, length, tableLength)
    }

    @inlinable @inline(__always) @_transparent
    public static func QuadraticInterpolate(
        table: UnsafePointer<Float64>, tableLength: Int,
        indices: UnsafePointer<Float64>, inc incIndex: Int,
        result: UnsafeMutablePointer<Float64>, inc incResult: Int,
        length: Int
    ) {
        guard length > 0 && tableLength > 0 else { return }
        vDSP_qint(table, indices, incIndex, result, incResult, length, tableLength)
    }

    @inlinable
    public static func LookupPeriodicLinear(
        table: UnsafePointer<Float64>, tableLength: Int,
        phase01: UnsafePointer<Float64>, inc incPhase: Int,
        result: UnsafeMutablePointer<Float64>, inc incResult: Int,
        length: Int
    ) {
        guard length > 0 else { return }
        if tableLength <= 0 {
            Zero(x: result, inc: incResult, length: length)
            return
        }
        if tableLength == 1 {
            Fill(x: table[0], y: result, inc: incResult, length: length)
            return
        }

        let fLen = Float64(tableLength)
        var idx = 0
        if incPhase == 1 {
            let rawP = UnsafeRawPointer(phase01)
            let lenVec = SIMD4<Float64>(repeating: fLen)
            let oneVec = SIMD4<Float64>(repeating: 1.0)
            let zeroVec = SIMD4<Float64>.zero
            while idx + 4 <= length {
                let pv = rawP.loadUnaligned(fromByteOffset: idx &* MemoryLayout<Float64>.stride, as: SIMD4<Float64>.self)
                var u = pv - pv.rounded(.down)
                u.replace(with: zeroVec, where: (u .>= oneVec) .| .!(u .>= zeroVec))
                var pos = u * lenVec
                pos.replace(with: zeroVec, where: pos .>= lenVec)
                for lane in 0..<4 {
                    let s = pos[lane]
                    let i0 = Int(s)
                    let i1 = (i0 &+ 1 == tableLength) ? 0 : (i0 &+ 1)
                    let frac = s - Float64(i0)
                    let y0 = table[i0]
                    result[(idx &+ lane) * incResult] = Darwin.fma(frac, table[i1] - y0, y0)
                }
                idx += 4
            }
        }

        while idx < length {
            let p = phase01[idx * incPhase]
            var u = p - Darwin.floor(p)
            if !(u >= 0.0) || u >= 1.0 { u = 0.0 }
            var pos = u * fLen
            if pos >= fLen { pos = 0.0 }
            let i0 = Int(pos)
            let i1 = (i0 &+ 1 == tableLength) ? 0 : (i0 &+ 1)
            let frac = pos - Float64(i0)
            let y0 = table[i0]
            result[idx * incResult] = Darwin.fma(frac, table[i1] - y0, y0)
            idx += 1
        }
    }

    @inlinable
    public static func ComputeMonotoneCubicSlopes(
        xs: UnsafePointer<Float64>,
        ys: UnsafePointer<Float64>,
        slopes: UnsafeMutablePointer<Float64>,
        count: Int
    ) {
        _computeMonotoneCubicSlopesGeneric(xs: xs, ys: ys, slopes: slopes, count: count)
    }

    @inlinable
    public static func EvaluateCubicHermite(
        xs: UnsafePointer<Float64>,
        ys: UnsafePointer<Float64>,
        slopes: UnsafePointer<Float64>,
        knotCount: Int,
        x: UnsafePointer<Float64>, inc incx: Int,
        y: UnsafeMutablePointer<Float64>, inc incy: Int,
        length: Int
    ) {
        _evaluateCubicHermiteGeneric(xs: xs, ys: ys, slopes: slopes, knotCount: knotCount,
                                     x: x, inc: incx, y: y, inc: incy, length: length)
    }
}
