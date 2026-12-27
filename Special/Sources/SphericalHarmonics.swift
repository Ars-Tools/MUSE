//
//  SphericalHarmonics.swift
//  MUSE
//
//  Associated Legendre functions, real/complex spherical harmonics, and S^2 surface gradients.
//

import Darwin
import simd
import Complex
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

    @usableFromInline
    internal static let invFourPi: Float64 = 0.25 / .pi

    /// Degree-dependent scale factor converting Schmidt semi-normalized (SN3D) values to `self`.
    @inlinable
    @inline(__always)
    public func degreeScale(degree l: Int) -> Float64 {
        let twoLPlusOne = Darwin.fma(2.0, Float64(l), 1.0)
        switch self {
        case .sn3d:
            return 1.0
        case .n3d:
            return Darwin.sqrt(twoLPlusOne)
        case .orthonormal:
            return Darwin.sqrt(twoLPlusOne * Self.invFourPi)
        }
    }
}

/// Evaluation of Legendre polynomials, associated Legendre functions, real/complex spherical harmonics,
/// and tangential surface gradients $\nabla_{S^2} Y_{\ell, m}$.
///
/// ### Coordinate Convention
/// Standard acoustics / physics / AmbiX right-handed Cartesian & spherical convention:
/// - Inclination (colatitude) $\theta \in [0, \pi]$ measured from $+z$ (`z = cos(theta)`).
/// - Azimuth $\varphi \in (-\pi, \pi]$ measured counter-clockwise from $+x$ toward $+y$:
///   $$x = \sin\theta \cos\varphi, \qquad y = \sin\theta \sin\varphi, \qquad z = \cos\theta.$$
///
/// ### Ordering & Phase Conventions
/// - All batch outputs are indexed in Ambisonic Channel Number (**ACN**) order:
///   `acn = l * (l + 1) + m` for `0 <= l <= maxDegree` and `-l <= m <= l`, total `(maxDegree + 1)^2` components.
/// - **Real SH (`evaluateReal`)**:
///   Defaults to `normalization = .sn3d` and `condonShortley = false` (the universal AmbiX ACN/SN3D
///   convention, where $\ell = 1$ gives $(Y_{1,-1}, Y_{1,0}, Y_{1,1}) = (y, z, x)$).
/// - **Complex SH (`evaluateComplex`)**:
///   Defaults to `normalization = .orthonormal` and `condonShortley = true`
///   ($Y_\ell^m(\theta,\varphi) = (-1)^m \sqrt{\frac{2\ell+1}{4\pi}\frac{(\ell-m)!}{(\ell+m)!}} |P_\ell^m(\cos\theta)| e^{i m \varphi}$
///   for $m \ge 0$, and $Y_\ell^{-m} = (-1)^m \overline{Y_\ell^m}$).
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
        let adjustedL: Int = if (l + 1) * (l + 1) <= acn {
            l + 1
        } else if l * l > acn {
            l - 1
        } else {
            l
        }
        return (adjustedL, acn - adjustedL * (adjustedL + 1))
    }

    /// Total number of spherical harmonic components `(maxDegree + 1)^2` up to `maxDegree`.
    @inlinable
    @inline(__always)
    public static func componentCount(maxDegree L: Int) -> Int {
        precondition(L >= 0, "maxDegree must be non-negative")
        return (L + 1) * (L + 1)
    }

    /// Normalizes an arbitrary 3D vector to a unit direction on $S^2$ using SIMD reciprocal square root
    /// (falling back to `+z = (0, 0, 1)` when `vector` has zero length).
    @inlinable
    @inline(__always)
    public static func direction(from vector: SIMD3<Float64>) -> SIMD3<Float64> {
        let r2 = simd_length_squared(vector)
        guard r2 > 0.0 else { return SIMD3<Float64>(0.0, 0.0, 1.0) }
        return vector * simd_rsqrt(r2)
    }

    /// Converts spherical angles `(theta, phi)` (`theta` in `[0, pi]` from `+z`, `phi` from `+x` toward `+y`)
    /// into a unit Cartesian direction vector.
    @inlinable
    @inline(__always)
    public static func cartesianDirection(theta: Float64, phi: Float64) -> SIMD3<Float64> {
        let sinTheta = Darwin.sin(theta)
        return SIMD3<Float64>(sinTheta * Darwin.cos(phi), sinTheta * Darwin.sin(phi), Darwin.cos(theta))
    }

    /// Converts a non-zero Cartesian vector into spherical angles `(theta, phi)` with `theta` in `[0, pi]`.
    @inlinable
    @inline(__always)
    public static func sphericalAngles(direction vector: SIMD3<Float64>) -> (theta: Float64, phi: Float64) {
        let r2 = simd_length_squared(vector)
        guard r2 > 0.0 else { return (0.0, 0.0) }
        let unit = vector * simd_rsqrt(r2)
        let z = min(1.0, max(-1.0, unit.z))
        let theta = Darwin.acos(z)
        let phi = (vector.x == 0.0 && vector.y == 0.0) ? 0.0 : Darwin.atan2(vector.y, vector.x)
        return (theta, phi)
    }

    // MARK: - Legendre Polynomials P_l(x)

    /// Evaluates the unnormalized Legendre polynomial $P_\ell(x)$ for $x \in [-1, 1]$ via FMA Bonnet recurrence.
    @inlinable
    public static func legendreP(degree l: Int, x: Float64) -> Float64 {
        precondition(l >= 0, "degree must be non-negative")
        switch l {
        case 0:
            return 1.0
        case 1:
            return x
        default:
            var pPrev2 = 1.0
            var pPrev1 = x
            for k in 2...l {
                let fk = Float64(k)
                let twoKMinusOne = Darwin.fma(2.0, fk, -1.0)
                let pCurr = Darwin.fma(twoKMinusOne * x, pPrev1, -(fk - 1.0) * pPrev2) / fk
                pPrev2 = pPrev1
                pPrev1 = pCurr
            }
            return pPrev1
        }
    }

    /// Evaluates $P_0(x), P_1(x), \dots, P_L(x)$ into `output` (capacity `>= L + 1`) with zero allocations.
    @inlinable
    public static func evaluateLegendreP(
        maxDegree L: Int,
        x: Float64,
        into output: UnsafeMutablePointer<Float64>
    ) {
        precondition(L >= 0, "maxDegree must be non-negative")
        switch L {
        case 0:
            output[0] = 1.0
        case 1:
            output[0] = 1.0
            output[1] = x
        default:
            output[0] = 1.0
            output[1] = x
            var pPrev2 = 1.0
            var pPrev1 = x
            for k in 2...L {
                let fk = Float64(k)
                let twoKMinusOne = Darwin.fma(2.0, fk, -1.0)
                let pCurr = Darwin.fma(twoKMinusOne * x, pPrev1, -(fk - 1.0) * pPrev2) / fk
                output[k] = pCurr
                pPrev2 = pPrev1
                pPrev1 = pCurr
            }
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
    /// Performs zero heap allocations and zero locks.
    public static func evaluateReal(
        maxDegree L: Int,
        direction dir: SIMD3<Float64>,
        normalization: SHNormalization = .sn3d,
        condonShortley: Bool = false,
        into output: UnsafeMutablePointer<Float64>
    ) {
        precondition(L >= 0, "maxDegree must be non-negative")
        let (z, u, cs1) = polarDecomposition(direction: dir)
        evaluateRealCore(
            maxDegree: L,
            cosTheta: z,
            sinTheta: u,
            cs1: cs1,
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
        evaluateRealCore(
            maxDegree: L,
            cosTheta: Darwin.cos(theta),
            sinTheta: abs(Darwin.sin(theta)),
            cs1: SIMD2<Float64>(Darwin.cos(phi), Darwin.sin(phi)),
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

    // MARK: - Real Spherical Harmonics + Tangential Surface Gradient on S^2

    /// Evaluates real spherical harmonics $Y_{\ell, m}(\mathbf{u})$ and their tangential surface gradients
    /// $\nabla_{S^2} Y_{\ell, m}(\mathbf{u}) = (\partial_\theta Y_{\ell, m}) \hat{\mathbf{e}}_\theta + \frac{1}{\sin\theta}(\partial_\varphi Y_{\ell, m}) \hat{\mathbf{e}}_\varphi$
    /// up to `maxDegree` in ACN order with zero heap allocations and exact pole regularity at $\theta \in \{0, \pi\}$.
    public static func realBasisAndGradient(
        maxDegree L: Int,
        direction dir: SIMD3<Float64>,
        normalization: SHNormalization = .sn3d,
        condonShortley: Bool = false,
        into values: UnsafeMutablePointer<Float64>,
        gradients: UnsafeMutablePointer<SIMD3<Float64>>
    ) {
        precondition(L >= 0, "maxDegree must be non-negative")
        let (z, u, cs1) = polarDecomposition(direction: dir)
        let eTheta = SIMD3<Float64>(z * cs1.x, z * cs1.y, -u)
        let ePhi = SIMD3<Float64>(-cs1.y, cs1.x, 0.0)

        // m = 0 zonal column: dPhi = 0, d_theta P_l(cos theta) = z d_theta P_{l-1} - l u P_{l-1}
        let s0 = normalization.degreeScale(degree: 0)
        values[0] = s0
        gradients[0] = .zero

        switch L {
        case 0:
            return
        case 1:
            let s1Scale = normalization.degreeScale(degree: 1)
            values[2] = z * s1Scale
            gradients[2] = (-u * s1Scale) * eTheta
        default:
            var pPrev2 = 1.0
            var pPrev1 = z
            var dpPrev1 = -u
            let s1Scale = normalization.degreeScale(degree: 1)
            values[2] = pPrev1 * s1Scale
            gradients[2] = (dpPrev1 * s1Scale) * eTheta

            for l in 2...L {
                let fl = Float64(l)
                let twoLMinusOne = Darwin.fma(2.0, fl, -1.0)
                let pCurr = Darwin.fma(twoLMinusOne * z, pPrev1, -(fl - 1.0) * pPrev2) / fl
                let dpCurr = Darwin.fma(z, dpPrev1, -(fl * u) * pPrev1)
                let scaleL = normalization.degreeScale(degree: l)
                let idx0 = l * (l + 1)
                values[idx0] = pCurr * scaleL
                gradients[idx0] = (dpCurr * scaleL) * eTheta
                pPrev2 = pPrev1
                pPrev1 = pCurr
                dpPrev1 = dpCurr
            }
        }

        // Sectoral & vertical recurrence for m = 1 ... L using pole-regular Q_l^m = Pbar_l^m / sin(theta)
        var qmm = 1.0 // Q_1^1 = 1
        var cs = SIMD2<Float64>(1.0, 0.0)
        var csSign = 1.0

        for m in 1...L {
            cs = simd_muladd(SIMD2<Float64>(repeating: cs.x), cs1, SIMD2<Float64>(-cs.y * cs1.y, cs.y * cs1.x))
            if condonShortley {
                csSign = -csSign
            }

            let fm = Float64(m)
            switch m {
            case 1:
                qmm = 1.0
            default:
                let ratio = Darwin.fma(2.0, fm, -1.0) / (2.0 * fm)
                qmm *= Darwin.sqrt(ratio) * u
            }

            let pmm = qmm * u
            let signedCS = csSign * cs
            let dAzimuthCS = csSign * SIMD2<Float64>(-cs.y, cs.x) // d/dphi (cos m phi, sin m phi) / m

            // Store l = m: d_theta Pbar_m^m = m * z * Q_m^m
            let scaleM = normalization.degreeScale(degree: m)
            let centerMM = m * (m + 1)
            let valPairMM = (pmm * scaleM) * signedCS
            values[centerMM + m] = valPairMM.x
            values[centerMM - m] = valPairMM.y

            let dThetaMM = (fm * z * qmm) * scaleM
            let dPhiAmpMM = (fm * qmm) * scaleM
            gradients[centerMM + m] = simd_muladd(
                SIMD3<Float64>(repeating: dThetaMM * signedCS.x),
                eTheta,
                (dPhiAmpMM * dAzimuthCS.x) * ePhi
            )
            gradients[centerMM - m] = simd_muladd(
                SIMD3<Float64>(repeating: dThetaMM * signedCS.y),
                eTheta,
                (dPhiAmpMM * dAzimuthCS.y) * ePhi
            )

            if m < L {
                // Sub-diagonal step: l = m + 1
                let sqrt2mPlus1 = Darwin.sqrt(Darwin.fma(2.0, fm, 1.0))
                var qPrev2 = qmm
                var qPrev1 = sqrt2mPlus1 * z * qmm
                let l1 = m + 1
                let fl1 = Float64(l1)
                let scaleL1 = normalization.degreeScale(degree: l1)
                let centerL1 = l1 * (l1 + 1)

                let pPrev1 = qPrev1 * u
                let valPairL1 = (pPrev1 * scaleL1) * signedCS
                values[centerL1 + m] = valPairL1.x
                values[centerL1 - m] = valPairL1.y

                // sqrt((m+1)^2 - m^2) = sqrt(2m + 1)
                let dThetaL1 = Darwin.fma(fl1 * z, qPrev1, -sqrt2mPlus1 * qPrev2) * scaleL1
                let dPhiAmpL1 = (fm * qPrev1) * scaleL1
                gradients[centerL1 + m] = simd_muladd(
                    SIMD3<Float64>(repeating: dThetaL1 * signedCS.x),
                    eTheta,
                    (dPhiAmpL1 * dAzimuthCS.x) * ePhi
                )
                gradients[centerL1 - m] = simd_muladd(
                    SIMD3<Float64>(repeating: dThetaL1 * signedCS.y),
                    eTheta,
                    (dPhiAmpL1 * dAzimuthCS.y) * ePhi
                )

                if m + 2 <= L {
                    let mSq = fm * fm
                    var prevDenom = sqrt2mPlus1 // sqrt((l-1)^2 - m^2) when l = m + 2
                    for l in (m + 2)...L {
                        let fl = Float64(l)
                        let denom = Darwin.sqrt(Darwin.fma(fl, fl, -mSq))
                        let twoLMinusOne = Darwin.fma(2.0, fl, -1.0)
                        let qCurr = Darwin.fma(twoLMinusOne * z, qPrev1, -prevDenom * qPrev2) / denom
                        let scaleL = normalization.degreeScale(degree: l)
                        let centerL = l * (l + 1)

                        let valPairL = (qCurr * u * scaleL) * signedCS
                        values[centerL + m] = valPairL.x
                        values[centerL - m] = valPairL.y

                        let dThetaL = Darwin.fma(fl * z, qCurr, -denom * qPrev1) * scaleL
                        let dPhiAmpL = (fm * qCurr) * scaleL
                        gradients[centerL + m] = simd_muladd(
                            SIMD3<Float64>(repeating: dThetaL * signedCS.x),
                            eTheta,
                            (dPhiAmpL * dAzimuthCS.x) * ePhi
                        )
                        gradients[centerL - m] = simd_muladd(
                            SIMD3<Float64>(repeating: dThetaL * signedCS.y),
                            eTheta,
                            (dPhiAmpL * dAzimuthCS.y) * ePhi
                        )

                        qPrev2 = qPrev1
                        qPrev1 = qCurr
                        prevDenom = denom
                    }
                }
            }
        }
    }

    /// Convenience wrapper returning `(values, gradients)` arrays of length `(maxDegree + 1)^2`.
    public static func realBasisAndGradient(
        maxDegree L: Int,
        direction: SIMD3<Float64>,
        normalization: SHNormalization = .sn3d,
        condonShortley: Bool = false
    ) -> (values: [Float64], gradients: [SIMD3<Float64>]) {
        let count = componentCount(maxDegree: L)
        var values = [Float64](repeating: 0.0, count: count)
        var gradients = [SIMD3<Float64>](repeating: .zero, count: count)
        realBasisAndGradient(
            maxDegree: L,
            direction: direction,
            normalization: normalization,
            condonShortley: condonShortley,
            into: &values,
            gradients: &gradients
        )
        return (values, gradients)
    }

    // MARK: - Complex Spherical Harmonics (Zero-Allocation & Array APIs)

    /// Evaluates complex spherical harmonics $Y_\ell^m$ up to `maxDegree` in ACN order into `output`
    /// (capacity `>= (maxDegree + 1)^2`) from a Cartesian direction vector.
    ///
    /// Performs zero heap allocations and zero locks.
    public static func evaluateComplex(
        maxDegree L: Int,
        direction dir: SIMD3<Float64>,
        normalization: SHNormalization = .orthonormal,
        condonShortley: Bool = true,
        into output: UnsafeMutablePointer<Complex128>
    ) {
        precondition(L >= 0, "maxDegree must be non-negative")
        let (z, u, cs1) = polarDecomposition(direction: dir)
        evaluateComplexCore(
            maxDegree: L,
            cosTheta: z,
            sinTheta: u,
            cs1: cs1,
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
        evaluateComplexCore(
            maxDegree: L,
            cosTheta: Darwin.cos(theta),
            sinTheta: abs(Darwin.sin(theta)),
            cs1: SIMD2<Float64>(Darwin.cos(phi), Darwin.sin(phi)),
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

    // MARK: - SIMD / FMA Normalized Recurrence Kernels

    @inline(__always)
    private static func polarDecomposition(
        direction dir: SIMD3<Float64>
    ) -> (cosTheta: Float64, sinTheta: Float64, cs1: SIMD2<Float64>) {
        let unit = direction(from: dir)
        let z = min(1.0, max(-1.0, unit.z))
        let xy = SIMD2<Float64>(unit.x, unit.y)
        let rxy2 = simd_length_squared(xy)
        if rxy2 > 0.0 {
            let invRxy = simd_rsqrt(rxy2)
            let rxy = min(1.0, rxy2 * invRxy)
            return (z, rxy, xy * invRxy)
        } else {
            return (z, 0.0, SIMD2<Float64>(1.0, 0.0))
        }
    }

    @inline(__always)
    private static func evaluateRealCore(
        maxDegree L: Int,
        cosTheta z: Float64,
        sinTheta u: Float64,
        cs1: SIMD2<Float64>,
        normalization: SHNormalization,
        condonShortley: Bool,
        into output: UnsafeMutablePointer<Float64>
    ) {
        // m = 0 zonal column: P_l^0(z) = P_l(z)
        output[0] = normalization.degreeScale(degree: 0)
        switch L {
        case 0:
            return
        case 1:
            output[2] = z * normalization.degreeScale(degree: 1)
        default:
            var p0Prev2 = 1.0
            var p0Prev1 = z
            output[2] = p0Prev1 * normalization.degreeScale(degree: 1)
            for l in 2...L {
                let fl = Float64(l)
                let twoLMinusOne = Darwin.fma(2.0, fl, -1.0)
                let p0Curr = Darwin.fma(twoLMinusOne * z, p0Prev1, -(fl - 1.0) * p0Prev2) / fl
                output[l * (l + 1)] = p0Curr * normalization.degreeScale(degree: l)
                p0Prev2 = p0Prev1
                p0Prev1 = p0Curr
            }
        }

        // Sectoral & vertical recurrence for m = 1 ... L
        var pmm = 1.0
        var cs = SIMD2<Float64>(1.0, 0.0)
        var csSign = 1.0

        for m in 1...L {
            cs = simd_muladd(SIMD2<Float64>(repeating: cs.x), cs1, SIMD2<Float64>(-cs.y * cs1.y, cs.y * cs1.x))
            if condonShortley {
                csSign = -csSign
            }

            let fm = Float64(m)
            switch m {
            case 1:
                pmm = u
            default:
                let ratio = Darwin.fma(2.0, fm, -1.0) / (2.0 * fm)
                pmm *= Darwin.sqrt(ratio) * u
            }

            let signedCS = csSign * cs

            // Store l = m
            let pairMM = (pmm * normalization.degreeScale(degree: m)) * signedCS
            let centerMM = m * (m + 1)
            output[centerMM + m] = pairMM.x
            output[centerMM - m] = pairMM.y

            if m < L {
                // Sub-diagonal step: l = m + 1
                let sqrt2mPlus1 = Darwin.sqrt(Darwin.fma(2.0, fm, 1.0))
                var pPrev2 = pmm
                var pPrev1 = sqrt2mPlus1 * z * pmm
                let l1 = m + 1
                let pairL1 = (pPrev1 * normalization.degreeScale(degree: l1)) * signedCS
                let centerL1 = l1 * (l1 + 1)
                output[centerL1 + m] = pairL1.x
                output[centerL1 - m] = pairL1.y

                // Vertical steps: l = m + 2 ... L
                if m + 2 <= L {
                    let mSq = fm * fm
                    var prevDenom = sqrt2mPlus1
                    for l in (m + 2)...L {
                        let fl = Float64(l)
                        let denom = Darwin.sqrt(Darwin.fma(fl, fl, -mSq))
                        let twoLMinusOne = Darwin.fma(2.0, fl, -1.0)
                        let pCurr = Darwin.fma(twoLMinusOne * z, pPrev1, -prevDenom * pPrev2) / denom
                        let pairL = (pCurr * normalization.degreeScale(degree: l)) * signedCS
                        let centerL = l * (l + 1)
                        output[centerL + m] = pairL.x
                        output[centerL - m] = pairL.y
                        pPrev2 = pPrev1
                        pPrev1 = pCurr
                        prevDenom = denom
                    }
                }
            }
        }
    }

    @inline(__always)
    private static func evaluateComplexCore(
        maxDegree L: Int,
        cosTheta z: Float64,
        sinTheta u: Float64,
        cs1: SIMD2<Float64>,
        normalization: SHNormalization,
        condonShortley: Bool,
        into output: UnsafeMutablePointer<Complex128>
    ) {
        // m = 0 zonal column
        output[0] = Complex128(rawValue: complex_make(SIMD2<Float64>(normalization.degreeScale(degree: 0), 0.0)))
        switch L {
        case 0:
            return
        case 1:
            output[2] = Complex128(rawValue: complex_make(SIMD2<Float64>(z * normalization.degreeScale(degree: 1), 0.0)))
        default:
            var p0Prev2 = 1.0
            var p0Prev1 = z
            output[2] = Complex128(rawValue: complex_make(SIMD2<Float64>(p0Prev1 * normalization.degreeScale(degree: 1), 0.0)))
            for l in 2...L {
                let fl = Float64(l)
                let twoLMinusOne = Darwin.fma(2.0, fl, -1.0)
                let p0Curr = Darwin.fma(twoLMinusOne * z, p0Prev1, -(fl - 1.0) * p0Prev2) / fl
                output[l * (l + 1)] = Complex128(rawValue: complex_make(SIMD2<Float64>(p0Curr * normalization.degreeScale(degree: l), 0.0)))
                p0Prev2 = p0Prev1
                p0Prev1 = p0Curr
            }
        }

        let invSqrt2 = 0.5.squareRoot()
        var pmm = 1.0
        var cs = SIMD2<Float64>(1.0, 0.0)
        var posSign = 1.0

        for m in 1...L {
            cs = simd_muladd(SIMD2<Float64>(repeating: cs.x), cs1, SIMD2<Float64>(-cs.y * cs1.y, cs.y * cs1.x))
            if condonShortley {
                posSign = -posSign
            }

            let fm = Float64(m)
            switch m {
            case 1:
                pmm = u * invSqrt2
            default:
                let ratio = Darwin.fma(2.0, fm, -1.0) / (2.0 * fm)
                pmm *= Darwin.sqrt(ratio) * u
            }

            let csPos = posSign * cs
            let csNeg = SIMD2<Float64>(cs.x, -cs.y)

            // Store l = m
            let ampMM = pmm * normalization.degreeScale(degree: m)
            let centerMM = m * (m + 1)
            output[centerMM + m] = Complex128(rawValue: complex_make(ampMM * csPos))
            output[centerMM - m] = Complex128(rawValue: complex_make(ampMM * csNeg))

            if m < L {
                let sqrt2mPlus1 = Darwin.sqrt(Darwin.fma(2.0, fm, 1.0))
                var pPrev2 = pmm
                var pPrev1 = sqrt2mPlus1 * z * pmm
                let l1 = m + 1
                let ampL1 = pPrev1 * normalization.degreeScale(degree: l1)
                let centerL1 = l1 * (l1 + 1)
                output[centerL1 + m] = Complex128(rawValue: complex_make(ampL1 * csPos))
                output[centerL1 - m] = Complex128(rawValue: complex_make(ampL1 * csNeg))

                if m + 2 <= L {
                    let mSq = fm * fm
                    var prevDenom = sqrt2mPlus1
                    for l in (m + 2)...L {
                        let fl = Float64(l)
                        let denom = Darwin.sqrt(Darwin.fma(fl, fl, -mSq))
                        let twoLMinusOne = Darwin.fma(2.0, fl, -1.0)
                        let pCurr = Darwin.fma(twoLMinusOne * z, pPrev1, -prevDenom * pPrev2) / denom
                        let ampL = pCurr * normalization.degreeScale(degree: l)
                        let centerL = l * (l + 1)
                        output[centerL + m] = Complex128(rawValue: complex_make(ampL * csPos))
                        output[centerL - m] = Complex128(rawValue: complex_make(ampL * csNeg))
                        pPrev2 = pPrev1
                        pPrev1 = pCurr
                        prevDenom = denom
                    }
                }
            }
        }
    }
}
