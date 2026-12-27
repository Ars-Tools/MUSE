//
//  SHRotation.swift
//  MUSE
//
//  3D rotation of real spherical harmonics via the Ivanic–Ruedenberg recurrence,
//  accelerated with SIMD3/simd_double3x3 and BLAS dgemv.
//

import Darwin
import simd
import BLAS
import AltVec

/// Block-diagonal 3D rotation operator $M(R) = \bigoplus_{\ell=0}^L R^{(\ell)}$ for real spherical harmonics
/// in ACN ordering.
///
/// Satisfies exact rotation covariance for any $R \in SO(3)$ across `.orthonormal`, `.n3d`, and `.sn3d`:
/// $$\mathbf{y}(R \mathbf{u}) = M(R) \, \mathbf{y}(\mathbf{u}) \qquad \forall \mathbf{u} \in S^2,$$
/// where $\mathbf{y}(\mathbf{u})$ is evaluated by ``SphericalHarmonics/evaluateReal(maxDegree:direction:normalization:condonShortley:)``
/// with matching `condonShortley` setting.
///
/// Reference:
/// - J. Ivanic & K. Ruedenberg, *J. Phys. Chem.* **100**, 6342–6347 (1996);
///   Erratum, *J. Phys. Chem. A* **102**, 9099 (1998).
public struct SHRotation: Sendable {
    /// Maximum spherical harmonic degree $L \ge 0$.
    public let maxDegree: Int

    /// Normalization convention (within each degree $\ell$, `.orthonormal`, `.n3d`, and `.sn3d`
    /// share the identical orthogonal $(2\ell + 1) \times (2\ell + 1)$ rotation block $R^{(\ell)}$).
    public var normalization: SHNormalization

    /// Whether the target real spherical harmonic basis includes the Condon–Shortley $(-1)^{|m|}$ phase.
    public var condonShortley: Bool

    /// Packed row-major blocks $R^{(0)}, R^{(1)}, \dots, R^{(L)}$.
    private var storage: [Float64]

    // MARK: - Block Geometry & SO(3) Builders

    /// Packed storage offset of block $\ell$: $\sum_{k=0}^{\ell-1} (2k + 1)^2 = \frac{\ell(2\ell - 1)(2\ell + 1)}{3}$.
    @inlinable
    @inline(__always)
    public static func blockOffset(degree l: Int) -> Int {
        (l * (2 * l - 1) * (2 * l + 1)) / 3
    }

    /// Total number of packed `Float64` entries across blocks $0 \dots L$.
    @inlinable
    @inline(__always)
    public static func totalBlockElements(maxDegree L: Int) -> Int {
        ((L + 1) * (2 * L + 1) * (2 * L + 3)) / 3
    }

    /// Converts a quaternion to an active $3 \times 3$ rotation matrix $R \in SO(3)$ using SIMD3 dot, cross, and FMA:
    /// $$R \mathbf{v} = (w^2 - \|\mathbf{u}\|^2)\mathbf{v} + 2(\mathbf{u}\cdot\mathbf{v})\mathbf{u} + 2w(\mathbf{u}\times\mathbf{v}).$$
    @inlinable
    @inline(__always)
    public static func fromQuaternion(_ q: simd_quatd) -> simd_double3x3 {
        let len2 = simd_length_squared(q.vector)
        guard len2 > 0.0 else { return matrix_identity_double3x3 }
        let qv = q.vector * simd_rsqrt(len2)
        let u = SIMD3<Float64>(qv.x, qv.y, qv.z)
        let w = qv.w
        let twoU = u + u
        let twoW = w + w
        let diag = Darwin.fma(-1.0, simd_dot(u, u), w * w)

        let e0 = SIMD3<Float64>(1.0, 0.0, 0.0)
        let e1 = SIMD3<Float64>(0.0, 1.0, 0.0)
        let e2 = SIMD3<Float64>(0.0, 0.0, 1.0)

        let c0 = simd_muladd(
            SIMD3<Float64>(repeating: twoU.x), u,
            simd_muladd(SIMD3<Float64>(repeating: twoW), simd_cross(u, e0), SIMD3<Float64>(diag, 0.0, 0.0))
        )
        let c1 = simd_muladd(
            SIMD3<Float64>(repeating: twoU.y), u,
            simd_muladd(SIMD3<Float64>(repeating: twoW), simd_cross(u, e1), SIMD3<Float64>(0.0, diag, 0.0))
        )
        let c2 = simd_muladd(
            SIMD3<Float64>(repeating: twoU.z), u,
            simd_muladd(SIMD3<Float64>(repeating: twoW), simd_cross(u, e2), SIMD3<Float64>(0.0, 0.0, diag))
        )
        return simd_double3x3(c0, c1, c2)
    }

