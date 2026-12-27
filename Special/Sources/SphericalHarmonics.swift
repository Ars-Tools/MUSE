//
//  SphericalHarmonics.swift
//  MUSE
//
//  Associated Legendre functions and real/complex spherical harmonics.
//

import Darwin
import simd
import Numerics

/// Normalization conventions for spherical harmonics $Y_\ell^m$.
///
/// - ``orthonormal``: Fully orthonormal over the unit sphere $S^2$,
///   $\int_{S^2} |Y_\ell^m(\Omega)|^2 \, \mathrm{d}\Omega = 1$.
/// - ``n3d``: Full 3D normalization ($\sqrt{4\pi} \times \text{orthonormal} = \sqrt{2\ell + 1} \times \text{SN3D}$),
///   $\frac{1}{4\pi} \int_{S^2} |Y_\ell^m(\Omega)|^2 \, \mathrm{d}\Omega = 1$.
/// - ``sn3d``: Schmidt semi-normalized ($\sqrt{\frac{4\pi}{2\ell + 1}} \times \text{orthonormal}$),
///   standard AmbiX convention where $Y_{\ell, 0}(0, \varphi) = 1$.
public enum SHNormalization: Sendable, Hashable, CaseIterable {
    case orthonormal
    case n3d
    case sn3d

    /// Degree-dependent scale factor converting Schmidt semi-normalized (SN3D) values to `self`.
    @inlinable
    @inline(__always)
    public func degreeScale(degree l: Int) -> Float64 {
        let twoLPlusOne = Float64(2 * l + 1)
        switch self {
        case .sn3d:
            return 1.0
        case .n3d:
            return Darwin.sqrt(twoLPlusOne)
        case .orthonormal:
            return Darwin.sqrt(twoLPlusOne / (4.0 * .pi))
        }
    }
}

/// Evaluation of Legendre polynomials, associated Legendre functions, and real/complex spherical harmonics.
///
/// ### Coordinate Convention
/// Standard acoustics / physics / AmbiX right-handed Cartesian & spherical convention:
/// - Inclination (colatitude) $\theta \in [0, \pi]$ measured from $+z$ (`z = cos(theta)`).
/// - Azimuth $\varphi \in (-\pi, \pi]$ measured counter-clockwise from $+x$ toward $+y$:
///   $$x = \sin\theta \cos\varphi, \qquad y = \sin\theta \sin\varphi, \qquad z = \cos\theta.$$
///   (In AmbiX where $+x$ is front, $+y$ is left, $+z$ is up, elevation $\delta = \pi/2 - \theta$
///   yields the identical Cartesian unit vector.)
///
/// ### Ordering & Phase Conventions
/// - All batch outputs are indexed in Ambisonic Channel Number (**ACN**) order:
///   `acn = l * (l + 1) + m` for `0 <= l <= maxDegree` and `-l <= m <= l`, total `(maxDegree + 1)^2` components.
/// - **Real SH (`evaluateReal`)**:
///   Defaults to `normalization = .sn3d` and `condonShortley = false` (the universal AmbiX ACN/SN3D
///   convention, where $\ell = 1$ gives $(Y_{1,-1}, Y_{1,0}, Y_{1,1}) = (y, z, x)$).
///   Setting `condonShortley = true` multiplies orders $m \ne 0$ by $(-1)^{|m|}$.
/// - **Complex SH (`evaluateComplex`)**:
///   Defaults to `normalization = .orthonormal` and `condonShortley = true` (the standard physics /
///   acoustics / FMM convention $Y_\ell^m(\theta,\varphi) = (-1)^m \sqrt{\frac{2\ell+1}{4\pi}\frac{(\ell-m)!}{(\ell+m)!}} |P_\ell^m(\cos\theta)| e^{i m \varphi}$
///   for $m \ge 0$, and $Y_\ell^{-m} = (-1)^m \overline{Y_\ell^m}$).
///   Setting `condonShortley = false` omits the $(-1)^m$ phase so $Y_\ell^{-m} = \overline{Y_\ell^m}$.
public enum SphericalHarmonics: Sendable {
    public typealias Normalization = SHNormalization

    // MARK: - Indexing & Coordinate Helpers

    /// Ambisonic Channel Number (ACN) linear index `l * (l + 1) + m`.
    @inlinable
    @inline(__always)
    public static func acnIndex(degree l: Int, order m: Int) -> Int {
        precondition(l >= 0 && m >= -l && m <= l, "Invalid spherical harmonic (degree, order)")
        return l * (l + 1) + m
    }

