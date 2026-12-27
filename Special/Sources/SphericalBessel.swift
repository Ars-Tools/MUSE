//
//  SphericalBessel.swift
//  MUSE
//
//  Spherical Bessel (j_l), Neumann (y_l), and Hankel (h_l^(1), h_l^(2)) functions
//  and their first derivatives for real and complex arguments, accelerated with FMA & AMX Complex.
//

import Darwin
import simd
import Complex
import Numerics

/// Complete evaluation of spherical Bessel, Neumann, and Hankel functions and first derivatives
/// for real argument $z \in \mathbb{R}$ and degrees $0 \le \ell \le L$.
public struct SphericalBesselRealResult: Sendable {
    public let j: [Float64]
    public let y: [Float64]
    public let h1: [Complex128]
    public let h2: [Complex128]
    public let jPrime: [Float64]
    public let yPrime: [Float64]
    public let h1Prime: [Complex128]
    public let h2Prime: [Complex128]

    public init(
        j: [Float64],
        y: [Float64],
        h1: [Complex128],
        h2: [Complex128],
        jPrime: [Float64],
        yPrime: [Float64],
        h1Prime: [Complex128],
        h2Prime: [Complex128]
    ) {
        self.j = j
        self.y = y
        self.h1 = h1
        self.h2 = h2
        self.jPrime = jPrime
        self.yPrime = yPrime
        self.h1Prime = h1Prime
        self.h2Prime = h2Prime
    }
}

/// Complete evaluation of spherical Bessel, Neumann, and Hankel functions and first derivatives
/// for complex argument $z \in \mathbb{C}$ (`Complex128`) and degrees $0 \le \ell \le L$.
public struct SphericalBesselComplexResult: Sendable {
    public let j: [Complex128]
    public let y: [Complex128]
    public let h1: [Complex128]
    public let h2: [Complex128]
    public let jPrime: [Complex128]
    public let yPrime: [Complex128]
    public let h1Prime: [Complex128]
    public let h2Prime: [Complex128]

    public init(
        j: [Complex128],
        y: [Complex128],
        h1: [Complex128],
        h2: [Complex128],
        jPrime: [Complex128],
        yPrime: [Complex128],
        h1Prime: [Complex128],
        h2Prime: [Complex128]
    ) {
        self.j = j
        self.y = y
        self.h1 = h1
        self.h2 = h2
        self.jPrime = jPrime
        self.yPrime = yPrime
        self.h1Prime = h1Prime
        self.h2Prime = h2Prime
    }
}

/// Spherical Bessel ($j_\ell$), Neumann ($y_\ell$), and Hankel ($h_\ell^{(1)}, h_\ell^{(2)}$) functions
/// and their first derivatives ($j_\ell', y_\ell', h_\ell^{(1)\prime}, h_\ell^{(2)\prime}$)
/// for real (`Float64`) and complex (`Complex128`) wavenumbers.
public enum SphericalBessel: Sendable {

    // MARK: - Real Argument Pointer & Batch APIs