    /// Constructs an active right-handed ZYZ Euler rotation matrix $R = R_z(\alpha) R_y(\beta) R_z(\gamma) \in SO(3)$
    /// using SIMD3 FMA column composition.
    @inlinable
    @inline(__always)
    public static func fromEulerZYZ(alpha: Float64, beta: Float64, gamma: Float64) -> simd_double3x3 {
        let ca = Darwin.cos(alpha), sa = Darwin.sin(alpha)
        let cb = Darwin.cos(beta), sb = Darwin.sin(beta)
        let cg = Darwin.cos(gamma), sg = Darwin.sin(gamma)

        // Columns of R_z(alpha) * R_y(beta)
        let ab0 = SIMD3<Float64>(ca * cb, sa * cb, -sb)
        let ab1 = SIMD3<Float64>(-sa, ca, 0.0)
        let c2 = SIMD3<Float64>(ca * sb, sa * sb, cb)

        // Post-multiply first two columns by R_z(gamma) via SIMD3 FMA
        let c0 = simd_muladd(SIMD3<Float64>(repeating: cg), ab0, sg * ab1)
        let c1 = simd_muladd(SIMD3<Float64>(repeating: -sg), ab0, cg * ab1)
        return simd_double3x3(c0, c1, c2)
    }

    // MARK: - Initializers & Zero-Allocation Update

    /// Precomputes the real spherical harmonic rotation blocks up to `maxDegree` from a $3 \times 3$ rotation matrix.
    public init(
        maxDegree L: Int,
        rotation: simd_double3x3,
        normalization: SHNormalization = .sn3d,
        condonShortley: Bool = false
    ) {
        precondition(L >= 0, "maxDegree must be non-negative")
        self.maxDegree = L
        self.normalization = normalization
        self.condonShortley = condonShortley
        let totalCount = Self.totalBlockElements(maxDegree: L)
        self.storage = Array<Float64>(unsafeUninitializedCapacity: totalCount) { buffer, initializedCount in
            Self.computeBlocks(
                maxDegree: L,
                rotation: rotation,
                condonShortley: condonShortley,
                into: buffer.baseAddress!
            )
            initializedCount = totalCount
        }
    }

    /// Precomputes the real spherical harmonic rotation blocks up to `maxDegree` from a unit quaternion.
    public init(
        maxDegree L: Int,
        quaternion: simd_quatd,
        normalization: SHNormalization = .sn3d,
        condonShortley: Bool = false
    ) {
        self.init(
            maxDegree: L,
            rotation: Self.fromQuaternion(quaternion),
            normalization: normalization,
            condonShortley: condonShortley
        )
    }

    /// Precomputes the real spherical harmonic rotation blocks up to `maxDegree` from active ZYZ Euler angles.
    public init(
        maxDegree L: Int,
        alpha: Float64,
        beta: Float64,
        gamma: Float64,
        normalization: SHNormalization = .sn3d,
        condonShortley: Bool = false
    ) {
        self.init(
            maxDegree: L,
            rotation: Self.fromEulerZYZ(alpha: alpha, beta: beta, gamma: gamma),
            normalization: normalization,
            condonShortley: condonShortley
        )
    }

    /// Recomputes all rotation blocks in place for a new $3 \times 3$ rotation matrix.
    ///
    /// Performs zero heap allocations when `self` is uniquely referenced.
    public mutating func update(
        rotation: simd_double3x3,
        normalization: SHNormalization? = nil,
        condonShortley: Bool? = nil
    ) {
        if let normalization { self.normalization = normalization }
        if let condonShortley { self.condonShortley = condonShortley }
        Self.computeBlocks(
            maxDegree: maxDegree,
            rotation: rotation,
            condonShortley: self.condonShortley,
            into: &storage
        )
    }