    /// Inverse mapping from ACN index to `(degree: l, order: m)`.
    @inlinable
    @inline(__always)
    public static func degreeAndOrder(acnIndex acn: Int) -> (degree: Int, order: Int) {
        precondition(acn >= 0, "ACN index must be non-negative")
        let l = Int(Darwin.sqrt(Float64(acn)))
        let adjustedL = (l + 1) * (l + 1) <= acn ? l + 1 : (l * l > acn ? l - 1 : l)
        let m = acn - adjustedL * (adjustedL + 1)
        return (adjustedL, m)
    }

    /// Total number of spherical harmonic components `(maxDegree + 1)^2` up to `maxDegree`.
    @inlinable
    @inline(__always)
    public static func componentCount(maxDegree L: Int) -> Int {
        precondition(L >= 0, "maxDegree must be non-negative")
        return (L + 1) * (L + 1)
    }

    /// Converts spherical angles `(theta, phi)` (`theta` in `[0, pi]` from `+z`, `phi` from `+x` toward `+y`)
    /// into a unit Cartesian direction vector.
    @inlinable
    @inline(__always)
    public static func cartesianDirection(theta: Float64, phi: Float64) -> SIMD3<Float64> {
        let sinTheta = Darwin.sin(theta)
        let cosTheta = Darwin.cos(theta)
        let sinPhi = Darwin.sin(phi)
        let cosPhi = Darwin.cos(phi)
        return SIMD3<Float64>(sinTheta * cosPhi, sinTheta * sinPhi, cosTheta)
    }

    /// Converts a non-zero Cartesian vector into spherical angles `(theta, phi)` with `theta` in `[0, pi]`.
    @inlinable
    @inline(__always)
    public static func sphericalAngles(direction: SIMD3<Float64>) -> (theta: Float64, phi: Float64) {
        let r = simd_length(direction)
        guard r > 0 else { return (0.0, 0.0) }
        let z = min(1.0, max(-1.0, direction.z / r))
        let theta = Darwin.acos(z)
        let phi = (direction.x == 0.0 && direction.y == 0.0) ? 0.0 : Darwin.atan2(direction.y, direction.x)
        return (theta, phi)
    }

    // MARK: - Legendre Polynomials P_l(x)

    /// Evaluates the unnormalized Legendre polynomial $P_\ell(x)$ for $x \in [-1, 1]$ via Bonnet's recurrence.
    @inlinable
    public static func legendreP(degree l: Int, x: Float64) -> Float64 {
        precondition(l >= 0, "degree must be non-negative")
        if l == 0 { return 1.0 }
        if l == 1 { return x }
        var pPrev2 = 1.0
        var pPrev1 = x
        for k in 2...l {
            let fk = Float64(k)
            let pCurr = ((2.0 * fk - 1.0) * x * pPrev1 - (fk - 1.0) * pPrev2) / fk
            pPrev2 = pPrev1
            pPrev1 = pCurr
        }
        return pPrev1
    }

    /// Evaluates $P_0(x), P_1(x), \dots, P_L(x)$ into `output` (capacity `>= L + 1`) with zero allocations.
    @inlinable
    public static func evaluateLegendreP(
        maxDegree L: Int,
        x: Float64,
        into output: UnsafeMutablePointer<Float64>
    ) {
        precondition(L >= 0, "maxDegree must be non-negative")
        output[0] = 1.0
        guard L >= 1 else { return }
        output[1] = x
        guard L >= 2 else { return }
        var pPrev2 = 1.0
        var pPrev1 = x
        for k in 2...L {
            let fk = Float64(k)
            let pCurr = ((2.0 * fk - 1.0) * x * pPrev1 - (fk - 1.0) * pPrev2) / fk
            output[k] = pCurr
            pPrev2 = pPrev1
            pPrev1 = pCurr
        }
    }

    /// Evaluates $P_0(x), P_1(x), \dots, P_L(x)$ and returns an array of length `L + 1`.
    public static func evaluateLegendreP(maxDegree L: Int, x: Float64) -> [Float64] {
        precondition(L >= 0, "maxDegree must be non-negative")
        return Array<Float64>(unsafeUninitializedCapacity: L + 1) { buffer, initializedCount in
            evaluateLegendreP(maxDegree: L, x: x, into: buffer.baseAddress!)
            initializedCount = L + 1
        }
    }