    /// Evaluates spherical Bessel, Neumann, and Hankel functions and their first derivatives
    /// for real argument `z` and degrees `0 ... maxDegree` into caller-supplied buffers (each of capacity `>= maxDegree + 1`).
    ///
    /// Any output pointer may be `nil` if that quantity is not needed. Performs zero heap allocations.
    public static func evaluate(
        maxDegree L: Int,
        z: Float64,
        j jOut: UnsafeMutablePointer<Float64>? = nil,
        y yOut: UnsafeMutablePointer<Float64>? = nil,
        h1 h1Out: UnsafeMutablePointer<Complex128>? = nil,
        h2 h2Out: UnsafeMutablePointer<Complex128>? = nil,
        jPrime jPrimeOut: UnsafeMutablePointer<Float64>? = nil,
        yPrime yPrimeOut: UnsafeMutablePointer<Float64>? = nil,
        h1Prime h1PrimeOut: UnsafeMutablePointer<Complex128>? = nil,
        h2Prime h2PrimeOut: UnsafeMutablePointer<Complex128>? = nil
    ) {
        precondition(L >= 0, "maxDegree must be non-negative")
        let extCount = L + 2

        if z == 0.0 {
            for l in 0...L {
                let jl: Float64 = switch l {
                case 0: 1.0
                default: 0.0
                }
                let jpl: Float64 = switch l {
                case 1: 1.0 / 3.0
                default: 0.0
                }
                jOut?[l] = jl
                jPrimeOut?[l] = jpl
                yOut?[l] = -.infinity
                yPrimeOut?[l] = .infinity
                h1Out?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(jl, -.infinity)))
                h2Out?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(jl, .infinity)))
                h1PrimeOut?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(jpl, .infinity)))
                h2PrimeOut?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(jpl, -.infinity)))
            }
            return
        }

        let needY = (yOut != nil || h1Out != nil || h2Out != nil || yPrimeOut != nil || h1PrimeOut != nil || h2PrimeOut != nil)

        withUnsafeTemporaryAllocation(of: Float64.self, capacity: needY ? (2 * extCount) : extCount) { scratch in
            let jBuf = scratch.baseAddress!
            computeRealJSequence(maxDegree: L + 1, z: z, into: jBuf)

            for l in 0...L {
                jOut?[l] = jBuf[l]
            }
            if let jPrimeOut {
                fillRealDerivative(maxDegree: L, seq: jBuf, into: jPrimeOut)
            }

            guard needY else { return }
            let yBuf = jBuf + extCount
            computeRealYSequence(maxDegree: L + 1, z: z, j0: jBuf[0], into: yBuf)

            for l in 0...L {
                let jl = jBuf[l]
                let yl = yBuf[l]
                yOut?[l] = yl
                h1Out?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(jl, yl)))
                h2Out?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(jl, -yl)))
            }

            if yPrimeOut != nil || h1PrimeOut != nil || h2PrimeOut != nil {
                for l in 0...L {
                    let (jpl, ypl): (Float64, Float64) = switch l {
                    case 0:
                        (-jBuf[1], -yBuf[1])
                    default:
                        {
                            let fl = Float64(l)
                            let inv = 1.0 / Darwin.fma(2.0, fl, 1.0)
                            let jp = Darwin.fma(fl, jBuf[l - 1], -(fl + 1.0) * jBuf[l + 1]) * inv
                            let yp = Darwin.fma(fl, yBuf[l - 1], -(fl + 1.0) * yBuf[l + 1]) * inv
                            return (jp, yp)
                        }()
                    }
                    yPrimeOut?[l] = ypl
                    h1PrimeOut?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(jpl, ypl)))
                    h2PrimeOut?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(jpl, -ypl)))
                }
            }
        }
    }

    /// Zero-allocation fast path evaluating only regular $j_\ell(z)$ (and optionally $j_\ell'(z)$) for real $z$.
    public static func evaluateJ(
        maxDegree L: Int,
        z: Float64,
        j jOut: UnsafeMutablePointer<Float64>,
        jPrime jPrimeOut: UnsafeMutablePointer<Float64>? = nil
    ) {
        evaluate(maxDegree: L, z: z, j: jOut, jPrime: jPrimeOut)
    }

    /// Evaluates all spherical Bessel, Neumann, and Hankel functions and derivatives for real `z` up to `maxDegree`.
    public static func evaluate(maxDegree L: Int, z: Float64) -> SphericalBesselRealResult {
        precondition(L >= 0, "maxDegree must be non-negative")
        let count = L + 1
        var jArr = [Float64](repeating: 0.0, count: count)
        var yArr = [Float64](repeating: 0.0, count: count)
        var h1Arr = [Complex128](repeating: .zero, count: count)
        var h2Arr = [Complex128](repeating: .zero, count: count)
        var jpArr = [Float64](repeating: 0.0, count: count)
        var ypArr = [Float64](repeating: 0.0, count: count)
        var h1pArr = [Complex128](repeating: .zero, count: count)
        var h2pArr = [Complex128](repeating: .zero, count: count)

        evaluateAllReal(
            maxDegree: L,
            z: z,
            j: &jArr,
            y: &yArr,
            h1: &h1Arr,
            h2: &h2Arr,
            jPrime: &jpArr,
            yPrime: &ypArr,
            h1Prime: &h1pArr,
            h2Prime: &h2pArr
        )

        return SphericalBesselRealResult(
            j: jArr,
            y: yArr,
            h1: h1Arr,
            h2: h2Arr,
            jPrime: jpArr,
            yPrime: ypArr,
            h1Prime: h1pArr,
            h2Prime: h2pArr
        )
    }

    @inline(__always)
    private static func evaluateAllReal(
        maxDegree L: Int,
        z: Float64,
        j: UnsafeMutablePointer<Float64>,
        y: UnsafeMutablePointer<Float64>,
        h1: UnsafeMutablePointer<Complex128>,
        h2: UnsafeMutablePointer<Complex128>,
        jPrime: UnsafeMutablePointer<Float64>,
        yPrime: UnsafeMutablePointer<Float64>,
        h1Prime: UnsafeMutablePointer<Complex128>,
        h2Prime: UnsafeMutablePointer<Complex128>
    ) {
        evaluate(
            maxDegree: L,
            z: z,
            j: j,
            y: y,
            h1: h1,
            h2: h2,
            jPrime: jPrime,
            yPrime: yPrime,
            h1Prime: h1Prime,
            h2Prime: h2Prime
        )
    }

    /// Single-degree convenience evaluation of $j_\ell(z)$ for real $z$.
    public static func j(degree l: Int, z: Float64) -> Float64 {
        precondition(l >= 0, "degree must be non-negative")
        return withUnsafeTemporaryAllocation(of: Float64.self, capacity: l + 1) { buf in
            evaluate(maxDegree: l, z: z, j: buf.baseAddress!)
            return buf[l]
        }
    }

    /// Single-degree convenience evaluation of $y_\ell(z)$ for real $z$.
    public static func y(degree l: Int, z: Float64) -> Float64 {
        precondition(l >= 0, "degree must be non-negative")
        return withUnsafeTemporaryAllocation(of: Float64.self, capacity: l + 1) { buf in
            evaluate(maxDegree: l, z: z, y: buf.baseAddress!)
            return buf[l]
        }
    }

    /// Single-degree convenience evaluation of $h_\ell^{(1)}(z)$ for real $z$.
    public static func h1(degree l: Int, z: Float64) -> Complex128 {
        precondition(l >= 0, "degree must be non-negative")
        return withUnsafeTemporaryAllocation(of: Complex128.self, capacity: l + 1) { buf in
            evaluate(maxDegree: l, z: z, h1: buf.baseAddress!)
            return buf[l]
        }
    }

    /// Single-degree convenience evaluation of $h_\ell^{(2)}(z)$ for real $z$.
    public static func h2(degree l: Int, z: Float64) -> Complex128 {
        precondition(l >= 0, "degree must be non-negative")
        return withUnsafeTemporaryAllocation(of: Complex128.self, capacity: l + 1) { buf in
            evaluate(maxDegree: l, z: z, h2: buf.baseAddress!)
            return buf[l]
        }
    }

    // MARK: - Complex Argument Pointer & Batch APIs

    /// Evaluates spherical Bessel, Neumann, and Hankel functions and their first derivatives
    /// for complex argument `z` (`Complex128`) and degrees `0 ... maxDegree` into caller-supplied buffers
    /// (each of capacity `>= maxDegree + 1`).
    ///
    /// Any output pointer may be `nil` if that quantity is not needed. Performs zero heap allocations.
    public static func evaluate(
        maxDegree L: Int,
        z: Complex128,
        j jOut: UnsafeMutablePointer<Complex128>? = nil,
        y yOut: UnsafeMutablePointer<Complex128>? = nil,
        h1 h1Out: UnsafeMutablePointer<Complex128>? = nil,
        h2 h2Out: UnsafeMutablePointer<Complex128>? = nil,
        jPrime jPrimeOut: UnsafeMutablePointer<Complex128>? = nil,
        yPrime yPrimeOut: UnsafeMutablePointer<Complex128>? = nil,
        h1Prime h1PrimeOut: UnsafeMutablePointer<Complex128>? = nil,
        h2Prime h2PrimeOut: UnsafeMutablePointer<Complex128>? = nil
    ) {
        precondition(L >= 0, "maxDegree must be non-negative")
        let extCount = L + 2

        if z.real == 0.0 && z.imag == 0.0 {
            for l in 0...L {
                let jl: Float64 = switch l {
                case 0: 1.0
                default: 0.0
                }
                let jpl: Float64 = switch l {
                case 1: 1.0 / 3.0
                default: 0.0
                }
                jOut?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(jl, 0.0)))
                jPrimeOut?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(jpl, 0.0)))
                yOut?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(-.infinity, 0.0)))
                yPrimeOut?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(.infinity, 0.0)))
                h1Out?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(jl, -.infinity)))
                h2Out?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(jl, .infinity)))
                h1PrimeOut?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(jpl, .infinity)))
                h2PrimeOut?[l] = Complex128(rawValue: complex_make(SIMD2<Float64>(jpl, -.infinity)))
            }
            return
        }

        let needSingular = (yOut != nil || h1Out != nil || h2Out != nil || yPrimeOut != nil || h1PrimeOut != nil || h2PrimeOut != nil)

        withUnsafeTemporaryAllocation(of: complex128_t.self, capacity: needSingular ? (4 * extCount) : extCount) { scratch in
            let jBuf = scratch.baseAddress!
            computeComplexJSequence(maxDegree: L + 1, z: z.rawValue, into: jBuf)

            if let jOut {
                for l in 0...L {
                    jOut[l] = Complex128(rawValue: jBuf[l])
                }
            }
            if let jPrimeOut {
                fillComplexDerivative(maxDegree: L, seq: jBuf, into: jPrimeOut)
            }

            guard needSingular else { return }
            let yBuf = jBuf + extCount
            let h1Buf = yBuf + extCount
            let h2Buf = h1Buf + extCount

            computeComplexSingularSequences(
                maxDegree: L + 1,
                z: z.rawValue,
                jSeq: jBuf,
                ySeq: yBuf,
                h1Seq: h1Buf,
                h2Seq: h2Buf
            )

            for l in 0...L {
                yOut?[l] = Complex128(rawValue: yBuf[l])
                h1Out?[l] = Complex128(rawValue: h1Buf[l])
                h2Out?[l] = Complex128(rawValue: h2Buf[l])
            }
            if let yPrimeOut {
                fillComplexDerivative(maxDegree: L, seq: yBuf, into: yPrimeOut)
            }
            if let h1PrimeOut {
                fillComplexDerivative(maxDegree: L, seq: h1Buf, into: h1PrimeOut)
            }
            if let h2PrimeOut {
                fillComplexDerivative(maxDegree: L, seq: h2Buf, into: h2PrimeOut)
            }
        }
    }

    /// Zero-allocation fast path evaluating only regular $j_\ell(z)$ (and optionally $j_\ell'(z)$) for complex $z$.
    public static func evaluateJ(
        maxDegree L: Int,
        z: Complex128,
        j jOut: UnsafeMutablePointer<Complex128>,
        jPrime jPrimeOut: UnsafeMutablePointer<Complex128>? = nil
    ) {
        evaluate(maxDegree: L, z: z, j: jOut, jPrime: jPrimeOut)
    }

    /// Evaluates all spherical Bessel, Neumann, and Hankel functions and derivatives for complex `z` up to `maxDegree`.
    public static func evaluate(maxDegree L: Int, z: Complex128) -> SphericalBesselComplexResult {
        precondition(L >= 0, "maxDegree must be non-negative")
        let count = L + 1
        var jArr = [Complex128](repeating: .zero, count: count)
        var yArr = [Complex128](repeating: .zero, count: count)
        var h1Arr = [Complex128](repeating: .zero, count: count)
        var h2Arr = [Complex128](repeating: .zero, count: count)
        var jpArr = [Complex128](repeating: .zero, count: count)
        var ypArr = [Complex128](repeating: .zero, count: count)
        var h1pArr = [Complex128](repeating: .zero, count: count)
        var h2pArr = [Complex128](repeating: .zero, count: count)

        evaluateAllComplex(
            maxDegree: L,
            z: z,
            j: &jArr,
            y: &yArr,
            h1: &h1Arr,
            h2: &h2Arr,
            jPrime: &jpArr,
            yPrime: &ypArr,
            h1Prime: &h1pArr,
            h2Prime: &h2pArr
        )

        return SphericalBesselComplexResult(
            j: jArr,
            y: yArr,
            h1: h1Arr,
            h2: h2Arr,
            jPrime: jpArr,
            yPrime: ypArr,
            h1Prime: h1pArr,
            h2Prime: h2pArr
        )
    }

    @inline(__always)
    private static func evaluateAllComplex(
        maxDegree L: Int,
        z: Complex128,
        j: UnsafeMutablePointer<Complex128>,
        y: UnsafeMutablePointer<Complex128>,
        h1: UnsafeMutablePointer<Complex128>,
        h2: UnsafeMutablePointer<Complex128>,
        jPrime: UnsafeMutablePointer<Complex128>,
        yPrime: UnsafeMutablePointer<Complex128>,
        h1Prime: UnsafeMutablePointer<Complex128>,
        h2Prime: UnsafeMutablePointer<Complex128>
    ) {
        evaluate(
            maxDegree: L,
            z: z,
            j: j,
            y: y,
            h1: h1,
            h2: h2,
            jPrime: jPrime,
            yPrime: yPrime,
            h1Prime: h1Prime,
            h2Prime: h2Prime
        )
    }

    /// Single-degree convenience evaluation of $j_\ell(z)$ for complex $z$.
    public static func j(degree l: Int, z: Complex128) -> Complex128 {
        precondition(l >= 0, "degree must be non-negative")
        return withUnsafeTemporaryAllocation(of: Complex128.self, capacity: l + 1) { buf in
            evaluate(maxDegree: l, z: z, j: buf.baseAddress!)
            return buf[l]
        }
    }

    /// Single-degree convenience evaluation of $y_\ell(z)$ for complex $z$.
    public static func y(degree l: Int, z: Complex128) -> Complex128 {
        precondition(l >= 0, "degree must be non-negative")
        return withUnsafeTemporaryAllocation(of: Complex128.self, capacity: l + 1) { buf in
            evaluate(maxDegree: l, z: z, y: buf.baseAddress!)
            return buf[l]
        }
    }

    /// Single-degree convenience evaluation of $h_\ell^{(1)}(z)$ for complex $z$.
    public static func h1(degree l: Int, z: Complex128) -> Complex128 {
        precondition(l >= 0, "degree must be non-negative")
        return withUnsafeTemporaryAllocation(of: Complex128.self, capacity: l + 1) { buf in
            evaluate(maxDegree: l, z: z, h1: buf.baseAddress!)
            return buf[l]
        }
    }

    /// Single-degree convenience evaluation of $h_\ell^{(2)}(z)$ for complex $z$.
    public static func h2(degree l: Int, z: Complex128) -> Complex128 {
        precondition(l >= 0, "degree must be non-negative")
        return withUnsafeTemporaryAllocation(of: Complex128.self, capacity: l + 1) { buf in
            evaluate(maxDegree: l, z: z, h2: buf.baseAddress!)
            return buf[l]
        }
    }

    // MARK: - Internal Real FMA Kernels

    @inline(__always)
    private static func realBesselSeriesJ(degree l: Int, z: Float64) -> Float64 {
        var prefactor = 1.0
        if l >= 1 {
            for k in 1...l {
                prefactor *= z / Darwin.fma(2.0, Float64(k), 1.0)
                if prefactor == 0.0 { return 0.0 }
            }
        }
        let minusHalfZ2 = -0.5 * z * z
        let twoLPlusOne = Darwin.fma(2.0, Float64(l), 1.0)
        var sum = 1.0
        var term = 1.0
        for k in 1...20 {
            let fk = Float64(k)
            let denom = fk * Darwin.fma(2.0, fk, twoLPlusOne)
            term *= minusHalfZ2 / denom
            sum += term
            if abs(term) <= abs(sum) * 1e-17 { break }
        }
        return prefactor * sum
    }

    @inline(__always)
    private static func computeRealJSequence(
        maxDegree N: Int,
        z: Float64,
        into out: UnsafeMutablePointer<Float64>
    ) {
        let absZ = abs(z)
        if absZ <= 1.0 {
            for l in 0...N {
                out[l] = realBesselSeriesJ(degree: l, z: z)
            }
            return
        }

        let sinZ = Darwin.sin(z)
        let cosZ = Darwin.cos(z)
        let invZ = 1.0 / z
        out[0] = sinZ * invZ
        guard N >= 1 else { return }
        out[1] = Darwin.fma(sinZ, invZ, -cosZ) * invZ

        let nUp = min(N, max(1, Int(absZ)))
        if nUp >= 2 {
            for m in 1..<nUp {
                let coeff = Darwin.fma(2.0, Float64(m), 1.0) * invZ
                out[m + 1] = Darwin.fma(coeff, out[m], -out[m - 1])
            }
        }

        guard N > nUp else { return }

        // Miller continued-fraction downward ratio recurrence r_m = j_m / j_{m-1}
        let padding = 45 + Int(10.0 * Darwin.cbrt(max(1.0, absZ)))
        let startM = max(N, Int(absZ.rounded(.up))) + padding
        var ratio = 0.0
        for m in stride(from: startM, through: nUp + 1, by: -1) {
            let diag = Darwin.fma(2.0, Float64(m), 1.0) * invZ
            ratio = 1.0 / (diag - ratio)
            if m <= N {
                out[m] = ratio
            }
        }
        for m in (nUp + 1)...N {
            out[m] = out[m - 1] * out[m]
        }
    }

    @inline(__always)
    private static func computeRealYSequence(
        maxDegree N: Int,
        z: Float64,
        j0: Float64,
        into out: UnsafeMutablePointer<Float64>
    ) {
        let cosZ = Darwin.cos(z)
        let invZ = 1.0 / z
        let y0 = -cosZ * invZ
        out[0] = y0
        switch N {
        case 0:
            return
        case 1:
            out[1] = Darwin.fma(y0, invZ, -j0)
        default:
            out[1] = Darwin.fma(y0, invZ, -j0)
            for m in 1..<N {
                let coeff = Darwin.fma(2.0, Float64(m), 1.0) * invZ
                out[m + 1] = Darwin.fma(coeff, out[m], -out[m - 1])
            }
        }
    }

    @inline(__always)
    private static func fillRealDerivative(
        maxDegree L: Int,
        seq: UnsafePointer<Float64>,
        into out: UnsafeMutablePointer<Float64>
    ) {
        out[0] = -seq[1]
        guard L >= 1 else { return }
        for l in 1...L {
            let fl = Float64(l)
            out[l] = Darwin.fma(fl, seq[l - 1], -(fl + 1.0) * seq[l + 1]) / Darwin.fma(2.0, fl, 1.0)
        }
    }

    // MARK: - Internal Complex SIMD / AMX Kernels

    @inline(__always)
    private static func complexBesselSeriesJ(degree l: Int, z: complex128_t) -> complex128_t {
        var prefactor = complex_new(1.0)
        if l >= 1 {
            for k in 1...l {
                prefactor = div(mul(prefactor, z), Darwin.fma(2.0, Float64(k), 1.0))
                if prefactor.r == 0.0 && prefactor.i == 0.0 {
                    return complex_new(0.0)
                }
            }
        }
        let minusHalfZ2 = mul(mul(z, z), -0.5)
        let twoLPlusOne = Darwin.fma(2.0, Float64(l), 1.0)
        var sum = complex_new(1.0)
        var term = complex_new(1.0)
        for k in 1...20 {
            let fk = Float64(k)
            let denom = fk * Darwin.fma(2.0, fk, twoLPlusOne)
            term = div(mul(term, minusHalfZ2), denom)
            sum = add(sum, term)
            if length_squared(term) <= length_squared(sum) * 1e-34 {
                break
            }
        }
        return mul(prefactor, sum)
    }

    @inline(__always)
    private static func computeComplexJSequence(
        maxDegree N: Int,
        z: complex128_t,
        into out: UnsafeMutablePointer<complex128_t>
    ) {
        let absZ = length(z)
        if absZ <= 1.0 {
            for l in 0...N {
                out[l] = complexBesselSeriesJ(degree: l, z: z)
            }
            return
        }

        let invZ = div(1.0, z)
        let sinZ = libcsin(z)
        let cosZ = libccos(z)
        out[0] = mul(sinZ, invZ)
        guard N >= 1 else { return }

        let absZr = abs(z.r)
        let nUp: Int = (abs(z.i) <= 0.5 && absZr >= 1.0) ? min(N, Int(absZr)) : 0

        switch nUp {
        case 0:
            break
        case 1:
            out[1] = mul(cfma(sinZ, invZ, neg(cosZ)), invZ)
        default:
            out[1] = mul(cfma(sinZ, invZ, neg(cosZ)), invZ)
            for m in 1..<nUp {
                let coeff = mul(invZ, Darwin.fma(2.0, Float64(m), 1.0))
                out[m + 1] = cfma(coeff, out[m], neg(out[m - 1]))
            }
        }

        guard N > nUp else { return }

        let padding = 45 + Int(10.0 * Darwin.cbrt(max(1.0, absZ)))
        let startM = max(N, Int(absZ.rounded(.up))) + padding
        var ratio = complex_new(0.0)
        for m in stride(from: startM, through: nUp + 1, by: -1) {
            let diag = mul(invZ, Darwin.fma(2.0, Float64(m), 1.0))
            ratio = div(1.0, sub(diag, ratio))
            if m <= N {
                out[m] = ratio
            }
        }
        for m in (nUp + 1)...N {
            out[m] = mul(out[m - 1], out[m])
        }
    }

    @inline(__always)
    private static func computeComplexSingularSequences(
        maxDegree N: Int,
        z: complex128_t,
        jSeq: UnsafePointer<complex128_t>,
        ySeq: UnsafeMutablePointer<complex128_t>,
        h1Seq: UnsafeMutablePointer<complex128_t>,
        h2Seq: UnsafeMutablePointer<complex128_t>
    ) {
        let invZ = div(1.0, z)
        let posI = complex_make(SIMD2<Float64>(0.0, 1.0))
        let negI = complex_make(SIMD2<Float64>(0.0, -1.0))

        if abs(z.i) <= 1.0 {
            let cosZ = libccos(z)
            let y0 = neg(mul(cosZ, invZ))
            ySeq[0] = y0
            switch N {
            case 0:
                break
            case 1:
                ySeq[1] = cfma(y0, invZ, neg(jSeq[0]))
            default:
                ySeq[1] = cfma(y0, invZ, neg(jSeq[0]))
                for m in 1..<N {
                    let coeff = mul(invZ, Darwin.fma(2.0, Float64(m), 1.0))
                    ySeq[m + 1] = cfma(coeff, ySeq[m], neg(ySeq[m - 1]))
                }
            }
            for l in 0...N {
                let jl = jSeq[l].vector
                let yl = ySeq[l].vector
                let iyl = SIMD2<Float64>(-yl.y, yl.x)
                h1Seq[l] = complex_make(jl + iyl)
                h2Seq[l] = complex_make(jl - iyl)
            }
        } else if z.i > 1.0 {
            // Upper half-plane: e^{i z} = cexp((-z_i) + i z_r)
            let expIZ = libcexp(complex_make(SIMD2<Float64>(-z.i, z.r)))
            let h10 = mul(mul(negI, expIZ), invZ)
            h1Seq[0] = h10
            switch N {
            case 0:
                break
            case 1:
                h1Seq[1] = mul(h10, sub(invZ, posI))
            default:
                h1Seq[1] = mul(h10, sub(invZ, posI))
                for m in 1..<N {
                    let coeff = mul(invZ, Darwin.fma(2.0, Float64(m), 1.0))
                    h1Seq[m + 1] = cfma(coeff, h1Seq[m], neg(h1Seq[m - 1]))
                }
            }
            for l in 0...N {
                let jl = jSeq[l].vector
                let h1l = h1Seq[l].vector
                let diff = h1l - jl
                // y_l = -i * (h1_l - j_l) = (diff.y, -diff.x)
                ySeq[l] = complex_make(SIMD2<Float64>(diff.y, -diff.x))
                h2Seq[l] = complex_make(simd_muladd(SIMD2<Float64>(repeating: 2.0), jl, -h1l))
            }
        } else {
            // Lower half-plane (z.i < -1.0): e^{-i z} = cexp(z_i - i z_r)
            let expMinusIZ = libcexp(complex_make(SIMD2<Float64>(z.i, -z.r)))
            let h20 = mul(mul(posI, expMinusIZ), invZ)
            h2Seq[0] = h20
            switch N {
            case 0:
                break
            case 1:
                h2Seq[1] = mul(h20, add(invZ, posI))
            default:
                h2Seq[1] = mul(h20, add(invZ, posI))
                for m in 1..<N {
                    let coeff = mul(invZ, Darwin.fma(2.0, Float64(m), 1.0))
                    h2Seq[m + 1] = cfma(coeff, h2Seq[m], neg(h2Seq[m - 1]))
                }
            }
            for l in 0...N {
                let jl = jSeq[l].vector
                let h2l = h2Seq[l].vector
                let diff = h2l - jl
                // y_l = +i * (h2_l - j_l) = (-diff.y, diff.x)
                ySeq[l] = complex_make(SIMD2<Float64>(-diff.y, diff.x))
                h1Seq[l] = complex_make(simd_muladd(SIMD2<Float64>(repeating: 2.0), jl, -h2l))
            }
        }
    }

    @inline(__always)
    private static func fillComplexDerivative(
        maxDegree L: Int,
        seq: UnsafePointer<complex128_t>,
        into out: UnsafeMutablePointer<Complex128>
    ) {
        out[0] = Complex128(rawValue: neg(seq[1]))
        guard L >= 1 else { return }
        for l in 1...L {
            let fl = Float64(l)
            let invDenom = 1.0 / Darwin.fma(2.0, fl, 1.0)
            let numVec = simd_muladd(
                SIMD2<Float64>(repeating: fl),
                seq[l - 1].vector,
                -(fl + 1.0) * seq[l + 1].vector
            )
            out[l] = Complex128(rawValue: complex_make(numVec * invDenom))
        }
    }
}