    /// Recomputes all rotation blocks in place for a new unit quaternion.
    ///
    /// Performs zero heap allocations when `self` is uniquely referenced.
    public mutating func update(
        quaternion: simd_quatd,
        normalization: SHNormalization? = nil,
        condonShortley: Bool? = nil
    ) {
        update(
            rotation: Self.fromQuaternion(quaternion),
            normalization: normalization,
            condonShortley: condonShortley
        )
    }

    // MARK: - Inspection

    /// Returns $R^{(\ell)}_{m, m'}$ for $-\ell \le m, m' \le \ell$.
    public func element(degree l: Int, row m: Int, column mPrime: Int) -> Float64 {
        precondition(l >= 0 && l <= maxDegree, "degree out of range")
        precondition(m >= -l && m <= l && mPrime >= -l && mPrime <= l, "order out of range")
        let dim = 2 * l + 1
        let base = Self.blockOffset(degree: l)
        return storage[base + (m + l) * dim + (mPrime + l)]
    }

    /// Returns the $(2\ell + 1) \times (2\ell + 1)$ rotation block $R^{(\ell)}$ in row-major order
    /// ($m, m' \in [-\ell, \ell]$).
    public func blockMatrix(degree l: Int) -> [Float64] {
        precondition(l >= 0 && l <= maxDegree, "degree out of range")
        let dim = 2 * l + 1
        let count = dim * dim
        let base = Self.blockOffset(degree: l)
        return Array(storage[base..<(base + count)])
    }

    // MARK: - Applying the Rotation (RT-Safe SIMD + BLAS Pointer & Array APIs)

    /// Applies the precomputed block-diagonal SH rotation to an ACN vector of length `(maxDegree + 1)^2`.
    ///
    /// Safe even when `UnsafePointer(output) == input` (in-place rotation), with zero heap allocations.
    public func apply(
        input: UnsafePointer<Float64>,
        output: UnsafeMutablePointer<Float64>,
        transpose: Bool = false
    ) {
        let L = maxDegree
        output[0] = input[0]
        guard L >= 1 else { return }

        storage.withUnsafeBufferPointer { buf in
            let blocks = buf.baseAddress!

            // l = 1 via hardware simd_double3x3 * SIMD3<Float64>
            let b1 = blocks + 1
            let row0 = SIMD3<Float64>(b1[0], b1[1], b1[2])
            let row1 = SIMD3<Float64>(b1[3], b1[4], b1[5])
            let row2 = SIMD3<Float64>(b1[6], b1[7], b1[8])
            let v1 = SIMD3<Float64>(input[1], input[2], input[3])
            let out1 = transpose
                ? (simd_double3x3(row0, row1, row2) * v1)
                : (simd_double3x3(rows: [row0, row1, row2]) * v1)
            output[1] = out1.x
            output[2] = out1.y
            output[3] = out1.z

            guard L >= 2 else { return }

            let op: op_t = transpose ? .N : .T
            withUnsafeTemporaryAllocation(of: Float64.self, capacity: 2 * L + 1) { temp in
                let tmpPtr = temp.baseAddress!
                for l in 2...L {
                    let dim = 2 * l + 1
                    let acnBase = l * l
                    let blockPtr = blocks + Self.blockOffset(degree: l)
                    copy(dim, input.advanced(by: acnBase), 1, tmpPtr, 1)
                    Float64.GEMV(
                        m: dim, n: dim,
                        α: 1.0,
                        a: blockPtr, ld: dim, op: op,
                        x: tmpPtr, inc: 1,
                        β: 0.0,
                        y: output.advanced(by: acnBase), inc: 1
                    )
                }
            }
        }
    }

    /// Returns the rotated ACN coefficient vector of length `(maxDegree + 1)^2`.
    public func apply(_ coefficients: [Float64], transpose: Bool = false) -> [Float64] {
        let count = SphericalHarmonics.componentCount(maxDegree: maxDegree)
        precondition(coefficients.count >= count, "coefficients array shorter than (maxDegree + 1)^2")
        return Array<Float64>(unsafeUninitializedCapacity: count) { outBuf, initializedCount in
            apply(input: coefficients, output: outBuf.baseAddress!, transpose: transpose)
            initializedCount = count
        }
    }