    // MARK: - Real Spherical Harmonics (Zero-Allocation & Array APIs)

    /// Evaluates real spherical harmonics up to `maxDegree` in ACN order into `output`
    /// (capacity `>= (maxDegree + 1)^2`) from a Cartesian direction vector.
    ///
    /// `direction` is normalized internally (if `direction` is zero, `+z` pole `(0, 0, 1)` is used).
    /// Performs zero heap allocations and zero locks.
    public static func evaluateReal(
        maxDegree L: Int,
        direction: SIMD3<Float64>,
        normalization: SHNormalization = .sn3d,
        condonShortley: Bool = false,
        into output: UnsafeMutablePointer<Float64>
    ) {
        precondition(L >= 0, "maxDegree must be non-negative")
        let norm2 = simd_length_squared(direction)
        let unit: SIMD3<Float64>
        if norm2 > 0.0 {
            unit = direction * (1.0 / Darwin.sqrt(norm2))
        } else {
            unit = SIMD3<Float64>(0.0, 0.0, 1.0)
        }
        let z = min(1.0, max(-1.0, unit.z))
        let rxy = Darwin.hypot(unit.x, unit.y)
        let sinTheta = min(1.0, rxy)
        let cosPhi: Float64
        let sinPhi: Float64
        if rxy > 0.0 {
            cosPhi = unit.x / rxy
            sinPhi = unit.y / rxy
        } else {
            cosPhi = 1.0
            sinPhi = 0.0
        }
        evaluateRealCore(
            maxDegree: L,
            cosTheta: z,
            sinTheta: sinTheta,
            cosPhi: cosPhi,
            sinPhi: sinPhi,
            normalization: normalization,
            condonShortley: condonShortley,
            into: output
        )
    }

    /// Evaluates real spherical harmonics up to `maxDegree` in ACN order into `output`
    /// (capacity `>= (maxDegree + 1)^2`) from spherical angles `(theta, phi)`.
    ///
    /// Performs zero heap allocations and zero locks.
    public static func evaluateReal(
        maxDegree L: Int,
        theta: Float64,
        phi: Float64,
        normalization: SHNormalization = .sn3d,
        condonShortley: Bool = false,
        into output: UnsafeMutablePointer<Float64>
    ) {
        precondition(L >= 0, "maxDegree must be non-negative")
        let cosTheta = Darwin.cos(theta)
        let sinTheta = abs(Darwin.sin(theta))
        let cosPhi = Darwin.cos(phi)
        let sinPhi = Darwin.sin(phi)
        evaluateRealCore(
            maxDegree: L,
            cosTheta: cosTheta,
            sinTheta: sinTheta,
            cosPhi: cosPhi,
            sinPhi: sinPhi,
            normalization: normalization,
            condonShortley: condonShortley,
            into: output
        )
    }

    /// Evaluates real spherical harmonics up to `maxDegree` in ACN order from a Cartesian direction vector.
    public static func evaluateReal(
        maxDegree L: Int,
        direction: SIMD3<Float64>,
        normalization: SHNormalization = .sn3d,
        condonShortley: Bool = false
    ) -> [Float64] {
        let count = componentCount(maxDegree: L)
        return Array<Float64>(unsafeUninitializedCapacity: count) { buffer, initializedCount in
            evaluateReal(
                maxDegree: L,
                direction: direction,
                normalization: normalization,
                condonShortley: condonShortley,
                into: buffer.baseAddress!
            )
            initializedCount = count
        }
    }

    /// Evaluates real spherical harmonics up to `maxDegree` in ACN order from spherical angles `(theta, phi)`.
    public static func evaluateReal(
        maxDegree L: Int,
        theta: Float64,
        phi: Float64,
        normalization: SHNormalization = .sn3d,
        condonShortley: Bool = false
    ) -> [Float64] {
        let count = componentCount(maxDegree: L)
        return Array<Float64>(unsafeUninitializedCapacity: count) { buffer, initializedCount in
            evaluateReal(
                maxDegree: L,
                theta: theta,
                phi: phi,
                normalization: normalization,
                condonShortley: condonShortley,
                into: buffer.baseAddress!
            )
            initializedCount = count
        }
    }

    // MARK: - Complex Spherical Harmonics (Zero-Allocation & Array APIs)

