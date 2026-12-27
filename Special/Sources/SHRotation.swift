//
//  SHRotation.swift
//  MUSE
//
//  3D rotation of real spherical harmonics via the Ivanic–Ruedenberg recurrence.
//

import Darwin
import simd

/// Block-diagonal 3D rotation operator $M(R) = \bigoplus_{\ell=0}^L R^{(\ell)}$ for real spherical harmonics
/// in ACN ordering.
///
/// Satisfies exact rotation covariance for any $R \in SO(3)$ across `.orthonormal`, `.n3d`, and `.sn3d`:
/// $$\mathbf{y}(R \mathbf{u}) = M(R) \, \mathbf{y}(\mathbf{u}) \qquad \forall \mathbf{u} \in S^2,$$
/// where $\mathbf{y}(\mathbf{u})$ is evaluated by ``SphericalHarmonics/evaluateReal(maxDegree:direction:normalization:condonShortley:)``
/// with matching `condonShortley` setting.
///
/// Equivalently, if an acoustic / Ambisonic field $f(\mathbf{u}) = \sum_{\ell,m} c_{\ell,m} Y_{\ell,m}(\mathbf{u})$
/// is actively rotated by $R$ ($f'(\mathbf{u}) = f(R^{-1}\mathbf{u})$), its rotated ACN coefficients are
/// $\mathbf{c}' = M(R) \, \mathbf{c}$. Passing `transpose = true` applies $M(R)^\top = M(R^{-1})$
/// (passive / listener-frame rotation $f(\mathbf{u}) \mapsto f(R\mathbf{u})$).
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
    /// Block $\ell$ begins at offset $\frac{\ell(2\ell - 1)(2\ell + 1)}{3}$ and has $(2\ell + 1)^2$ entries.
    private var storage: [Float64]

    // MARK: - Block Geometry Helpers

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
            rotation: simd_matrix3x3(quaternion.normalized),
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
        let L = self.maxDegree
        let cs = self.condonShortley
        storage.withUnsafeMutableBufferPointer { buffer in
            Self.computeBlocks(
                maxDegree: L,
                rotation: rotation,
                condonShortley: cs,
                into: buffer.baseAddress!
            )
        }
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
            rotation: simd_matrix3x3(quaternion.normalized),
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

    // MARK: - Applying the Rotation (RT-Safe Pointer & Array APIs)

    /// Applies the precomputed block-diagonal SH rotation to an ACN vector of length `(maxDegree + 1)^2`.
    ///
    /// Safe even when `UnsafePointer(output) == input` (in-place rotation) for `maxDegree <= 64`,
    /// with zero heap allocations and zero locks.
    public func apply(
        input: UnsafePointer<Float64>,
        output: UnsafeMutablePointer<Float64>,
        transpose: Bool = false
    ) {
        let L = maxDegree
        storage.withUnsafeBufferPointer { buf in
            let blocks = buf.baseAddress!
            withUnsafeTemporaryAllocation(of: Float64.self, capacity: 2 * L + 1) { temp in
                let tmpPtr = temp.baseAddress!
                for l in 0...L {
                    let dim = 2 * l + 1
                    let acnBase = l * l
                    let blockBase = Self.blockOffset(degree: l)
                    for i in 0..<dim {
                        tmpPtr[i] = input[acnBase + i]
                    }
                    if !transpose {
                        for r in 0..<dim {
                            var sum = 0.0
                            let rowOffset = blockBase + r * dim
                            for c in 0..<dim {
                                sum += blocks[rowOffset + c] * tmpPtr[c]
                            }
                            output[acnBase + r] = sum
                        }
                    } else {
                        for r in 0..<dim {
                            var sum = 0.0
                            for c in 0..<dim {
                                sum += blocks[blockBase + c * dim + r] * tmpPtr[c]
                            }
                            output[acnBase + r] = sum
                        }
                    }
                }
            }
        }
    }

    /// Returns the rotated ACN coefficient vector of length `(maxDegree + 1)^2`.
    public func apply(_ coefficients: [Float64], transpose: Bool = false) -> [Float64] {
        let count = SphericalHarmonics.componentCount(maxDegree: maxDegree)
        precondition(coefficients.count >= count, "coefficients array shorter than (maxDegree + 1)^2")
        return Array<Float64>(unsafeUninitializedCapacity: count) { outBuf, initializedCount in
            coefficients.withUnsafeBufferPointer { inBuf in
                apply(input: inBuf.baseAddress!, output: outBuf.baseAddress!, transpose: transpose)
            }
            initializedCount = count
        }
    }

    // MARK: - Static One-Shot Rotation APIs (Zero-Allocation & Convenience)

    /// Computes and applies a 3D real SH rotation on the fly from a $3 \times 3$ rotation matrix
    /// without heap allocation (uses temporary stack workspace for adjacent $\ell-1, \ell$ blocks).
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
        _ = normalization // Block-diagonal SH rotation is identical across .orthonormal, .n3d, .sn3d

        // l = 0
        output[0] = input[0]
        guard L >= 1 else { return }

        let maxDim = 2 * L + 1
        let blockCap = maxDim * maxDim
        // Allocate workspace for R^(1) (9) + prevBlock (blockCap) + currBlock (blockCap) + slice (maxDim)
        withUnsafeTemporaryAllocation(of: Float64.self, capacity: 9 + 2 * blockCap + maxDim) { scratch in
            let r1 = scratch.baseAddress!
            var prevBlock = r1 + 9
            var currBlock = prevBlock + blockCap
            let slice = currBlock + blockCap

            fillDegree1Block(rotation: rotation, into: r1)

            // Initialize prevBlock = R^(1) (un-phased Ivanic–Ruedenberg basis)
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
                    swap(&prevBlock, &currBlock)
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
            rotation: simd_matrix3x3(quaternion.normalized),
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
            coefficients.withUnsafeBufferPointer { inBuf in
                rotate(
                    maxDegree: L,
                    rotation: rotation,
                    normalization: normalization,
                    condonShortley: condonShortley,
                    transpose: transpose,
                    input: inBuf.baseAddress!,
                    output: outBuf.baseAddress!
                )
            }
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
            rotation: simd_matrix3x3(quaternion.normalized),
            normalization: normalization,
            condonShortley: condonShortley,
            transpose: transpose,
            coefficients: coefficients
        )
    }

    // MARK: - Ivanic–Ruedenberg Recurrence Implementation

    /// Fills the $3 \times 3$ degree-1 block $R^{(1)}$ (for `condonShortley == false`, ordering $m = -1, 0, +1 \leftrightarrow y, z, x$).
    ///
    /// In Apple `simd`, `rotation[col][row]` represents entry $R_{\text{row}, \text{col}}$ with indices $(x, y, z) = (0, 1, 2)$:
    /// $(R \mathbf{u})_{\text{row}} = \sum_{\text{col}} R_{\text{row}, \text{col}} u_{\text{col}}$.
    /// Mapping $(u_y, u_z, u_x)^\top \mapsto (u'_y, u'_z, u'_x)^\top$ gives:
    /// $$R^{(1)} = \begin{pmatrix} R_{yy} & R_{yz} & R_{yx} \\ R_{zy} & R_{zz} & R_{zx} \\ R_{xy} & R_{xz} & R_{xx} \end{pmatrix}.$$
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

    /// Computes all packed blocks $R^{(0)} \dots R^{(L)}$ into `out`.
    private static func computeBlocks(
        maxDegree L: Int,
        rotation: simd_double3x3,
        condonShortley: Bool,
        into out: UnsafeMutablePointer<Float64>
    ) {
        // l = 0
        out[0] = 1.0
        guard L >= 1 else { return }

        // First compute un-phased Ivanic–Ruedenberg blocks sequentially in `out`
        let r1Ptr = out + blockOffset(degree: 1)
        fillDegree1Block(rotation: rotation, into: r1Ptr)

        if L >= 2 {
            for l in 2...L {
                let prevPtr = out + blockOffset(degree: l - 1)
                let currPtr = out + blockOffset(degree: l)
                computeNextBlock(degree: l, r1: r1Ptr, prevBlock: prevPtr, currBlock: currPtr)
            }
        }

        // If Condon–Shortley phase (-1)^|m| is requested, conjugate each block by S_{m,m} = (-1)^|m|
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

    /// Computes $R^{(\ell)}$ (un-phased Ivanic–Ruedenberg basis) from $R^{(1)}$ and $R^{(\ell-1)}$.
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

        @inline(__always)
        func r1Entry(_ i: Int, _ j: Int) -> Float64 {
            r1[(i + 1) * 3 + (j + 1)]
        }

        @inline(__always)
        func prevEntry(_ mu: Int, _ nu: Int) -> Float64 {
            prevBlock[(mu + l - 1) * prevDim + (nu + l - 1)]
        }

        // Centered P tensor helper _i P^l_{mu, m'} (with 1998 erratum for m' = -l)
        @inline(__always)
        func pTensor(_ i: Int, _ mu: Int, _ mp: Int) -> Float64 {
            if mp == l {
                return r1Entry(i, 1) * prevEntry(mu, l - 1) - r1Entry(i, -1) * prevEntry(mu, -l + 1)
            } else if mp == -l {
                return r1Entry(i, 1) * prevEntry(mu, -l + 1) + r1Entry(i, -1) * prevEntry(mu, l - 1)
            } else {
                return r1Entry(i, 0) * prevEntry(mu, mp)
            }
        }

        for m in -l...l {
            let absM = abs(m)
            let fm = Float64(m)
            let fAbsM = Float64(absM)
            let rowOffset = (m + l) * dim

            for mp in -l...l {
                let fmp = Float64(mp)
                let denom: Float64 = (abs(mp) == l)
                    ? (2.0 * fl * (2.0 * fl - 1.0))
                    : ((fl + fmp) * (fl - fmp))

                // u * U term (vanishes when |m| == l)
                var total = 0.0
                let uNum = (fl + fm) * (fl - fm)
                if uNum > 0.0 {
                    let uCoeff = Darwin.sqrt(uNum / denom)
                    let uTerm = pTensor(0, m, mp)
                    total += uCoeff * uTerm
                }

                // v * V term
                let deltaM0: Float64 = (m == 0) ? 1.0 : 0.0
                let vNum = (1.0 + deltaM0) * (fl + fAbsM - 1.0) * (fl + fAbsM)
                if vNum > 0.0 {
                    let vCoeff = 0.5 * Darwin.sqrt(vNum / denom) * (1.0 - 2.0 * deltaM0)
                    let vTerm: Float64
                    if m == 0 {
                        vTerm = pTensor(1, 1, mp) + pTensor(-1, -1, mp)
                    } else if m > 0 {
                        if m == 1 {
                            vTerm = 2.0.squareRoot() * pTensor(1, 0, mp)
                        } else {
                            vTerm = pTensor(1, m - 1, mp) - pTensor(-1, -m + 1, mp)
                        }
                    } else {
                        if m == -1 {
                            vTerm = 2.0.squareRoot() * pTensor(-1, 0, mp)
                        } else {
                            vTerm = pTensor(1, m + 1, mp) + pTensor(-1, -m - 1, mp)
                        }
                    }
                    total += vCoeff * vTerm
                }

                // w * W term (vanishes when m == 0 or l - |m| <= 1)
                if m != 0 {
                    let wNum = (fl - fAbsM - 1.0) * (fl - fAbsM)
                    if wNum > 0.0 {
                        let wCoeff = -0.5 * Darwin.sqrt(wNum / denom)
                        let wTerm: Float64
                        if m > 0 {
                            wTerm = pTensor(1, m + 1, mp) + pTensor(-1, -m - 1, mp)
                        } else {
                            wTerm = pTensor(1, m - 1, mp) - pTensor(-1, -m + 1, mp)
                        }
                        total += wCoeff * wTerm
                    }
                }

                currBlock[rowOffset + (mp + l)] = total
            }
        }
    }

    /// Applies an un-phased block $R^{(\ell)}$ (optionally conjugated by $(-1)^{|m|}$ and/or transposed) to degree $\ell$.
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
        let dim = 2 * l + 1
        let acnBase = l * l
        for i in 0..<dim {
            let m = i - l
            let s: Float64 = (condonShortley && ((abs(m) & 1) != 0)) ? -1.0 : 1.0
            sliceScratch[i] = s * input[acnBase + i]
        }
        if !transpose {
            for r in 0..<dim {
                var sum = 0.0
                let rowOffset = r * dim
                for c in 0..<dim {
                    sum += unphasedBlock[rowOffset + c] * sliceScratch[c]
                }
                let m = r - l
                let s: Float64 = (condonShortley && ((abs(m) & 1) != 0)) ? -1.0 : 1.0
                output[acnBase + r] = s * sum
            }
        } else {
            for r in 0..<dim {
                var sum = 0.0
                for c in 0..<dim {
                    sum += unphasedBlock[c * dim + r] * sliceScratch[c]
                }
                let m = r - l
                let s: Float64 = (condonShortley && ((abs(m) & 1) != 0)) ? -1.0 : 1.0
                output[acnBase + r] = s * sum
            }
        }
    }
}