    // MARK: - Static One-Shot Rotation APIs (Zero-Allocation & Convenience)

    /// Computes and applies a 3D real SH rotation on the fly from a $3 \times 3$ rotation matrix
    /// without heap allocation.
    public static func rotate(
        maxDegree L: Int,
        rotation: simd_double3x3,
        normalization: SHNormalization = .sn3d,
        condonShortley: Bool = false,
        transpose: Bool = false,
        input: UnsafePointer<Float64>,
        output: UnsafeMutablePointer<Float64>
    ) {
        precondition(L >= 0, "maxDegree must be non-negative")
        _ = normalization

        output[0] = input[0]
        guard L >= 1 else { return }

        let maxDim = 2 * L + 1
        let blockCap = maxDim * maxDim
        withUnsafeTemporaryAllocation(of: Float64.self, capacity: 9 + 2 * blockCap + maxDim) { scratch in
            let r1 = scratch.baseAddress!
            var prevBlock = r1 + 9
            var currBlock = prevBlock + blockCap
            let slice = currBlock + blockCap

            fillDegree1Block(rotation: rotation, into: r1)
            for idx in 0..<9 {
                prevBlock[idx] = r1[idx]
            }
            applyBlock(
                degree: 1,
                unphasedBlock: prevBlock,
                condonShortley: condonShortley,
                transpose: transpose,
                input: input,
                output: output,
                sliceScratch: slice
            )

            if L >= 2 {
                for l in 2...L {
                    computeNextBlock(degree: l, r1: r1, prevBlock: prevBlock, currBlock: currBlock)
                    applyBlock(
                        degree: l,
                        unphasedBlock: currBlock,
                        condonShortley: condonShortley,
                        transpose: transpose,
                        input: input,
                        output: output,
                        sliceScratch: slice
                    )
                    Swift.swap(&prevBlock, &currBlock)
                }
            }
        }
    }

    /// Computes and applies a 3D real SH rotation on the fly from a unit quaternion without heap allocation.
    public static func rotate(
        maxDegree L: Int,
        quaternion: simd_quatd,
        normalization: SHNormalization = .sn3d,
        condonShortley: Bool = false,
        transpose: Bool = false,
        input: UnsafePointer<Float64>,
        output: UnsafeMutablePointer<Float64>
    ) {
        rotate(
            maxDegree: L,
            rotation: fromQuaternion(quaternion),
            normalization: normalization,
            condonShortley: condonShortley,
            transpose: transpose,
            input: input,
            output: output
        )
    }

    /// Convenience wrapper returning the rotated ACN coefficient array for a $3 \times 3$ rotation matrix.
    public static func rotate(
        maxDegree L: Int,
        rotation: simd_double3x3,
        normalization: SHNormalization = .sn3d,
        condonShortley: Bool = false,
        transpose: Bool = false,
        coefficients: [Float64]
    ) -> [Float64] {
        let count = SphericalHarmonics.componentCount(maxDegree: L)
        precondition(coefficients.count >= count, "coefficients array shorter than (maxDegree + 1)^2")
        return Array<Float64>(unsafeUninitializedCapacity: count) { outBuf, initializedCount in
            rotate(
                maxDegree: L,
                rotation: rotation,
                normalization: normalization,
                condonShortley: condonShortley,
                transpose: transpose,
                input: coefficients,
                output: outBuf.baseAddress!
            )
            initializedCount = count
        }
    }

    /// Convenience wrapper returning the rotated ACN coefficient array for a unit quaternion.
    public static func rotate(
        maxDegree L: Int,
        quaternion: simd_quatd,
        normalization: SHNormalization = .sn3d,
        condonShortley: Bool = false,
        transpose: Bool = false,
        coefficients: [Float64]
    ) -> [Float64] {
        rotate(
            maxDegree: L,
            rotation: fromQuaternion(quaternion),
            normalization: normalization,
            condonShortley: condonShortley,
            transpose: transpose,
            coefficients: coefficients
        )
    }

    // MARK: - Ivanic–Ruedenberg Recurrence Implementation

