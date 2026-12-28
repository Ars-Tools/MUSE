//
//  Sparse+Eigen.swift
//  MUSE
//
@preconcurrency import Accelerate
import AltVec
import Dense
import Sparse

/// Computes the lowest (or shift-targeted) eigenpairs of a symmetric (real) or Hermitian (complex)
/// standard sparse eigenvalue problem `K φ = λ φ`.
public func eigs<Element: SparseSolverCompatibleElement>(
    _ K: some SparseMatrix<Element>,
    count k: Int,
    sigma: Element.Magnitude = .zero,
    maxEigenvalue: Optional<Element.Magnitude> = .none,
    tolerance: Optional<Element.Magnitude> = .none,
    maxSubspace: Optional<Int> = .none,
    seed: UInt64 = 0x9E3779B97F4A7C15
) throws -> SparseEigenResult<Element> {
    try SparseSolver<Element>.eigs(K,
                                   count: k,
                                   sigma: sigma,
                                   maxEigenvalue: maxEigenvalue,
                                   tolerance: tolerance,
                                   maxSubspace: maxSubspace,
                                   seed: seed)
}

/// Computes the lowest (or shift-targeted) eigenpairs of a symmetric (real) or Hermitian (complex)
/// generalized sparse eigenvalue problem `K φ = λ M φ` with positive-definite `M`.
public func eigs<Element: SparseSolverCompatibleElement>(
    _ K: some SparseMatrix<Element>,
    mass M: some SparseMatrix<Element>,
    count k: Int,
    sigma: Element.Magnitude = .zero,
    maxEigenvalue: Optional<Element.Magnitude> = .none,
    tolerance: Optional<Element.Magnitude> = .none,
    maxSubspace: Optional<Int> = .none,
    seed: UInt64 = 0x9E3779B97F4A7C15
) throws -> SparseEigenResult<Element> {
    try SparseSolver<Element>.eigs(K,
                                   mass: M,
                                   count: k,
                                   sigma: sigma,
                                   maxEigenvalue: maxEigenvalue,
                                   tolerance: tolerance,
                                   maxSubspace: maxSubspace,
                                   seed: seed)
}

extension SparseSolver {
    public static func eigs(
        _ K: some SparseMatrix<Element>,
        count k: Int,
        sigma: Element.Magnitude = .zero,
        maxEigenvalue: Optional<Element.Magnitude> = .none,
        tolerance: Optional<Element.Magnitude> = .none,
        maxSubspace: Optional<Int> = .none,
        seed: UInt64 = 0x9E3779B97F4A7C15
    ) throws -> SparseEigenResult<Element> {
        let n = K.rows
        guard n > 0, K.cols == n else {
            throw LinAlgError.invalidDimension("K must be non-empty square, got (\(K.rows), \(K.cols))")
        }
        guard k > 0 else {
            return SparseEigenResult<Element>(values: [],
                                              vectors: .init(rows: n, cols: 0, ldr: 1, ldc: n, store: []),
                                              iterations: 0)
        }
        let cscK = materializeCSC(K, symmetricOrHermitian: true)
        let triuK = extractUpperTriangle(cscK)
        return try Element.solveSymmetricEigen(n: n,
                                               triuK: triuK,
                                               triuM: .none,
                                               count: k,
                                               sigma: sigma,
                                               maxEigenvalue: maxEigenvalue,
                                               tolerance: tolerance,
                                               maxSubspace: maxSubspace,
                                               seed: seed)
    }

    public static func eigs(
        _ K: some SparseMatrix<Element>,
        mass M: some SparseMatrix<Element>,
        count k: Int,
        sigma: Element.Magnitude = .zero,
        maxEigenvalue: Optional<Element.Magnitude> = .none,
        tolerance: Optional<Element.Magnitude> = .none,
        maxSubspace: Optional<Int> = .none,
        seed: UInt64 = 0x9E3779B97F4A7C15
    ) throws -> SparseEigenResult<Element> {
        let n = K.rows
        guard n > 0, K.cols == n else {
            throw LinAlgError.invalidDimension("K must be non-empty square, got (\(K.rows), \(K.cols))")
        }
        guard M.rows == n, M.cols == n else {
            throw LinAlgError.invalidDimension("M shape (\(M.rows), \(M.cols)) must match K (\(n), \(n))")
        }
        guard k > 0 else {
            return SparseEigenResult<Element>(values: [],
                                              vectors: .init(rows: n, cols: 0, ldr: 1, ldc: n, store: []),
                                              iterations: 0)
        }
        let cscK = materializeCSC(K, symmetricOrHermitian: true)
        let triuK = extractUpperTriangle(cscK)
        let cscM = materializeCSC(M, symmetricOrHermitian: true)
        let triuM = extractUpperTriangle(cscM)
        return try Element.solveSymmetricEigen(n: n,
                                               triuK: triuK,
                                               triuM: .some(triuM),
                                               count: k,
                                               sigma: sigma,
                                               maxEigenvalue: maxEigenvalue,
                                               tolerance: tolerance,
                                               maxSubspace: maxSubspace,
                                               seed: seed)
    }
}

// MARK: - Block Krylov-Schur Shift-Invert Lanczos + Direct (K, M) Polish