    /// Evaluates complex spherical harmonics $Y_\ell^m$ up to `maxDegree` in ACN order into `output`
    /// (capacity `>= (maxDegree + 1)^2`) from a Cartesian direction vector.
    ///
    /// Performs zero heap allocations and zero locks.
    public static func evaluateComplex(
        maxDegree L: Int,
        direction: SIMD3<Float64>,
        normalization: SHNormalization = .orthonormal,
        condonShortley: Bool = true,
        into output: UnsafeMutablePointer<Complex128>
    ) {
        precondition(L >= 0, "maxDegree must be non-negative")
        let norm2 = simd_length_squared(direction)
        let unit: SIMD3<Float64>
        if norm2 > 0.0 {
            unit = direction * (1.0 / Darwin.sqrt(norm2))
        } else {
            unit = SIMD3<Float64>(0.0, 0.0, 1.0)
        }
        let z = min(1.0, max(-1.0, unit.z))
        let rxy = Darwin.hypot(unit.x, unit.y)
        let sinTheta = min(1.0, rxy)
        let cosPhi: Float64
        let sinPhi: Float64
        if rxy > 0.0 {
            cosPhi = unit.x / rxy
            sinPhi = unit.y / rxy
        } else {
            cosPhi = 1.0
            sinPhi = 0.0
        }
        evaluateComplexCore(
            maxDegree: L,
            cosTheta: z,
            sinTheta: sinTheta,
            cosPhi: cosPhi,
            sinPhi: sinPhi,
            normalization: normalization,
            condonShortley: condonShortley,
            into: output
        )
    }

    /// Evaluates complex spherical harmonics $Y_\ell^m$ up to `maxDegree` in ACN order into `output`
    /// (capacity `>= (maxDegree + 1)^2`) from spherical angles `(theta, phi)`.
    ///
    /// Performs zero heap allocations and zero locks.
    public static func evaluateComplex(
        maxDegree L: Int,
        theta: Float64,
        phi: Float64,
        normalization: SHNormalization = .orthonormal,
        condonShortley: Bool = true,
        into output: UnsafeMutablePointer<Complex128>
    ) {
        precondition(L >= 0, "maxDegree must be non-negative")
        let cosTheta = Darwin.cos(theta)
        let sinTheta = abs(Darwin.sin(theta))
        let cosPhi = Darwin.cos(phi)
        let sinPhi = Darwin.sin(phi)
        evaluateComplexCore(
            maxDegree: L,
            cosTheta: cosTheta,
            sinTheta: sinTheta,
            cosPhi: cosPhi,
            sinPhi: sinPhi,
            normalization: normalization,
            condonShortley: condonShortley,
            into: output
        )
    }

    /// Evaluates complex spherical harmonics $Y_\ell^m$ up to `maxDegree` in ACN order from a Cartesian direction vector.
    public static func evaluateComplex(
        maxDegree L: Int,
        direction: SIMD3<Float64>,
        normalization: SHNormalization = .orthonormal,
        condonShortley: Bool = true
    ) -> [Complex128] {
        let count = componentCount(maxDegree: L)
        return Array<Complex128>(unsafeUninitializedCapacity: count) { buffer, initializedCount in
            evaluateComplex(
                maxDegree: L,
                direction: direction,
                normalization: normalization,
                condonShortley: condonShortley,
                into: buffer.baseAddress!
            )
            initializedCount = count
        }
    }

    /// Evaluates complex spherical harmonics $Y_\ell^m$ up to `maxDegree` in ACN order from spherical angles `(theta, phi)`.
    public static func evaluateComplex(
        maxDegree L: Int,
        theta: Float64,
        phi: Float64,
        normalization: SHNormalization = .orthonormal,
        condonShortley: Bool = true
    ) -> [Complex128] {
        let count = componentCount(maxDegree: L)
        return Array<Complex128>(unsafeUninitializedCapacity: count) { buffer, initializedCount in
            evaluateComplex(
                maxDegree: L,
                theta: theta,
                phi: phi,
                normalization: normalization,
                condonShortley: condonShortley,
                into: buffer.baseAddress!
            )
            initializedCount = count
        }
    }

    // MARK: - Stable Normalized Recurrence Kernels