    @inline(__always)
    private static func fillDegree1Block(rotation R: simd_double3x3, into out: UnsafeMutablePointer<Float64>) {
        let rxx = R[0][0], rxy = R[1][0], rxz = R[2][0]
        let ryx = R[0][1], ryy = R[1][1], ryz = R[2][1]
        let rzx = R[0][2], rzy = R[1][2], rzz = R[2][2]

        // Row m = -1 (y)
        out[0] = ryy; out[1] = ryz; out[2] = ryx
        // Row m = 0 (z)
        out[3] = rzy; out[4] = rzz; out[5] = rzx
        // Row m = +1 (x)
        out[6] = rxy; out[7] = rxz; out[8] = rxx
    }

    private static func computeBlocks(
        maxDegree L: Int,
        rotation: simd_double3x3,
        condonShortley: Bool,
        into out: UnsafeMutablePointer<Float64>
    ) {
        out[0] = 1.0
        switch L {
        case 0:
            return
        case 1:
            fillDegree1Block(rotation: rotation, into: out + 1)
        default:
            let r1Ptr = out + 1
            fillDegree1Block(rotation: rotation, into: r1Ptr)
            for l in 2...L {
                let prevPtr = out + blockOffset(degree: l - 1)
                let currPtr = out + blockOffset(degree: l)
                computeNextBlock(degree: l, r1: r1Ptr, prevBlock: prevPtr, currBlock: currPtr)
            }
        }

        if condonShortley {
            for l in 1...L {
                let dim = 2 * l + 1
                let base = out + blockOffset(degree: l)
                for m in -l...l {
                    let rowParity = abs(m) & 1
                    let rIdx = m + l
                    for mp in -l...l {
                        let colParity = abs(mp) & 1
                        if (rowParity ^ colParity) != 0 {
                            base[rIdx * dim + (mp + l)] = -base[rIdx * dim + (mp + l)]
                        }
                    }
                }
            }
        }
    }

    /// Computes $R^{(\ell)}$ (un-phased Ivanic–Ruedenberg basis) from $R^{(1)}$ and $R^{(\ell-1)}$ using FMA and `switch`.
    @inline(__always)
    private static func computeNextBlock(
        degree l: Int,
        r1: UnsafePointer<Float64>,
        prevBlock: UnsafePointer<Float64>,
        currBlock: UnsafeMutablePointer<Float64>
    ) {
        let dim = 2 * l + 1
        let prevDim = 2 * l - 1
        let fl = Float64(l)
        let twoLMinusOne = Darwin.fma(2.0, fl, -1.0)
        let edgeDenom = (2.0 * fl) * twoLMinusOne
        let sqrt2 = 2.0.squareRoot()

        @inline(__always)
        func r1RowOffset(_ i: Int) -> Int {
            switch i {
            case -1: return 0
            case 0: return 3
            case 1: return 6
            default: return (i + 1) * 3
            }
        }

        @inline(__always)
        func prevEntry(_ mu: Int, _ nu: Int) -> Float64 {
            prevBlock[(mu + l - 1) * prevDim + (nu + l - 1)]
        }

        // Centered P tensor helper _i P^l_{mu, m'} (with 1998 erratum for m' = -l)
        @inline(__always)
        func pTensor(_ i: Int, _ mu: Int, _ mp: Int) -> Float64 {
            let rOff = r1RowOffset(i)
            switch mp {
            case l:
                return Darwin.fma(
                    r1[rOff + 2], prevEntry(mu, l - 1),
                    -r1[rOff] * prevEntry(mu, -l + 1)
                )
            case -l:
                return Darwin.fma(
                    r1[rOff + 2], prevEntry(mu, -l + 1),
                    r1[rOff] * prevEntry(mu, l - 1)
                )
            default:
                return r1[rOff + 1] * prevEntry(mu, mp)
            }
        }

        for m in -l...l {
            let absM = abs(m)
            let fm = Float64(m)
            let fAbsM = Float64(absM)
            let rowOffset = (m + l) * dim
            let uNum = Darwin.fma(fl, fl, -(fm * fm))
            let deltaM0: Float64 = (m == 0) ? 1.0 : 0.0
            let vNum = (1.0 + deltaM0) * (fl + fAbsM - 1.0) * (fl + fAbsM)
            let vSign = Darwin.fma(-2.0, deltaM0, 1.0)
            let wNum = (m == 0) ? 0.0 : ((fl - fAbsM - 1.0) * (fl - fAbsM))

            for mp in -l...l {
                let fmp = Float64(mp)
                let invDenom: Float64 = switch abs(mp) {
                case l:
                    1.0 / edgeDenom
                default:
                    1.0 / Darwin.fma(fl, fl, -(fmp * fmp))
                }

                var total = 0.0

                // u * U term
                if uNum > 0.0 {
                    let uCoeff = Darwin.sqrt(uNum * invDenom)
                    total = Darwin.fma(uCoeff, pTensor(0, m, mp), total)
                }

                // v * V term
                if vNum > 0.0 {
                    let vCoeff = 0.5 * Darwin.sqrt(vNum * invDenom) * vSign
                    let vTerm: Float64 = switch m {
                    case 0:
                        pTensor(1, 1, mp) + pTensor(-1, -1, mp)
                    case 1:
                        sqrt2 * pTensor(1, 0, mp)
                    case -1:
                        sqrt2 * pTensor(-1, 0, mp)
                    case 2...:
                        pTensor(1, m - 1, mp) - pTensor(-1, -m + 1, mp)
                    case ...(-2):
                        pTensor(1, m + 1, mp) + pTensor(-1, -m - 1, mp)
                    default:
                        0.0
                    }
                    total = Darwin.fma(vCoeff, vTerm, total)
                }

                // w * W term
                if wNum > 0.0 {
                    let wCoeff = -0.5 * Darwin.sqrt(wNum * invDenom)
                    let wTerm: Float64 = switch m {
                    case 0:
                        0.0
                    case 1...:
                        pTensor(1, m + 1, mp) + pTensor(-1, -m - 1, mp)
                    case ...(-1):
                        pTensor(1, m - 1, mp) - pTensor(-1, -m + 1, mp)
                    default:
                        0.0
                    }
                    total = Darwin.fma(wCoeff, wTerm, total)
                }

                currBlock[rowOffset + (mp + l)] = total
            }
        }
    }