package func shiftInvertLanczosKernel<Element: SparseSolverCompatibleElement>(
    n: Int,
    triuK: CSCStorage<Element>,
    triuM: Optional<CSCStorage<Element>>,
    count: Int,
    sigma: Element.Magnitude,
    maxEigenvalue: Optional<Element.Magnitude>,
    tolerance: Optional<Element.Magnitude>,
    maxSubspace: Optional<Int>,
    seed: UInt64
) throws -> SparseEigenResult<Element> {
    typealias Real = Element.Magnitude

    let kTarget = min(count, n)
    let userTol = tolerance ?? Element.defaultEigenTolerance
    let convTol = max(userTol * Real(0.05), Real.ulpOfOne * Real(16))

    // 1. Factorize A_eff = K - sigma_eff * M (retaining backingCSC inside Factorization for full lifetime safety)
    let (factor, sigmaEff, isPositiveDefinite, hadNullspaceShift) = try factorizeShiftInvertOperator(
        n: n, triuK: triuK, triuM: triuM, sigma: sigma
    )

    // Block width 6 when nullspace shift was triggered (capturing up to 6 rigid-body zero modes in 1 step),
    // and block width 4 on strictly SPD operators (balancing supernodal multi-RHS SparseSolve + AMX GEMM + Krylov degree!)
    let targetBlock = hadNullspaceShift ? 6 : 4
    let blockSize = (n >= 32 && kTarget >= 4) ? targetBlock : min(4, min(n, max(2, kTarget)))
    let checkStride = 4 * blockSize
    let guardModes = 4

    let rawDefault: Int = switch maxEigenvalue {
    case .some:
        min(n, max(kTarget + 4 * blockSize, 192))
    case .none:
        min(n, max(kTarget + 3 * blockSize, min(2 * kTarget + 32, 512)))
    }
    let defaultSubspace = min(n, max(rawDefault, 44))
    let minRequiredSubspace = min(n, kTarget + (kTarget < n ? 2 * blockSize : 0))
    let mMax = min(n, max(minRequiredSubspace, maxSubspace ?? defaultSubspace))
    let nKeepRestart = (mMax < n) ? min(mMax - blockSize, max(kTarget + blockSize, (9 * kTarget) / 8)) : kTarget
    let hasMass = (triuM != nil)

    // 2. Compact user-space magazine allocations (< 8 MB per buffer on typical FEM meshes, zero `TV` matrix!)
    let V = UnsafeMutablePointer<Element>.allocate(capacity: n * mMax)
    defer { V.deallocate() }
    let MV = hasMass ? UnsafeMutablePointer<Element>.allocate(capacity: n * mMax) : V
    defer { if hasMass { MV.deallocate() } }

    let blockScratchCols = (hasMass ? 2 : 1) * blockSize + 1
    let blockScratchBuf = UnsafeMutablePointer<Element>.allocate(capacity: n * blockScratchCols)
    defer { blockScratchBuf.deallocate() }
    let U = blockScratchBuf
    let MU = hasMass ? U.advanced(by: n * blockSize) : U
    let wVec = U.advanced(by: n * (hasMass ? 2 * blockSize : blockSize))

    // Small dense Rayleigh-Ritz workspace (only active columns 0..<mUsed touched, avoiding upfront page-faults)
    let hProjLen = mMax * max(blockSize, 1)
    let hCacheLen = mMax * mMax
    let hMatLen = mMax * mMax
    let zKeepCols = max(kTarget, nKeepRestart)
    let zKeepLen = mMax * max(zKeepCols, 1)
    let rNextLen = blockSize * blockSize
    let abLen = (2 * blockSize) * mMax
    let totalSmallElem = hProjLen + hCacheLen + hMatLen + zKeepLen + rNextLen + abLen
    let smallBuf = UnsafeMutablePointer<Element>.allocate(capacity: totalSmallElem)
    defer { smallBuf.deallocate() }

    var sOff = 0
    let hProj = smallBuf.advanced(by: sOff); sOff += hProjLen
    let Hcache = smallBuf.advanced(by: sOff); sOff += hCacheLen
    let Hmat = smallBuf.advanced(by: sOff); sOff += hMatLen
    let zKeep = smallBuf.advanced(by: sOff); sOff += zKeepLen
    let rNext = smallBuf.advanced(by: sOff); sOff += rNextLen
    let abBuf = smallBuf.advanced(by: sOff); sOff += abLen
    assert(sOff == totalSmallElem)

    // Lazy 2-panel Ritz workspace `[rPhi, rWork]`, sized only to `convergedCols` (~78 instead of 320 when early-stopped!)
    var ritzBufOpt: Optional<UnsafeMutablePointer<Element>> = .none
    var ritzCapCols = 0
    defer {
        if let ptr = ritzBufOpt {
            ptr.deallocate()
        }
    }
    func ensureRitzWorkspace(cols: Int) -> (UnsafeMutablePointer<Element>, UnsafeMutablePointer<Element>) {
        if let ptr = ritzBufOpt, ritzCapCols >= cols {
            return (ptr, ptr.advanced(by: n * ritzCapCols))
        }
        if let old = ritzBufOpt {
            old.deallocate()
        }
        let allocCols = max(cols, 16)
        let ptr = UnsafeMutablePointer<Element>.allocate(capacity: 2 * n * allocCols)
        ritzBufOpt = .some(ptr)
        ritzCapCols = allocCols
        return (ptr, ptr.advanced(by: n * allocCols))
    }

    let realBuf = UnsafeMutablePointer<Real>.allocate(capacity: 2 * mMax + blockSize)
    defer { realBuf.deallocate() }
    let ritzVals = realBuf
    let polishedVals = realBuf.advanced(by: mMax)
    let colPreNorms = realBuf.advanced(by: 2 * mMax)

    @inline(__always)
    func applyMassVector(_ src: UnsafePointer<Element>, _ dst: UnsafeMutablePointer<Element>) {
        switch triuM {
        case .some(let mCSC):
            dst.initialize(repeating: .zero, count: n)
            Element.MultiplySymmetricVector(n: n,
                                            colStart: mCSC.colStart,
                                            rowIndex: mCSC.rowIndex,
                                            valArray: mCSC.valArray,
                                            triangle: .upper,
                                            x: src,
                                            y: dst)
        case .none:
            if UnsafeMutablePointer(mutating: src) != dst {
                Element.Copy(x: src, inc: 1, y: dst, inc: 1, length: n)
            }
        }
    }

    @inline(__always)
    func applyMassBlock(_ src: UnsafePointer<Element>, _ dst: UnsafeMutablePointer<Element>, cols: Int) {
        switch triuM {
        case .some(let mCSC):
            dst.initialize(repeating: .zero, count: n * cols)
            Element.MultiplySymmetricMatrix(n: n,
                                            nrhs: cols,
                                            colStart: mCSC.colStart,
                                            rowIndex: mCSC.rowIndex,
                                            valArray: mCSC.valArray,
                                            triangle: .upper,
                                            X: src, ldX: n,
                                            Y: dst, ldY: n)
        case .none:
            if UnsafeMutablePointer(mutating: src) != dst {
                Element.Copy(x: src, inc: 1, y: dst, inc: 1, length: n * cols)
            }
        }
    }

    @inline(__always)
    func mNorm(_ vec: UnsafePointer<Element>, _ mVecOut: UnsafeMutablePointer<Element>) -> Real {
        applyMassVector(vec, mVecOut)
        let inner = Element.realPart(Element.hermitianInner(n: n, x: vec, y: mVecOut))
        return inner > .zero ? inner.squareRoot() : .zero
    }

    @inline(__always)
    func cgs2Vector(_ vec: UnsafeMutablePointer<Element>, againstVCols vCols: Int) {
        guard vCols > 0 else { return }
        for _ in 0..<2 {
            Element.GEMV(m: n, n: vCols, α: 1, a: MV, ld: n, op: Element.blasConjTransposeOp, x: vec, inc: 1, β: 0, y: hProj, inc: 1)
            Element.GEMV(m: n, n: vCols, α: -1, a: V, ld: n, op: .N, x: hProj, inc: 1, β: 1, y: vec, inc: 1)
        }
    }

    var rng = seed != 0 ? seed : 0x9E3779B97F4A7C15
    var basisCursor = 0

    // Generates a random/canonical vector M-orthogonal to both V[:, 0..<vCols] and U[:, 0..<uCols],
    // storing the normalized result into `(dstU, dstMU)`.
    func replenishOrthonormalColumn(vCols: Int,
                                    uCols: Int,
                                    dstU: UnsafeMutablePointer<Element>,
                                    dstMU: UnsafeMutablePointer<Element>) throws -> Bool {
        let maxTries = min(n + 8, 24)
        for attempt in 0..<maxTries {
            if attempt < 8 {
                for i in 0..<n { dstU[i] = Element.randomUnit(state: &rng) }
            } else {
                Element.Zero(x: dstU, inc: 1, length: n)
                dstU[basisCursor % n] = 1
                basisCursor &+= 1
            }
            let candInit = mNorm(dstU, wVec)
            if vCols == 0 && uCols == 0 && candInit <= Real.leastNormalMagnitude {
                throw LinAlgError.singularMatrix(operation: "eigs(mass M is not positive-definite)", status: -1)
            }
            cgs2Vector(dstU, againstVCols: vCols)
            if uCols > 0 {
                for _ in 0..<2 {
                    for p in 0..<uCols {
                        let up = U.advanced(by: p * n)
                        let mup = hasMass ? MU.advanced(by: p * n) : up
                        let c = Element.hermitianInner(n: n, x: mup, y: dstU)
                        Element.AXPY(n: n, alpha: Element.zero - c, x: up, y: dstU)
                    }
                }
            }
            let rNorm = mNorm(dstU, wVec)
            if rNorm > candInit * Real(1e-3) && rNorm > Real.leastNormalMagnitude {
                let inv = 1 / rNorm
                Element.scaleReal(n: n, alpha: inv, x: dstU)
                if hasMass {
                    Element.Copy(x: wVec, inc: 1, y: dstMU, inc: 1, length: n)
                    Element.scaleReal(n: n, alpha: inv, x: dstMU)
                }
                return true
            }
        }
        return false
    }

    // 3. Initial starting block V[:, 0..<b0] using a single batched M-multiply
    let b0 = min(blockSize, mMax)
    for c in 0..<b0 {
        let uCol = U.advanced(by: c * n)
        for i in 0..<n { uCol[i] = Element.randomUnit(state: &rng) }
    }
    applyMassBlock(U, MU, cols: b0)
    var mUsed = 0
    for c in 0..<b0 {
        let uCol = U.advanced(by: c * n)
        let muCol = hasMass ? MU.advanced(by: c * n) : uCol
        for _ in 0..<2 {
            for p in 0..<mUsed {
                let vp = V.advanced(by: p * n)
                let mvp = MV.advanced(by: p * n)
                let negC = Element.zero - Element.hermitianInner(n: n, x: mvp, y: uCol)
                Element.AXPY(n: n, alpha: negC, x: vp, y: uCol)
                if hasMass {
                    Element.AXPY(n: n, alpha: negC, x: mvp, y: muCol)
                }
            }
        }
        let inner = Element.realPart(Element.hermitianInner(n: n, x: uCol, y: muCol))
        let nrm = inner > .zero ? inner.squareRoot() : .zero
        if mUsed == 0 && nrm <= Real.leastNormalMagnitude {
            throw LinAlgError.singularMatrix(operation: "eigs(mass M is not positive-definite)", status: -1)
        }
        let dstV = V.advanced(by: mUsed * n)
        let dstMV = MV.advanced(by: mUsed * n)
        if nrm > Real.ulpOfOne * Real(128) && nrm > Real.leastNormalMagnitude {
            let inv = 1 / nrm
            Element.Copy(x: uCol, inc: 1, y: dstV, inc: 1, length: n)
            Element.scaleReal(n: n, alpha: inv, x: dstV)
            if hasMass {
                Element.Copy(x: muCol, inc: 1, y: dstMV, inc: 1, length: n)
                Element.scaleReal(n: n, alpha: inv, x: dstMV)
            }
            mUsed &+= 1
        } else if try replenishOrthonormalColumn(vCols: mUsed, uCols: 0, dstU: dstV, dstMU: dstMV) {
            mUsed &+= 1
        }
    }
    guard mUsed > 0 else {
        throw LinAlgError.singularMatrix(operation: "eigs(failed to initialize starting block)", status: -1)
    }

    let half = Element.fromReal(Real(1) / Real(2))

    func solveRayleighRitz(mDim: Int, isBanded: Bool, computeVectors: Bool) throws {
        let bandKD = 2 * blockSize - 1
        if isBanded && mDim > bandKD + 1 {
            let ldAB = bandKD + 1
            for c in 0..<mDim {
                let rMin = max(0, c - bandKD)
                let dstCol = abBuf.advanced(by: c * ldAB)
                if c < bandKD {
                    Element.Zero(x: dstCol, inc: 1, length: bandKD - c)
                }
                Element.Copy(x: Hcache.advanced(by: c * mMax + rMin),
                             inc: 1,
                             y: dstCol.advanced(by: bandKD + rMin - c),
                             inc: 1,
                             length: c - rMin + 1)
            }
            let info = Element.bandedHermitianEigen(m: mDim, kd: bandKD,
                                                    ab: abBuf, ldAB: ldAB,
                                                    w: ritzVals,
                                                    z: Hmat, ldZ: mMax,
                                                    computeVectors: computeVectors)
            guard info == 0 else {
                throw LinAlgError.convergenceFailed(operation: "eigs(RayleighRitz sbevd/hbevd)", iterations: mDim)
            }
            return
        }
        for c in 0..<mDim {
            Element.Copy(x: Hcache.advanced(by: c * mMax),
                         inc: 1,
                         y: Hmat.advanced(by: c * mMax),
                         inc: 1,
                         length: c + 1)
        }
        let info = Element.denseHermitianEigen(m: mDim, a: Hmat, ldA: mMax, w: ritzVals, computeVectors: computeVectors)
        guard info == 0 else {
            throw LinAlgError.convergenceFailed(operation: "eigs(RayleighRitz syev/heev)", iterations: mDim)
        }
    }

    func selectWantedRitzIndices(mDim: Int, maxCount: Int) -> Array<Int> {
        var wanted = Array<Int>()
        wanted.reserveCapacity(min(mDim, maxCount))
        switch isPositiveDefinite {
        case true:
            var idx = mDim - 1
            while idx >= 0 && wanted.count < maxCount {
                if ritzVals[idx] > Real.leastNormalMagnitude {
                    wanted.append(idx)
                }
                idx &-= 1
            }
        case false:
            var cands: Array<(Real, Int)> = []
            cands.reserveCapacity(mDim)
            for idx in 0..<mDim {
                let th = abs(ritzVals[idx])
                if th > Real.leastNormalMagnitude {
                    cands.append((th, idx))
                }
            }
            cands.sort { $0.0 > $1.0 }
            for (_, idx) in cands.prefix(maxCount) {
                wanted.append(idx)
            }
        }
        return wanted
    }

    // Exact O(b^2) scale-invariant M-norm Krylov-Schur residual: ||T φ_i - θ_i φ_i||_M = ||R_next * z_i[curStart..<mUsed]||_2
    @inline(__always)
    func ritzRelativeResidual(ritzIdx: Int, curStart: Int, curCols: Int, bNew: Int, thetaMax: Real) -> Real {
        if bNew == 0 { return .zero }
        let theta = abs(ritzVals[ritzIdx])
        let zBottom = Hmat.advanced(by: ritzIdx * mMax + curStart)
        var resSq: Real = .zero
        for p in 0..<bNew {
            var acc: Element = .zero
            for q in 0..<curCols {
                acc += rNext[q * blockSize + p] * zBottom[q]
            }
            let mag = acc.magnitude
            resSq += mag * mag
        }
        let denom = max(theta, thetaMax * Real.ulpOfOne)
        return resSq.squareRoot() / denom
    }

    // 4. Exact Block Krylov-Schur Loop with Zero-GEMM Subspace Residual Checks & Early Cutoff Stopping
    let maxRestarts = 20
    var curStart = 0
    var totalMatVecs = 0
    var convergedCols = 0
    var finalPhiPtr: Optional<UnsafeMutablePointer<Element>> = .none
    var prevBelowRecorded = 0
    let settleGate = max(convTol * Real(10), Real.ulpOfOne * Real(32))
    var nextPeriodicCheckAt = (maxEigenvalue != nil && isPositiveDefinite)
        ? min(mMax, max(48, 2 * checkStride))
        : mMax

    outerRestartLoop: for restart in 0..<maxRestarts {
        while true {
            let curCols = mUsed - curStart
            guard curCols > 0 else { break }

            // 4a. Batched multi-RHS supernodal SparseSolve: U[:, 0..<curCols] = A_eff^{-1} * MV[:, curStart..<mUsed]
            U.initialize(repeating: .zero, count: n * curCols)
            withExtendedLifetime(factor) {
                Element.Solve(factorization: factor.rawValue,
                              m: n, n: n, nrhs: curCols,
                              Y: MV.advanced(by: curStart * n), ldY: n, opY: .N,
                              X: U, ldX: n, opX: .N)
            }
            totalMatVecs &+= curCols

            for q in 0..<curCols {
                colPreNorms[q] = Element.Norm(n: n, x: U.advanced(by: q * n), inc: 1)
            }

            // 4b. Two-pass BLAS-3 Block CGS2 against V[:, 0..<mUsed], populating Hcache[:, curStart..<mUsed] for FREE!
            let hCur = Hcache.advanced(by: curStart * mMax)
            Element.GEMM(m: mUsed, n: curCols, k: n,
                         α: 1, a: MV, ld: n, op: Element.blasConjTransposeOp,
                         b: U, ld: n, op: .N,
                         β: 0, c: hCur, ld: mMax)
            Element.GEMM(m: n, n: curCols, k: mUsed,
                         α: -1, a: V, ld: n, op: .N,
                         b: hCur, ld: mMax, op: .N,
                         β: 1, c: U, ld: n)

            Element.GEMM(m: mUsed, n: curCols, k: n,
                         α: 1, a: MV, ld: n, op: Element.blasConjTransposeOp,
                         b: U, ld: n, op: .N,
                         β: 0, c: hProj, ld: mMax)
            Element.GEMM(m: n, n: curCols, k: mUsed,
                         α: -1, a: V, ld: n, op: .N,
                         b: hProj, ld: mMax, op: .N,
                         β: 1, c: U, ld: n)

            for q in 0..<curCols {
                Element.AXPY(n: mUsed,
                             alpha: 1,
                             x: hProj.advanced(by: q * mMax),
                             y: hCur.advanced(by: q * mMax))
            }
            for q in 0..<curCols {
                let c = curStart + q
                for p in 0...q {
                    let r = curStart + p
                    let avg = half * (Hcache[c * mMax + r] + Element.conjugate(Hcache[r * mMax + c]))
                    Hcache[c * mMax + r] = (r == c) ? Element.fromReal(Element.realPart(avg)) : avg
                }
            }

            // 4c. Batched M-multiply + intra-block M-QR: W_perp = U[:, 0..<bNew] * R_next[0..<bNew, 0..<curCols]
            Element.Zero(x: rNext, inc: 1, length: rNextLen)
            var bNew = 0
            if mUsed < n {
                applyMassBlock(U, MU, cols: curCols)
                let maxNew = min(curCols, n - mUsed)
                for q in 0..<curCols {
                    let uSrc = U.advanced(by: q * n)
                    let muSrc = hasMass ? MU.advanced(by: q * n) : uSrc
                    if bNew > 0 {
                        for _ in 0..<2 {
                            for p in 0..<bNew {
                                let up = U.advanced(by: p * n)
                                let mup = hasMass ? MU.advanced(by: p * n) : up
                                let coeff = Element.hermitianInner(n: n, x: mup, y: uSrc)
                                rNext[q * blockSize + p] += coeff
                                let negCoeff = Element.zero - coeff
                                Element.AXPY(n: n, alpha: negCoeff, x: up, y: uSrc)
                                if hasMass {
                                    Element.AXPY(n: n, alpha: negCoeff, x: mup, y: muSrc)
                                }
                            }
                        }
                    }
                    if bNew >= maxNew {
                        continue
                    }

                    let inner = Element.realPart(Element.hermitianInner(n: n, x: uSrc, y: muSrc))
                    var nrm = inner > .zero ? inner.squareRoot() : .zero
                    let depTol = Real.ulpOfOne * Real(64) * max(colPreNorms[q], 1)
                    let uDst = U.advanced(by: bNew * n)
                    let muDst = hasMass ? MU.advanced(by: bNew * n) : uDst

                    if nrm >= colPreNorms[q] * Real(1e-4) && nrm > depTol && nrm > Real.leastNormalMagnitude {
                        rNext[q * blockSize + bNew] = Element.fromReal(nrm)
                        let inv = 1 / nrm
                        if bNew != q {
                            Element.Copy(x: uSrc, inc: 1, y: uDst, inc: 1, length: n)
                            if hasMass { Element.Copy(x: muSrc, inc: 1, y: muDst, inc: 1, length: n) }
                        }
                        Element.scaleReal(n: n, alpha: inv, x: uDst)
                        if hasMass { Element.scaleReal(n: n, alpha: inv, x: muDst) }
                        bNew &+= 1
                    } else {
                        if nrm > depTol && nrm > Real.leastNormalMagnitude {
                            cgs2Vector(uSrc, againstVCols: mUsed)
                            for p in 0..<bNew {
                                let up = U.advanced(by: p * n)
                                let mup = hasMass ? MU.advanced(by: p * n) : up
                                let coeff = Element.hermitianInner(n: n, x: mup, y: uSrc)
                                rNext[q * blockSize + p] += coeff
                                Element.AXPY(n: n, alpha: Element.zero - coeff, x: up, y: uSrc)
                            }
                            nrm = mNorm(uSrc, wVec)
                        }
                        if nrm > depTol && nrm > Real.leastNormalMagnitude {
                            rNext[q * blockSize + bNew] = Element.fromReal(nrm)
                            let inv = 1 / nrm
                            if bNew != q {
                                Element.Copy(x: uSrc, inc: 1, y: uDst, inc: 1, length: n)
                            }
                            Element.scaleReal(n: n, alpha: inv, x: uDst)
                            if hasMass {
                                Element.Copy(x: wVec, inc: 1, y: muDst, inc: 1, length: n)
                                Element.scaleReal(n: n, alpha: inv, x: muDst)
                            }
                            bNew &+= 1
                        } else if try replenishOrthonormalColumn(vCols: mUsed, uCols: bNew, dstU: uDst, dstMU: muDst) {
                            rNext[q * blockSize + bNew] = .zero
                            bNew &+= 1
                        }
                    }
                }
            }

            let atSubspaceLimit = (mUsed == n) || (bNew == 0) || (mUsed + bNew > mMax)

            // 4d. Two-stage Zero-GEMM periodic `maxEigenvalue` early-stopping check:
            //     Stage 1 computes eigenvalues ONLY (`computeVectors: false`, ~0.08 ms);
            //     Stage 2 runs Divide-and-Conquer `sbevd`/`syevd` (`computeVectors: true`) ONLY once eigenvalues settle!
            if !atSubspaceLimit, let maxEig = maxEigenvalue, isPositiveDefinite, mUsed >= nextPeriodicCheckAt {
                try solveRayleighRitz(mDim: mUsed, isBanded: restart == 0, computeVectors: false)
                let wanted = selectWantedRitzIndices(mDim: mUsed, maxCount: kTarget)
                var belowCount = 0
                for rIdx in wanted {
                    if sigmaEff + (1 / ritzVals[rIdx]) <= maxEig {
                        belowCount &+= 1
                    } else {
                        break
                    }
                }
                if belowCount == wanted.count {
                    nextPeriodicCheckAt = min(mMax, mUsed + max(checkStride, mUsed / 2))
                } else {
                    let minConvSubspace = 2 * belowCount + 4 * blockSize
                    if mUsed < minConvSubspace {
                        nextPeriodicCheckAt = min(mMax, max(mUsed + checkStride, minConvSubspace))
                    } else {
                        nextPeriodicCheckAt = min(mMax, mUsed + checkStride)
                    }
                }
                if belowCount < kTarget && belowCount + 2 <= wanted.count {
                    var roughSettled = (prevBelowRecorded == belowCount)
                    if roughSettled && belowCount > 0 {
                        for checkIdx in [belowCount - 1, belowCount / 2] {
                            let thCur = ritzVals[wanted[checkIdx]]
                            if abs(thCur - polishedVals[checkIdx]) > settleGate * abs(thCur) {
                                roughSettled = false
                                break
                            }
                        }
                    }
                    for i in 0..<belowCount {
                        polishedVals[i] = ritzVals[wanted[i]]
                    }
                    prevBelowRecorded = belowCount

                    if roughSettled {
                        try solveRayleighRitz(mDim: mUsed, isBanded: restart == 0, computeVectors: true)
                        let effCheck = min(wanted.count, min(kTarget, belowCount + guardModes))
                        let thetaMax = abs(ritzVals[wanted[0]])
                        var belowAllConverged = true
                        var convergedAboveGuards = 0
                        for i in 0..<effCheck {
                            let rIdx = wanted[i]
                            let lamEst = sigmaEff + (1 / ritzVals[rIdx])
                            let relRes = ritzRelativeResidual(ritzIdx: rIdx,
                                                              curStart: curStart,
                                                              curCols: curCols,
                                                              bNew: bNew,
                                                              thetaMax: thetaMax)
                            if lamEst <= maxEig {
                                if relRes > convTol {
                                    belowAllConverged = false
                                    break
                                }
                            } else if relRes <= Real(1e-3) {
                                convergedAboveGuards &+= 1
                            }
                        }
                        if belowAllConverged && convergedAboveGuards >= 2 {
                            for (colOut, ritzIdx) in wanted.prefix(effCheck).enumerated() {
                                Element.Copy(x: Hmat.advanced(by: ritzIdx * mMax),
                                             inc: 1,
                                             y: zKeep.advanced(by: colOut * mUsed),
                                             inc: 1,
                                             length: mUsed)
                            }
                            let (rPhi, _) = ensureRitzWorkspace(cols: effCheck)
                            Element.GEMM(m: n, n: effCheck, k: mUsed,
                                         α: 1, a: V, ld: n, op: .N,
                                         b: zKeep, ld: mUsed, op: .N,
                                         β: 0, c: rPhi, ld: n)
                            convergedCols = effCheck
                            finalPhiPtr = .some(rPhi)
                            break outerRestartLoop
                        }
                    }
                }
            }

            // 4e. Append next block if subspace has room; otherwise run end-of-pass convergence / Thick Restart
            if !atSubspaceLimit {
                Element.Copy(x: U, inc: 1, y: V.advanced(by: mUsed * n), inc: 1, length: n * bNew)
                if hasMass {
                    Element.Copy(x: MU, inc: 1, y: MV.advanced(by: mUsed * n), inc: 1, length: n * bNew)
                }
                curStart = mUsed
                mUsed &+= bNew
                continue
            }

            // End of subspace pass (`mUsed == n` or `mUsed + bNew > mMax`)
            try solveRayleighRitz(mDim: mUsed, isBanded: restart == 0, computeVectors: true)

            var targetForPass = kTarget
            if let maxEig = maxEigenvalue, isPositiveDefinite {
                let allWanted = selectWantedRitzIndices(mDim: mUsed, maxCount: kTarget)
                var below = 0
                for rIdx in allWanted {
                    if sigmaEff + (1 / ritzVals[rIdx]) <= maxEig {
                        below &+= 1
                    } else {
                        break
                    }
                }
                if below < kTarget && below + guardModes <= allWanted.count {
                    targetForPass = below + guardModes
                }
            }

            let maxKeepCap = max(1, mMax - max(bNew, 1))
            let desiredKeep = (mUsed == n)
                ? targetForPass
                : min(maxKeepCap, max(targetForPass, min(nKeepRestart, targetForPass + 2 * blockSize)))
            let keepNow = min(mUsed, desiredKeep)
            let wantedIndices = selectWantedRitzIndices(mDim: mUsed, maxCount: keepNow)
            let actualKeep = wantedIndices.count
            guard actualKeep > 0 else {
                return SparseEigenResult<Element>(values: [],
                                                  vectors: .init(rows: n, cols: 0, ldr: 1, ldc: n, store: []),
                                                  iterations: totalMatVecs)
            }

            let checkCount = min(targetForPass, actualKeep)
            var allConverged = (mUsed == n) || (checkCount == targetForPass)
            if mUsed < n && allConverged {
                let thetaMax = abs(ritzVals[wantedIndices[0]])
                for i in 0..<checkCount {
                    let rIdx = wantedIndices[i]
                    let relRes = ritzRelativeResidual(ritzIdx: rIdx,
                                                      curStart: curStart,
                                                      curCols: curCols,
                                                      bNew: bNew,
                                                      thetaMax: thetaMax)
                    if relRes > convTol {
                        var aboveCutoff = false
                        if isPositiveDefinite, let maxEig = maxEigenvalue, i > 0 {
                            if sigmaEff + (1 / ritzVals[rIdx]) > maxEig {
                                aboveCutoff = true
                            }
                        }
                        if !aboveCutoff {
                            allConverged = false
                            break
                        }
                    }
                }
            }

            if allConverged || restart + 1 == maxRestarts {
                for (colOut, ritzIdx) in wantedIndices.prefix(checkCount).enumerated() {
                    Element.Copy(x: Hmat.advanced(by: ritzIdx * mMax),
                                 inc: 1,
                                 y: zKeep.advanced(by: colOut * mUsed),
                                 inc: 1,
                                 length: mUsed)
                }
                let (rPhi, _) = ensureRitzWorkspace(cols: checkCount)
                Element.GEMM(m: n, n: checkCount, k: mUsed,
                             α: 1, a: V, ld: n, op: .N,
                             b: zKeep, ld: mUsed, op: .N,
                             β: 0, c: rPhi, ld: n)
                convergedCols = checkCount
                finalPhiPtr = .some(rPhi)
                break outerRestartLoop
            }

            // 4f. Exact Block Krylov-Schur Thick Restart: V_new = [Φ_keep, U[:, 0..<bNew]]
            for (colOut, ritzIdx) in wantedIndices.enumerated() {
                Element.Copy(x: Hmat.advanced(by: ritzIdx * mMax),
                             inc: 1,
                             y: zKeep.advanced(by: colOut * mUsed),
                             inc: 1,
                             length: mUsed)
            }
            let (ritzPhi, ritzMV) = ensureRitzWorkspace(cols: actualKeep)
            Element.GEMM(m: n, n: actualKeep, k: mUsed,
                         α: 1, a: V, ld: n, op: .N,
                         b: zKeep, ld: mUsed, op: .N,
                         β: 0, c: ritzPhi, ld: n)
            if hasMass {
                Element.GEMM(m: n, n: actualKeep, k: mUsed,
                             α: 1, a: MV, ld: n, op: .N,
                             b: zKeep, ld: mUsed, op: .N,
                             β: 0, c: ritzMV, ld: n)
                Element.Copy(x: ritzMV, inc: 1, y: MV, inc: 1, length: n * actualKeep)
            }
            Element.Copy(x: ritzPhi, inc: 1, y: V, inc: 1, length: n * actualKeep)

            for c in 0..<actualKeep {
                if c > 0 {
                    Element.Zero(x: Hcache.advanced(by: c * mMax), inc: 1, length: c)
                }
                Hcache[c * mMax + c] = Element.fromReal(ritzVals[wantedIndices[c]])
            }

            if bNew > 0 {
                // Eliminate any ~1e-15 GEMM drift between U and Φ_keep without any extra SparseMultiply
                Element.GEMM(m: actualKeep, n: bNew, k: n,
                             α: 1, a: MV, ld: n, op: Element.blasConjTransposeOp,
                             b: U, ld: n, op: .N,
                             β: 0, c: hProj, ld: mMax)
                Element.GEMM(m: n, n: bNew, k: actualKeep,
                             α: -1, a: V, ld: n, op: .N,
                             b: hProj, ld: mMax, op: .N,
                             β: 1, c: U, ld: n)
                if hasMass {
                    Element.GEMM(m: n, n: bNew, k: actualKeep,
                                 α: -1, a: MV, ld: n, op: .N,
                                 b: hProj, ld: mMax, op: .N,
                                 β: 1, c: MU, ld: n)
                }
                Element.Copy(x: U, inc: 1, y: V.advanced(by: actualKeep * n), inc: 1, length: n * bNew)
                if hasMass {
                    Element.Copy(x: MU, inc: 1, y: MV.advanced(by: actualKeep * n), inc: 1, length: n * bNew)
                }
                curStart = actualKeep
                mUsed = actualKeep + bNew
            } else {
                let dstV = V.advanced(by: actualKeep * n)
                let dstMV = MV.advanced(by: actualKeep * n)
                guard try replenishOrthonormalColumn(vCols: actualKeep, uCols: 0, dstU: dstV, dstMU: dstMV) else {
                    convergedCols = checkCount
                    finalPhiPtr = .some(ritzPhi)
                    break outerRestartLoop
                }
                curStart = actualKeep
                mUsed = actualKeep + 1
            }
            prevBelowRecorded = 0
            nextPeriodicCheckAt = (maxEigenvalue != nil && isPositiveDefinite)
                ? min(mMax, mUsed + checkStride)
                : mMax
            break
        }
    }

    guard convergedCols > 0, let phiBase = finalPhiPtr else {
        return SparseEigenResult<Element>(values: [],
                                          vectors: .init(rows: n, cols: 0, ldr: 1, ldc: n, store: []),
                                          iterations: totalMatVecs)
    }

    // 5. Fast Batched Direct (K, M) Rayleigh-Ritz Polish on `phiBase[:, 0..<convergedCols]`
    Element.Copy(x: phiBase, inc: 1, y: V, inc: 1, length: n * convergedCols)
    let (_, kuPtr) = ensureRitzWorkspace(cols: convergedCols)
    kuPtr.initialize(repeating: .zero, count: n * convergedCols)
    Element.MultiplySymmetricMatrix(n: n,
                                    nrhs: convergedCols,
                                    colStart: triuK.colStart,
                                    rowIndex: triuK.rowIndex,
                                    valArray: triuK.valArray,
                                    triangle: .upper,
                                    X: V, ldX: n,
                                    Y: kuPtr, ldY: n)

    Element.GEMM(m: convergedCols, n: convergedCols, k: n,
                 α: 1,
                 a: V, ld: n, op: Element.blasConjTransposeOp,
                 b: kuPtr, ld: n, op: .N,
                 β: 0,
                 c: Hmat, ld: mMax)
    for c in 0..<convergedCols {
        for r in 0...c {
            let avg = half * (Hmat[c * mMax + r] + Element.conjugate(Hmat[r * mMax + c]))
            Hmat[c * mMax + r] = (r == c) ? Element.fromReal(Element.realPart(avg)) : avg
        }
    }

    let polishInfo = Element.denseHermitianEigen(m: convergedCols, a: Hmat, ldA: mMax, w: polishedVals)
    guard polishInfo == 0 else {
        throw LinAlgError.convergenceFailed(operation: "eigs(direct Rayleigh-Ritz polish)", iterations: totalMatVecs)
    }

    var keepIndices = Array<Int>()
    keepIndices.reserveCapacity(convergedCols)
    for i in 0..<convergedCols {
        if let maxEig = maxEigenvalue, polishedVals[i] > maxEig {
            continue
        }
        keepIndices.append(i)
    }

    let keepCount = keepIndices.count
    guard keepCount > 0 else {
        return SparseEigenResult<Element>(values: [],
                                          vectors: .init(rows: n, cols: 0, ldr: 1, ldc: n, store: []),
                                          iterations: totalMatVecs)
    }

    var eigenvalues = Array<Real>()
    eigenvalues.reserveCapacity(keepCount)
    for (colOut, idx) in keepIndices.enumerated() {
        eigenvalues.append(polishedVals[idx])
        Element.Copy(x: Hmat.advanced(by: idx * mMax),
                     inc: 1,
                     y: zKeep.advanced(by: colOut * convergedCols),
                     inc: 1,
                     length: convergedCols)
    }

    let vecStore = Array<Element>(unsafeUninitializedCapacity: n * keepCount) { buf, initialized in
        let outPtr = buf.baseAddress.unsafelyUnwrapped
        Element.GEMM(m: n, n: keepCount, k: convergedCols,
                     α: 1,
                     a: V, ld: n, op: .N,
                     b: zKeep, ld: convergedCols, op: .N,
                     β: 0,
                     c: outPtr, ld: n)
        initialized = n * keepCount
    }

    return SparseEigenResult<Element>(
        values: eigenvalues,
        vectors: .init(rows: n, cols: keepCount, ldr: 1, ldc: n, store: vecStore),
        iterations: totalMatVecs
    )
}