    /// Normalized Schmidt semi-normalized recurrence for real SH.
    ///
    /// Computes unsigned Schmidt semi-normalized associated Legendre functions $\bar{P}_\ell^m(z)$:
    /// - $\bar{P}_\ell^0(z) = P_\ell(z)$
    /// - $\bar{P}_\ell^m(z) = \sqrt{2 \frac{(\ell - m)!}{(\ell + m)!}} |P_\ell^m(z)|$ for $m > 0$
    /// via overflow/underflow-safe recurrence in `O(L^2)` operations with zero temporary buffers.
    @inline(__always)
    private static func evaluateRealCore(
        maxDegree L: Int,
        cosTheta z: Float64,
        sinTheta u: Float64,
        cosPhi c1: Float64,
        sinPhi s1: Float64,
        normalization: SHNormalization,
        condonShortley: Bool,
        into output: UnsafeMutablePointer<Float64>
    ) {
        // m = 0 zonal column: P_l^0(z) = P_l(z)
        var p0Prev2 = 1.0
        output[0] = p0Prev2 * normalization.degreeScale(degree: 0)
        if L >= 1 {
            var p0Prev1 = z
            output[2] = p0Prev1 * normalization.degreeScale(degree: 1)
            if L >= 2 {
                for l in 2...L {
                    let fl = Float64(l)
                    let p0Curr = ((2.0 * fl - 1.0) * z * p0Prev1 - (fl - 1.0) * p0Prev2) / fl
                    output[l * (l + 1)] = p0Curr * normalization.degreeScale(degree: l)
                    p0Prev2 = p0Prev1
                    p0Prev1 = p0Curr
                }
            }
        }
        guard L >= 1 else { return }

        // Sectoral & vertical recurrence for m = 1 ... L
        var pmm = 1.0 // Will become Pbar_1^1 = u on m = 1
        var cosM = 1.0
        var sinM = 0.0
        var csSign = 1.0

        for m in 1...L {
            // Azimuthal rotation: (cos(m phi), sin(m phi))
            let nextCosM = cosM * c1 - sinM * s1
            let nextSinM = sinM * c1 + cosM * s1
            cosM = nextCosM
            sinM = nextSinM

            if condonShortley {
                csSign = -csSign
            }

            // Sectoral step:
            // Pbar_1^1 = u, and for m >= 2: Pbar_m^m = sqrt((2m - 1) / (2m)) * u * Pbar_{m-1}^{m-1}
            if m == 1 {
                pmm = u
            } else {
                let fm = Float64(m)
                pmm *= Darwin.sqrt((2.0 * fm - 1.0) / (2.0 * fm)) * u
            }

            let signedCos = csSign * cosM
            let signedSin = csSign * sinM

            // Store l = m
            let scaleM = normalization.degreeScale(degree: m)
            let valMM = pmm * scaleM
            let centerMM = m * (m + 1)
            output[centerMM + m] = valMM * signedCos
            output[centerMM - m] = valMM * signedSin

            if m < L {
                // Sub-diagonal step: l = m + 1
                // Pbar_{m+1}^m = sqrt(2m + 1) * z * Pbar_m^m
                let fm = Float64(m)
                var pPrev2 = pmm
                var pPrev1 = Darwin.sqrt(2.0 * fm + 1.0) * z * pmm
                let l1 = m + 1
                let scaleL1 = normalization.degreeScale(degree: l1)
                let valL1 = pPrev1 * scaleL1
                let centerL1 = l1 * (l1 + 1)
                output[centerL1 + m] = valL1 * signedCos
                output[centerL1 - m] = valL1 * signedSin

                // Vertical steps: l = m + 2 ... L
                if m + 2 <= L {
                    let mSq = fm * fm
                    for l in (m + 2)...L {
                        let fl = Float64(l)
                        let flm1 = fl - 1.0
                        let denom = Darwin.sqrt(fl * fl - mSq)
                        let cPrev2 = Darwin.sqrt(flm1 * flm1 - mSq)
                        let pCurr = ((2.0 * fl - 1.0) * z * pPrev1 - cPrev2 * pPrev2) / denom
                        let scaleL = normalization.degreeScale(degree: l)
                        let valL = pCurr * scaleL
                        let centerL = l * (l + 1)
                        output[centerL + m] = valL * signedCos
                        output[centerL - m] = valL * signedSin
                        pPrev2 = pPrev1
                        pPrev1 = pCurr
                    }
                }
            }
        }
    }

