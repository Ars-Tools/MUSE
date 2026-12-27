//
//  SphericalBessel.swift
//  MUSE
//
//  Spherical Bessel (j_l), Neumann (y_l), and Hankel (h_l^(1), h_l^(2)) functions
//  and their first derivatives for real and complex arguments.
//

import Darwin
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
///
/// ### Numerical Stability
/// - **Small-$|z|$ limit ($|z| \le 1$)**: Convergent ascending power series for $j_\ell(z)$ with
///   exact $z \to 0$ limits ($j_0(0) = 1$, $j_{\ell > 0}(0) = 0$, $j_0'(0) = 0$, $j_1'(0) = 1/3$, $j_{\ell \ge 2}'(0) = 0$).
/// - **General $|z| > 1$**: Hybrid upward recurrence up to the real turning index $\lfloor |\mathrm{Re}(z)| \rfloor$
///   followed by overflow-free Miller continued-fraction downward ratio recurrence $r_m(z) = j_m(z) / j_{m-1}(z)$
///   for all evanescent degrees $m > \lfloor |\mathrm{Re}(z)| \rfloor$.
/// - **Complex Laplace-damped arguments**: For $|\mathrm{Im}(z)| > 1$, evaluates the exponentially
///   sub-dominant Hankel branch ($h_\ell^{(1)}$ in $\mathrm{Im}(z) > 0$, $h_\ell^{(2)}$ in $\mathrm{Im}(z) < 0$)
///   directly from $e^{\pm i z}$ via forward-stable upward recurrence so no exponential cancellation occurs.
/// - **Cancellation-free derivatives**: Uses $f_0'(z) = -f_1(z)$ and
///   $f_\ell'(z) = \frac{\ell f_{\ell-1}(z) - (\ell + 1) f_{\ell+1}(z)}{2\ell + 1}$ for $\ell \ge 1$.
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
        let extCount = L + 2 // Degrees 0 ... L + 1 for exact derivative recurrence

        if z == 0.0 {
            for l in 0...L {
                let jl: Float64 = (l == 0) ? 1.0 : 0.0
                let jpl: Float64 = (l == 1) ? (1.0 / 3.0) : 0.0
                jOut?[l] = jl
                jPrimeOut?[l] = jpl
                yOut?[l] = -.infinity
                yPrimeOut?[l] = .infinity
                h1Out?[l] = Complex128(real: jl, imag: -.infinity)
                h2Out?[l] = Complex128(real: jl, imag: .infinity)
                h1PrimeOut?[l] = Complex128(real: jpl, imag: .infinity)
                h2PrimeOut?[l] = Complex128(real: jpl, imag: -.infinity)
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
                jPrimeOut[0] = -jBuf[1]
                if L >= 1 {
                    for l in 1...L {
                        let fl = Float64(l)
                        jPrimeOut[l] = (fl * jBuf[l - 1] - (fl + 1.0) * jBuf[l + 1]) / (2.0 * fl + 1.0)
                    }
                }
            }

            guard needY else { return }
            let yBuf = jBuf + extCount
            computeRealYSequence(maxDegree: L + 1, z: z, j0: jBuf[0], into: yBuf)

            for l in 0...L {
                let jl = jBuf[l]
                let yl = yBuf[l]
                yOut?[l] = yl
                h1Out?[l] = Complex128(real: jl, imag: yl)
                h2Out?[l] = Complex128(real: jl, imag: -yl)
            }

            if yPrimeOut != nil || h1PrimeOut != nil || h2PrimeOut != nil {
                for l in 0...L {
                    let jpl: Float64
                    let ypl: Float64
                    if l == 0 {
                        jpl = -jBuf[1]
                        ypl = -yBuf[1]
                    } else {
                        let fl = Float64(l)
                        let inv = 1.0 / (2.0 * fl + 1.0)
                        jpl = (fl * jBuf[l - 1] - (fl + 1.0) * jBuf[l + 1]) * inv
                        ypl = (fl * yBuf[l - 1] - (fl + 1.0) * yBuf[l + 1]) * inv
                    }
                    yPrimeOut?[l] = ypl
                    h1PrimeOut?[l] = Complex128(real: jpl, imag: ypl)
                    h2PrimeOut?[l] = Complex128(real: jpl, imag: -ypl)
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

        jArr.withUnsafeMutableBufferPointer { jB in
            yArr.withUnsafeMutableBufferPointer { yB in
                h1Arr.withUnsafeMutableBufferPointer { h1B in
                    h2Arr.withUnsafeMutableBufferPointer { h2B in
                        jpArr.withUnsafeMutableBufferPointer { jpB in
                            ypArr.withUnsafeMutableBufferPointer { ypB in
                                h1pArr.withUnsafeMutableBufferPointer { h1pB in
                                    h2pArr.withUnsafeMutableBufferPointer { h2pB in
                                        evaluate(
                                            maxDegree: L,
                                            z: z,
                                            j: jB.baseAddress,
                                            y: yB.baseAddress,
                                            h1: h1B.baseAddress,
                                            h2: h2B.baseAddress,
                                            jPrime: jpB.baseAddress,
                                            yPrime: ypB.baseAddress,
                                            h1Prime: h1pB.baseAddress,
                                            h2Prime: h2pB.baseAddress
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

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
                let jl = Complex128(real: (l == 0) ? 1.0 : 0.0, imag: 0.0)
                let jpl = Complex128(real: (l == 1) ? (1.0 / 3.0) : 0.0, imag: 0.0)
                jOut?[l] = jl
                jPrimeOut?[l] = jpl
                yOut?[l] = Complex128(real: -.infinity, imag: 0.0)
                yPrimeOut?[l] = Complex128(real: .infinity, imag: 0.0)
                h1Out?[l] = Complex128(real: jl.real, imag: -.infinity)
                h2Out?[l] = Complex128(real: jl.real, imag: .infinity)
                h1PrimeOut?[l] = Complex128(real: jpl.real, imag: .infinity)
                h2PrimeOut?[l] = Complex128(real: jpl.real, imag: -.infinity)
            }
            return
        }

        let needSingular = (yOut != nil || h1Out != nil || h2Out != nil || yPrimeOut != nil || h1PrimeOut != nil || h2PrimeOut != nil)

        withUnsafeTemporaryAllocation(of: Complex128.self, capacity: needSingular ? (4 * extCount) : extCount) { scratch in
            let jBuf = scratch.baseAddress!
            computeComplexJSequence(maxDegree: L + 1, z: z, into: jBuf)

            for l in 0...L {
                jOut?[l] = jBuf[l]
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
                z: z,
                jSeq: jBuf,
                ySeq: yBuf,
                h1Seq: h1Buf,
                h2Seq: h2Buf
            )

            for l in 0...L {
                yOut?[l] = yBuf[l]
                h1Out?[l] = h1Buf[l]
                h2Out?[l] = h2Buf[l]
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

        jArr.withUnsafeMutableBufferPointer { jB in
            yArr.withUnsafeMutableBufferPointer { yB in
                h1Arr.withUnsafeMutableBufferPointer { h1B in
                    h2Arr.withUnsafeMutableBufferPointer { h2B in
                        jpArr.withUnsafeMutableBufferPointer { jpB in
                            ypArr.withUnsafeMutableBufferPointer { ypB in
                                h1pArr.withUnsafeMutableBufferPointer { h1pB in
                                    h2pArr.withUnsafeMutableBufferPointer { h2pB in
                                        evaluate(
                                            maxDegree: L,
                                            z: z,
                                            j: jB.baseAddress,
                                            y: yB.baseAddress,
                                            h1: h1B.baseAddress,
                                            h2: h2B.baseAddress,
                                            jPrime: jpB.baseAddress,
                                            yPrime: ypB.baseAddress,
                                            h1Prime: h1pB.baseAddress,
                                            h2Prime: h2pB.baseAddress
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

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

    // MARK: - Internal Real Kernels

    @inline(__always)
    private static func realBesselSeriesJ(degree l: Int, z: Float64) -> Float64 {
        // Prefactor z^l / (2l + 1)!! accumulated stably for |z| <= 1
        var prefactor = 1.0
        if l >= 1 {
            for k in 1...l {
                prefactor *= z / Float64(2 * k + 1)
                if prefactor == 0.0 { return 0.0 }
            }
        }
        let minusHalfZ2 = -0.5 * z * z
        var sum = 1.0
        var term = 1.0
        for k in 1...20 {
            term *= minusHalfZ2 / (Float64(k) * Float64(2 * l + 2 * k + 1))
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
        out[1] = (sinZ * invZ - cosZ) * invZ

        let nUp = min(N, max(1, Int(absZ)))
        if nUp >= 2 {
            for m in 1..<(nUp) {
                out[m + 1] = Float64(2 * m + 1) * invZ * out[m] - out[m - 1]
            }
        }

        guard N > nUp else { return }

        // Miller continued-fraction downward ratio recurrence r_m = j_m / j_{m-1}
        let padding = 45 + Int(10.0 * Darwin.cbrt(max(1.0, absZ)))
        let startM = max(N, Int(absZ.rounded(.up))) + padding
        var ratio = 0.0
        for m in stride(from: startM, through: nUp + 1, by: -1) {
            ratio = 1.0 / (Float64(2 * m + 1) * invZ - ratio)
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
        out[0] = -cosZ * invZ
        guard N >= 1 else { return }
        out[1] = -cosZ * invZ * invZ - j0
        if N >= 2 {
            for m in 1..<N {
                out[m + 1] = Float64(2 * m + 1) * invZ * out[m] - out[m - 1]
            }
        }
    }

    // MARK: - Internal Complex Elementary & Recurrence Kernels

    @inline(__always)
    private static func complexSin(_ z: Complex128) -> Complex128 {
        Complex128(
            real: Darwin.sin(z.real) * Darwin.cosh(z.imag),
            imag: Darwin.cos(z.real) * Darwin.sinh(z.imag)
        )
    }

    @inline(__always)
    private static func complexCos(_ z: Complex128) -> Complex128 {
        Complex128(
            real: Darwin.cos(z.real) * Darwin.cosh(z.imag),
            imag: -Darwin.sin(z.real) * Darwin.sinh(z.imag)
        )
    }

    /// Evaluates $e^{i z} = e^{-z_i} (\cos z_r + i \sin z_r)$.
    @inline(__always)
    private static func complexExpIZ(_ z: Complex128) -> Complex128 {
        let mag = Darwin.exp(-z.imag)
        return Complex128(real: mag * Darwin.cos(z.real), imag: mag * Darwin.sin(z.real))
    }

    /// Evaluates $e^{-i z} = e^{+z_i} (\cos z_r - i \sin z_r)$.
    @inline(__always)
    private static func complexExpMinusIZ(_ z: Complex128) -> Complex128 {
        let mag = Darwin.exp(z.imag)
        return Complex128(real: mag * Darwin.cos(z.real), imag: -mag * Darwin.sin(z.real))
    }

    @inline(__always)
    private static func complexBesselSeriesJ(degree l: Int, z: Complex128) -> Complex128 {
        var prefactor = Complex128(real: 1.0, imag: 0.0)
        if l >= 1 {
            for k in 1...l {
                prefactor = (prefactor * z) / Float64(2 * k + 1)
                if prefactor.real == 0.0 && prefactor.imag == 0.0 {
                    return .zero
                }
            }
        }
        let minusHalfZ2 = (z * z) * (-0.5)
        var sum = Complex128(real: 1.0, imag: 0.0)
        var term = Complex128(real: 1.0, imag: 0.0)
        for k in 1...20 {
            let denom = Float64(k) * Float64(2 * l + 2 * k + 1)
            term = (term * minusHalfZ2) / denom
            sum = sum + term
            if term.magnitudeSquared <= sum.magnitudeSquared * 1e-34 {
                break
            }
        }
        return prefactor * sum
    }

    @inline(__always)
    private static func computeComplexJSequence(
        maxDegree N: Int,
        z: Complex128,
        into out: UnsafeMutablePointer<Complex128>
    ) {
        let absZ = z.magnitude
        if absZ <= 1.0 {
            for l in 0...N {
                out[l] = complexBesselSeriesJ(degree: l, z: z)
            }
            return
        }

        let one = Complex128(real: 1.0, imag: 0.0)
        let invZ = one / z
        let sinZ = complexSin(z)
        let cosZ = complexCos(z)
        out[0] = sinZ * invZ
        guard N >= 1 else { return }

        // All zeros of j_m(z) lie on the real axis at |z| > m + 1.
        // Only step upward up to floor(|Re(z)|) when near the real axis; otherwise downward ratio
        // all the way to m = 1 avoids exponential loss of precision for large |Im(z)|.
        let absZr = abs(z.real)
        let nUp: Int
        if abs(z.imag) <= 0.5 && absZr >= 1.0 {
            nUp = min(N, Int(absZr))
        } else {
            nUp = 0
        }

        if nUp >= 1 {
            out[1] = (sinZ * invZ - cosZ) * invZ
            if nUp >= 2 {
                for m in 1..<nUp {
                    out[m + 1] = invZ * Float64(2 * m + 1) * out[m] - out[m - 1]
                }
            }
        }

        guard N > nUp else { return }

        let padding = 45 + Int(10.0 * Darwin.cbrt(max(1.0, absZ)))
        let startM = max(N, Int(absZ.rounded(.up))) + padding
        var ratio = Complex128.zero
        for m in stride(from: startM, through: nUp + 1, by: -1) {
            let diag = invZ * Float64(2 * m + 1)
            ratio = one / (diag - ratio)
            if m <= N {
                out[m] = ratio
            }
        }
        for m in (nUp + 1)...N {
            out[m] = out[m - 1] * out[m]
        }
    }

    @inline(__always)
    private static func computeComplexSingularSequences(
        maxDegree N: Int,
        z: Complex128,
        jSeq: UnsafePointer<Complex128>,
        ySeq: UnsafeMutablePointer<Complex128>,
        h1Seq: UnsafeMutablePointer<Complex128>,
        h2Seq: UnsafeMutablePointer<Complex128>
    ) {
        let one = Complex128(real: 1.0, imag: 0.0)
        let imagUnit = Complex128.I
        let minusImagUnit = Complex128(real: 0.0, imag: -1.0)
        let invZ = one / z

        if abs(z.imag) <= 1.0 {
            // Near the real axis: upward recurrence on y_l is unconditionally non-cancelling
            let cosZ = complexCos(z)
            ySeq[0] = -(cosZ * invZ)
            if N >= 1 {
                ySeq[1] = -(cosZ * invZ * invZ) - jSeq[0]
                if N >= 2 {
                    for m in 1..<N {
                        ySeq[m + 1] = invZ * Float64(2 * m + 1) * ySeq[m] - ySeq[m - 1]
                    }
                }
            }
            for l in 0...N {
                let jl = jSeq[l]
                let iyl = imagUnit * ySeq[l]
                h1Seq[l] = jl + iyl
                h2Seq[l] = jl - iyl
            }
        } else if z.imag > 1.0 {
            // Upper half-plane: h_l^(1)(z) ~ (-i)^(l+1) e^{iz} / z has pure e^{iz} factor (decays cleanly,
            // monotonically forward-stable in l without e^{-iz} contamination).
            let expIZ = complexExpIZ(z)
            h1Seq[0] = minusImagUnit * expIZ * invZ
            if N >= 1 {
                h1Seq[1] = h1Seq[0] * (invZ - imagUnit)
                if N >= 2 {
                    for m in 1..<N {
                        h1Seq[m + 1] = invZ * Float64(2 * m + 1) * h1Seq[m] - h1Seq[m - 1]
                    }
                }
            }
            for l in 0...N {
                let jl = jSeq[l]
                let h1l = h1Seq[l]
                ySeq[l] = minusImagUnit * (h1l - jl)
                h2Seq[l] = jl * 2.0 - h1l
            }
        } else {
            // Lower half-plane (z.imag < -1.0): h_l^(2)(z) = i e^{-iz} / z * ... is pure e^{-iz}.
            let expMinusIZ = complexExpMinusIZ(z)
            h2Seq[0] = imagUnit * expMinusIZ * invZ
            if N >= 1 {
                h2Seq[1] = h2Seq[0] * (invZ + imagUnit)
                if N >= 2 {
                    for m in 1..<N {
                        h2Seq[m + 1] = invZ * Float64(2 * m + 1) * h2Seq[m] - h2Seq[m - 1]
                    }
                }
            }
            for l in 0...N {
                let jl = jSeq[l]
                let h2l = h2Seq[l]
                ySeq[l] = imagUnit * (h2l - jl)
                h1Seq[l] = jl * 2.0 - h2l
            }
        }
    }

    @inline(__always)
    private static func fillComplexDerivative(
        maxDegree L: Int,
        seq: UnsafePointer<Complex128>,
        into out: UnsafeMutablePointer<Complex128>
    ) {
        out[0] = -seq[1]
        guard L >= 1 else { return }
        for l in 1...L {
            let fl = Float64(l)
            out[l] = (seq[l - 1] * fl - seq[l + 1] * (fl + 1.0)) / (2.0 * fl + 1.0)
        }
    }
}