private func factorizeShiftInvertOperator<Element: SparseSolverCompatibleElement>(
    n: Int,
    triuK: CSCStorage<Element>,
    triuM: Optional<CSCStorage<Element>>,
    sigma: Element.Magnitude
) throws -> (SparseSolver<Element>.Factorization, Element.Magnitude, Bool, Bool) {
    typealias Real = Element.Magnitude
    let symKind = Element.defaultSymmetricKind
    var kMax: Real = .zero
    for v in triuK.valArray {
        let m = v.magnitude
        if m > kMax { kMax = m }
    }
    if kMax <= .zero { kMax = 1 }

    var probeRng: UInt64 = 0xD1B54A32D192ED03
    let probeRHS = Array<Element>(unsafeUninitializedCapacity: n) { buf, count in
        for i in 0..<n {
            buf[i] = Element.fromReal(1) + Element.fromReal(Real(0.25)) * Element.randomUnit(state: &probeRng)
        }
        count = n
    }
    let rhsNorm = Element.Norm(n: n, x: probeRHS, inc: 1)
    let maxAcceptableAmp = 1 / Real.ulpOfOne.squareRoot()

    func isWellConditionedFactor(_ raw: Element.SparseOpaqueFactorization, shiftedCSC: CSCStorage<Element>) -> Bool {
        var sol = Array<Element>(repeating: .zero, count: n)
        var ax = Array<Element>(repeating: .zero, count: n)
        withExtendedLifetime(shiftedCSC) {
            Element.SolveVector(factorization: raw, n: n, b: probeRHS, x: &sol)
            Element.MultiplySymmetricVector(n: n,
                                            colStart: shiftedCSC.colStart,
                                            rowIndex: shiftedCSC.rowIndex,
                                            valArray: shiftedCSC.valArray,
                                            triangle: .upper,
                                            x: sol,
                                            y: &ax)
        }
        let solNorm = Element.Norm(n: n, x: sol, inc: 1)
        if !solNorm.isFinite || solNorm * kMax > maxAcceptableAmp * max(rhsNorm, 1) {
            return false
        }
        for i in 0..<n {
            ax[i] -= probeRHS[i]
        }
        let resNorm = Element.Norm(n: n, x: ax, inc: 1)
        return resNorm.isFinite && resNorm <= Real.ulpOfOne.squareRoot() * Real(10) * max(rhsNorm, 1)
    }

    // Pass 1: Exact SPD/HPD Cholesky at user-requested sigma (fast path — skips scanning triuM when K is SPD!)
    let exactShifted = shiftedUpperTriangle(triuK: triuK, triuM: triuM, sigma: sigma)
    let rawChol0 = Element.Factorization(type: SparseFactorizationCholesky,
                                         m: n, n: n,
                                         colStart: exactShifted.colStart,
                                         rowIndex: exactShifted.rowIndex,
                                         valArray: exactShifted.valArray,
                                         symmetry: symKind,
                                         opA: .N)
    if Element.FactorizationStatus(factorization: rawChol0) == SparseStatusOK &&
       isWellConditionedFactor(rawChol0, shiftedCSC: exactShifted) {
        return (SparseSolver<Element>.Factorization(rawValue: rawChol0, backingCSC: .some(exactShifted)), sigma, true, false)
    }
    var lastStatus = Element.FactorizationStatus(factorization: rawChol0)
    Element.Cleanup(factorization: rawChol0)

    // Pass 2: Adaptive positive shift (sigmaEff = sigma - eps) for semi-definite K >= 0 (e.g., rigid-body zero modes)
    let scale = characteristicScaleRatio(triuK: triuK, triuM: triuM)
    let baseEps = Element.shiftRegularizationBase * scale
    let multipliers: Array<Real> = [1, 10, 100]
    for mult in multipliers {
        let sigmaTry = sigma - baseEps * mult
        let shifted = shiftedUpperTriangle(triuK: triuK, triuM: triuM, sigma: sigmaTry)
        let rawChol = Element.Factorization(type: SparseFactorizationCholesky,
                                            m: n, n: n,
                                            colStart: shifted.colStart,
                                            rowIndex: shifted.rowIndex,
                                            valArray: shifted.valArray,
                                            symmetry: symKind,
                                            opA: .N)
        lastStatus = Element.FactorizationStatus(factorization: rawChol)
        if lastStatus == SparseStatusOK && isWellConditionedFactor(rawChol, shiftedCSC: shifted) {
            return (SparseSolver<Element>.Factorization(rawValue: rawChol, backingCSC: .some(shifted)), sigmaTry, true, true)
        }
        Element.Cleanup(factorization: rawChol)
    }

    // Pass 3: Indefinite LDLT for interior shifts (sigma > lambda_min) or indefinite symmetric/Hermitian K
    let ldltShifts: Array<Real> = [sigma, sigma - baseEps, sigma - baseEps * 10]
    for sigmaTry in ldltShifts {
        let shifted = shiftedUpperTriangle(triuK: triuK, triuM: triuM, sigma: sigmaTry)
        let rawLDLT = Element.Factorization(type: SparseFactorizationLDLT,
                                            m: n, n: n,
                                            colStart: shifted.colStart,
                                            rowIndex: shifted.rowIndex,
                                            valArray: shifted.valArray,
                                            symmetry: symKind,
                                            opA: .N)
        lastStatus = Element.FactorizationStatus(factorization: rawLDLT)
        if lastStatus == SparseStatusOK && isWellConditionedFactor(rawLDLT, shiftedCSC: shifted) {
            return (SparseSolver<Element>.Factorization(rawValue: rawLDLT, backingCSC: .some(shifted)), sigmaTry, false, true)
        }
        Element.Cleanup(factorization: rawLDLT)
    }

    throw LinAlgError.factorizationFailed(operation: "eigs(SparseFactor)", status: Int(lastStatus.rawValue))
}