    /// Normalized recurrence for complex spherical harmonics $Y_\ell^m$.
    ///
    /// Since $\bar{P}_\ell^m$ ($m > 0$) carries $\sqrt{2}$, complex spherical harmonics scale $m \ne 0$
    /// by $1/\sqrt{2}$ relative to $\bar{P}_\ell^m$:
    /// - If `condonShortley == true`:
    ///   $Y_\ell^{+m} = (-1)^m \alpha_\ell (\bar{P}_\ell^m / \sqrt{2}) e^{+i m \varphi}$,
    ///   $Y_\ell^{-m} = +\alpha_\ell (\bar{P}_\ell^m / \sqrt{2}) e^{-i m \varphi} = (-1)^m \overline{Y_\ell^{+m}}$.
    /// - If `condonShortley == false`:
    ///   $Y_\ell^{\pm m} = \alpha_\ell (\bar{P}_\ell^m / \sqrt{2}) e^{\pm i m \varphi}$.
    @inline(__always)
    private static func evaluateComplexCore(
        maxDegree L: Int,
        cosTheta z: Float64,
        sinTheta u: Float64,
        cosPhi c1: Float64,
        sinPhi s1: Float64,
        normalization: SHNormalization,
        condonShortley: Bool,
        into output: UnsafeMutablePointer<Complex128>
    ) {
        // m = 0 zonal column
        var p0Prev2 = 1.0
        output[0] = Complex128(real: p0Prev2 * normalization.degreeScale(degree: 0), imag: 0.0)
        if L >= 1 {
            var p0Prev1 = z
            output[2] = Complex128(real: p0Prev1 * normalization.degreeScale(degree: 1), imag: 0.0)
            if L >= 2 {
                for l in 2...L {
                    let fl = Float64(l)
                    let p0Curr = ((2.0 * fl - 1.0) * z * p0Prev1 - (fl - 1.0) * p0Prev2) / fl
                    output[l * (l + 1)] = Complex128(real: p0Curr * normalization.degreeScale(degree: l), imag: 0.0)
                    p0Prev2 = p0Prev1
                    p0Prev1 = p0Curr
                }
            }
        }
        guard L >= 1 else { return }

        let invSqrt2 = 0.5.squareRoot()
        var pmm = 1.0
        var cosM = 1.0
        var sinM = 0.0
        var posSign = 1.0

        for m in 1...L {
            let nextCosM = cosM * c1 - sinM * s1
            let nextSinM = sinM * c1 + cosM * s1
            cosM = nextCosM
            sinM = nextSinM

            if condonShortley {
                posSign = -posSign
            }

            if m == 1 {
                pmm = u * invSqrt2
            } else {
                let fm = Float64(m)
                pmm *= Darwin.sqrt((2.0 * fm - 1.0) / (2.0 * fm)) * u
            }

            // Store l = m
            let scaleM = normalization.degreeScale(degree: m)
            let ampMM = pmm * scaleM
            let centerMM = m * (m + 1)
            output[centerMM + m] = Complex128(real: posSign * ampMM * cosM, imag: posSign * ampMM * sinM)
            output[centerMM - m] = Complex128(real: ampMM * cosM, imag: -ampMM * sinM)

            if m < L {
                let fm = Float64(m)
                var pPrev2 = pmm
                var pPrev1 = Darwin.sqrt(2.0 * fm + 1.0) * z * pmm
                let l1 = m + 1
                let ampL1 = pPrev1 * normalization.degreeScale(degree: l1)
                let centerL1 = l1 * (l1 + 1)
                output[centerL1 + m] = Complex128(real: posSign * ampL1 * cosM, imag: posSign * ampL1 * sinM)
                output[centerL1 - m] = Complex128(real: ampL1 * cosM, imag: -ampL1 * sinM)

                if m + 2 <= L {
                    let mSq = fm * fm
                    for l in (m + 2)...L {
                        let fl = Float64(l)
                        let flm1 = fl - 1.0
                        let denom = Darwin.sqrt(fl * fl - mSq)
                        let cPrev2 = Darwin.sqrt(flm1 * flm1 - mSq)
                        let pCurr = ((2.0 * fl - 1.0) * z * pPrev1 - cPrev2 * pPrev2) / denom
                        let ampL = pCurr * normalization.degreeScale(degree: l)
                        let centerL = l * (l + 1)
                        output[centerL + m] = Complex128(real: posSign * ampL * cosM, imag: posSign * ampL * sinM)
                        output[centerL - m] = Complex128(real: ampL * cosM, imag: -ampL * sinM)
                        pPrev2 = pPrev1
                        pPrev1 = pCurr
                    }
                }
            }
        }
    }
}