    /// Applies an un-phased block $R^{(\ell)}$ via `simd_double3x3` (`l == 1`) or `BLAS` `dgemv` (`l >= 2`).
    @inline(__always)
    private static func applyBlock(
        degree l: Int,
        unphasedBlock: UnsafePointer<Float64>,
        condonShortley: Bool,
        transpose: Bool,
        input: UnsafePointer<Float64>,
        output: UnsafeMutablePointer<Float64>,
        sliceScratch: UnsafeMutablePointer<Float64>
    ) {
        switch l {
        case 0:
            output[0] = input[0]
        case 1:
            let phase = condonShortley ? SIMD3<Float64>(-1.0, 1.0, -1.0) : SIMD3<Float64>(repeating: 1.0)
            let v = SIMD3<Float64>(input[1], input[2], input[3]) * phase
            let r0 = SIMD3<Float64>(unphasedBlock[0], unphasedBlock[1], unphasedBlock[2])
            let r1 = SIMD3<Float64>(unphasedBlock[3], unphasedBlock[4], unphasedBlock[5])
            let r2 = SIMD3<Float64>(unphasedBlock[6], unphasedBlock[7], unphasedBlock[8])
            let prod = (transpose
                ? (simd_double3x3(r0, r1, r2) * v)
                : (simd_double3x3(rows: [r0, r1, r2]) * v)) * phase
            output[1] = prod.x
            output[2] = prod.y
            output[3] = prod.z
        default:
            let dim = 2 * l + 1
            let acnBase = l * l
            let outSlice = output.advanced(by: acnBase)
            if condonShortley {
                for i in 0..<dim {
                    let s: Float64 = ((abs(i - l) & 1) != 0) ? -1.0 : 1.0
                    sliceScratch[i] = s * input[acnBase + i]
                }
            } else {
                copy(dim, input.advanced(by: acnBase), 1, sliceScratch, 1)
            }

            let op: op_t = transpose ? .N : .T
            Float64.GEMV(
                m: dim, n: dim,
                α: 1.0,
                a: unphasedBlock, ld: dim, op: op,
                x: sliceScratch, inc: 1,
                β: 0.0,
                y: outSlice, inc: 1
            )

            if condonShortley {
                for r in 0..<dim {
                    if (abs(r - l) & 1) != 0 {
                        outSlice[r] = -outSlice[r]
                    }
                }
            }
        }
    }
}
