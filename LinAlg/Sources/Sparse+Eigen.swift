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

// MARK: - Thick-Restarted Block Shift-Invert Lanczos (Krylov-Schur) + Direct (K, M) Rayleigh-Ritz Polish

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
    let convTol = min(userTol * Real(5e-2), Real.ulpOfOne.squareRoot())

    // 1. Factorize A_eff = K - sigma_eff * M (retaining backingCSC inside Factorization for full lifetime safety)
    let (factor, sigmaEff, isPositiveDefinite) = try factorizeShiftInvertOperator(
        n: n, triuK: triuK, triuM: triuM, sigma: sigma
    )

    let blockSize = min(4, min(n, max(2, kTarget)))
    let defaultSubspace = min(n, max(3 * kTarget + 20, 44))
    let mMax = min(n, max(kTarget + (kTarget < n ? blockSize : 0), maxSubspace ?? defaultSubspace))
    let nKeepRestart = (mMax < n) ? min(mMax - blockSize, max(kTarget + blockSize, (3 * kTarget) / 2)) : kTarget
    let hasMass = (triuM != nil)

    // 2. Single flat workspace allocation for Element buffers (zero nested withUnsafeMutableBufferPointer pyramids)
    let vLen = n * mMax
    let mvLen = hasMass ? (n * mMax) : 0
    let tvLen = n * mMax
    let ritzPhiLen = n * nKeepRestart
    let ritzTPhiLen = n * nKeepRestart
    let ritzMVLen = hasMass ? (n * nKeepRestart) : 0
    let uLen = n * max(blockSize, kTarget)
    let wLen = n
    let hProjLen = mMax * max(blockSize, nKeepRestart)
    let hMatLen = mMax * mMax
    let zKeepLen = mMax * nKeepRestart
    let totalElem = vLen + mvLen + tvLen + ritzPhiLen + ritzTPhiLen + ritzMVLen + uLen + wLen + hProjLen + hMatLen + zKeepLen

    let elemBuf = UnsafeMutablePointer<Element>.allocate(capacity: totalElem)
    elemBuf.initialize(repeating: .zero, count: totalElem)
    defer {
        elemBuf.deinitialize(count: totalElem)
        elemBuf.deallocate()
    }

    var offset = 0
    let V = elemBuf.advanced(by: offset); offset += vLen
    let MV = hasMass ? elemBuf.advanced(by: offset) : V; offset += mvLen
    let TV = elemBuf.advanced(by: offset); offset += tvLen
    let ritzPhi = elemBuf.advanced(by: offset); offset += ritzPhiLen
    let ritzTPhi = elemBuf.advanced(by: offset); offset += ritzTPhiLen
    let ritzMV = hasMass ? elemBuf.advanced(by: offset) : ritzPhi; offset += ritzMVLen
    let U = elemBuf.advanced(by: offset); offset += uLen
    let wVec = elemBuf.advanced(by: offset); offset += wLen
    let hProj = elemBuf.advanced(by: offset); offset += hProjLen
    let Hmat = elemBuf.advanced(by: offset); offset += hMatLen
    let zKeep = elemBuf.advanced(by: offset); offset += zKeepLen
    assert(offset == totalElem)

    let totalReal = mMax + kTarget
    let realBuf = UnsafeMutablePointer<Real>.allocate(capacity: totalReal)
    realBuf.initialize(repeating: .zero, count: totalReal)
    defer {
        realBuf.deinitialize(count: totalReal)
        realBuf.deallocate()
    }
    let ritzVals = realBuf
    let polishedVals = realBuf.advanced(by: mMax)

    @inline(__always)
    func applyMassVector(_ src: UnsafePointer<Element>, _ dst: UnsafeMutablePointer<Element>) {
        switch triuM {
        case .some(let mCSC):
            Element.MultiplySymmetricVector(n: n,
                                            colStart: mCSC.colStart,
                                            rowIndex: mCSC.rowIndex,
                                            valArray: mCSC.valArray,
                                            triangle: .upper,
                                            x: src,
                                            y: dst)
        case .none:
            Element.Copy(x: src, inc: 1, y: dst, inc: 1, length: n)
        }
    }

    @inline(__always)
    func mNorm(_ vec: UnsafePointer<Element>, _ mVecOut: UnsafeMutablePointer<Element>) -> Real {
        applyMassVector(vec, mVecOut)
        let inner = Element.realPart(Element.hermitianInner(n: n, x: vec, y: mVecOut))
        return inner > .zero ? inner.squareRoot() : .zero
    }

    @inline(__always)
    func cgs2Vector(_ vec: UnsafeMutablePointer<Element>, againstCols cols: Int) {
        guard cols > 0 else { return }
        for _ in 0..<2 {
            Element.GEMV(m: n, n: cols, α: 1, a: MV, ld: n, op: Element.blasConjTransposeOp, x: vec, inc: 1, β: 0, y: hProj, inc: 1)
            Element.GEMV(m: n, n: cols, α: -1, a: V, ld: n, op: .N, x: hProj, inc: 1, β: 1, y: vec, inc: 1)
        }
    }

    var rng = seed != 0 ? seed : 0x9E3779B97F4A7C15
    var basisCursor = 0

    func appendOrthonormalColumn(from candidate: UnsafeMutablePointer<Element>, preNorm: Real, at colIdx: Int) throws -> Bool {
        cgs2Vector(candidate, againstCols: colIdx)
        var nrm = mNorm(candidate, wVec)
        if nrm < preNorm * Real(1e-3) && nrm > Real.leastNormalMagnitude {
            Element.GEMV(m: n, n: colIdx, α: 1, a: MV, ld: n, op: Element.blasConjTransposeOp, x: candidate, inc: 1, β: 0, y: hProj, inc: 1)
            Element.GEMV(m: n, n: colIdx, α: -1, a: V, ld: n, op: .N, x: hProj, inc: 1, β: 1, y: candidate, inc: 1)
            nrm = mNorm(candidate, wVec)
        }

        let depTol = Real.ulpOfOne * Real(32) * max(preNorm, 1)
        if nrm > depTol && nrm > Real.leastNormalMagnitude {
            let inv = 1 / nrm
            let dstV = V.advanced(by: colIdx * n)
            Element.Copy(x: candidate, inc: 1, y: dstV, inc: 1, length: n)
            Element.scaleReal(n: n, alpha: inv, x: dstV)
            if hasMass {
                let dstMV = MV.advanced(by: colIdx * n)
                Element.Copy(x: wVec, inc: 1, y: dstMV, inc: 1, length: n)
                Element.scaleReal(n: n, alpha: inv, x: dstMV)
            }
            return true
        }

        let maxTries = min(n + 8, 24)
        for attempt in 0..<maxTries {
            if attempt < 8 {
                for i in 0..<n { candidate[i] = Element.randomUnit(state: &rng) }
            } else {
                Element.Zero(x: candidate, inc: 1, length: n)
                candidate[basisCursor % n] = 1
                basisCursor &+= 1
            }
            let candInit = mNorm(candidate, wVec)
            if colIdx == 0 && candInit <= Real.leastNormalMagnitude {
                throw LinAlgError.singularMatrix(operation: "eigs(mass M is not positive-definite)", status: -1)
            }
            cgs2Vector(candidate, againstCols: colIdx)
            let rNorm = mNorm(candidate, wVec)
            if rNorm > candInit * Real(1e-3) && rNorm > Real.leastNormalMagnitude {
                let inv = 1 / rNorm
                let dstV = V.advanced(by: colIdx * n)
                Element.Copy(x: candidate, inc: 1, y: dstV, inc: 1, length: n)
                Element.scaleReal(n: n, alpha: inv, x: dstV)
                if hasMass {
                    let dstMV = MV.advanced(by: colIdx * n)
                    Element.Copy(x: wVec, inc: 1, y: dstMV, inc: 1, length: n)
                    Element.scaleReal(n: n, alpha: inv, x: dstMV)
                }
                return true
            }
        }
        return false
    }

    // 3. Initial starting block V[:, 0..<b0]
    let b0 = min(blockSize, mMax)
    var mUsed = 0
    for c in 0..<b0 {
        let uCol = U.advanced(by: c * n)
        for i in 0..<n { uCol[i] = Element.randomUnit(state: &rng) }
        let pNorm = mNorm(uCol, wVec)
        let ok = try appendOrthonormalColumn(from: uCol, preNorm: pNorm, at: mUsed)
        if ok { mUsed &+= 1 }
    }
    guard mUsed > 0 else {
        throw LinAlgError.singularMatrix(operation: "eigs(failed to initialize starting block)", status: -1)
    }

    // 4. Thick-Restarted Block Krylov-Schur Loop
    let maxRestarts = 20
    var curStart = 0
    var tvComputedUpTo = 0
    var totalMatVecs = 0
    var convergedCols = 0

    for restart in 0..<maxRestarts {
        while curStart < mUsed {
            let curCols = mUsed - curStart
            withExtendedLifetime(factor) {
                Element.Solve(factorization: factor.rawValue,
                              m: n, n: n, nrhs: curCols,
                              Y: MV.advanced(by: curStart * n), ldY: n, opY: .N,
                              X: TV.advanced(by: curStart * n), ldX: n, opX: .N)
            }
            tvComputedUpTo = mUsed
            totalMatVecs &+= curCols

            if mUsed >= mMax {
                break
            }

            let nextCap = min(curCols, mMax - mUsed)
            Element.Copy(x: TV.advanced(by: curStart * n), inc: 1, y: U, inc: 1, length: n * nextCap)

            var colPreNorms = Array<Real>(repeating: 1, count: nextCap)
            for q in 0..<nextCap {
                colPreNorms[q] = mNorm(U.advanced(by: q * n), wVec)
            }

            // BLAS-3 Block CGS2 projection against V[:, 0..<mUsed]
            Element.GEMM(m: mUsed, n: nextCap, k: n,
                         α: 1, a: MV, ld: n, op: Element.blasConjTransposeOp,
                         b: U, ld: n, op: .N,
                         β: 0, c: hProj, ld: mMax)
            Element.GEMM(m: n, n: nextCap, k: mUsed,
                         α: -1, a: V, ld: n, op: .N,
                         b: hProj, ld: mMax, op: .N,
                         β: 1, c: U, ld: n)

            let prevEnd = mUsed
            for q in 0..<nextCap {
                if mUsed >= mMax { break }
                let uCol = U.advanced(by: q * n)
                let ok = try appendOrthonormalColumn(from: uCol, preNorm: colPreNorms[q], at: mUsed)
                if !ok { break }
                mUsed &+= 1
            }
            curStart = prevEnd
        }

        if tvComputedUpTo < mUsed {
            let remCols = mUsed - tvComputedUpTo
            withExtendedLifetime(factor) {
                Element.Solve(factorization: factor.rawValue,
                              m: n, n: n, nrhs: remCols,
                              Y: MV.advanced(by: tvComputedUpTo * n), ldY: n, opY: .N,
                              X: TV.advanced(by: tvComputedUpTo * n), ldX: n, opX: .N)
            }
            tvComputedUpTo = mUsed
            totalMatVecs &+= remCols
        }

        // Solve projected Hermitian eigenproblem H = (MV)^H * (TV) of size mUsed x mUsed
        Element.GEMM(m: mUsed, n: mUsed, k: n,
                     α: 1,
                     a: MV, ld: n, op: Element.blasConjTransposeOp,
                     b: TV, ld: n, op: .N,
                     β: 0,
                     c: Hmat, ld: mMax)
        let half = Element.fromReal(Real(1) / Real(2))
        for c in 0..<mUsed {
            for r in 0...c {
                let avg = half * (Hmat[c * mMax + r] + Element.conjugate(Hmat[r * mMax + c]))
                Hmat[c * mMax + r] = (r == c) ? Element.fromReal(Element.realPart(avg)) : avg
                Hmat[r * mMax + c] = Element.conjugate(Hmat[c * mMax + r])
            }
        }
        let info = Element.denseHermitianEigen(m: mUsed, a: Hmat, ldA: mMax, w: ritzVals)
        guard info == 0 else {
            throw LinAlgError.convergenceFailed(operation: "eigs(RayleighRitz syev/heev)", iterations: totalMatVecs)
        }

        // Order Ritz indices by wantedness: descending theta for SPD Cholesky, descending |theta| for indefinite LDLT
        let keepNow = min(mUsed, (mUsed == n) ? kTarget : nKeepRestart)
        var wantedIndices = Array<Int>()
        wantedIndices.reserveCapacity(keepNow)
        switch isPositiveDefinite {
        case true:
            var idx = mUsed - 1
            while idx >= 0 && wantedIndices.count < keepNow {
                if ritzVals[idx] > Real.leastNormalMagnitude {
                    wantedIndices.append(idx)
                }
                idx &-= 1
            }
        case false:
            var cands: Array<(Real, Int)> = []
            cands.reserveCapacity(mUsed)
            for idx in 0..<mUsed {
                let th = abs(ritzVals[idx])
                if th > Real.leastNormalMagnitude {
                    cands.append((th, idx))
                }
            }
            cands.sort { $0.0 > $1.0 }
            for (_, idx) in cands.prefix(keepNow) {
                wantedIndices.append(idx)
            }
        }

        let actualKeep = wantedIndices.count
        guard actualKeep > 0 else {
            return SparseEigenResult<Element>(values: [],
                                              vectors: .init(rows: n, cols: 0, ldr: 1, ldc: n, store: []),
                                              iterations: totalMatVecs)
        }

        for (colOut, ritzIdx) in wantedIndices.enumerated() {
            Element.Copy(x: Hmat.advanced(by: ritzIdx * mMax),
                         inc: 1,
                         y: zKeep.advanced(by: colOut * mUsed),
                         inc: 1,
                         length: mUsed)
        }

        // Form Ritz vectors ritzPhi = V * zKeep and operator images ritzTPhi = TV * zKeep via BLAS-3 GEMM
        Element.GEMM(m: n, n: actualKeep, k: mUsed,
                     α: 1, a: V, ld: n, op: .N,
                     b: zKeep, ld: mUsed, op: .N,
                     β: 0, c: ritzPhi, ld: n)
        Element.GEMM(m: n, n: actualKeep, k: mUsed,
                     α: 1, a: TV, ld: n, op: .N,
                     b: zKeep, ld: mUsed, op: .N,
                     β: 0, c: ritzTPhi, ld: n)

        let checkCount = min(kTarget, actualKeep)
        if mUsed == n {
            convergedCols = checkCount
            break
        }

        // Measure exact shift-invert residual r_i = (T * Phi_i) - theta_i * Phi_i for each wanted Ritz pair
        var allConverged = (checkCount == kTarget)
        var unconvergedOrder: Array<(Real, Int)> = []
        unconvergedOrder.reserveCapacity(actualKeep)

        for i in 0..<actualKeep {
            let theta = ritzVals[wantedIndices[i]]
            let phiCol = ritzPhi.advanced(by: i * n)
            let tPhiCol = ritzTPhi.advanced(by: i * n)
            Element.Copy(x: tPhiCol, inc: 1, y: wVec, inc: 1, length: n)
            Element.AXPY(n: n, alpha: Element.fromReal(-theta), x: phiCol, y: wVec)
            let resNorm = Element.Norm(n: n, x: wVec, inc: 1)
            let relRes = resNorm / max(abs(theta), Real.leastNormalMagnitude)
            if i < checkCount && relRes > convTol {
                var aboveCutoff = false
                if isPositiveDefinite, let maxEig = maxEigenvalue, i > 0 {
                    let lamEst = sigmaEff + (1 / theta)
                    if lamEst > maxEig {
                        aboveCutoff = true
                    }
                }
                if !aboveCutoff {
                    allConverged = false
                }
            }
            unconvergedOrder.append((relRes, i))
        }

        if allConverged || restart + 1 == maxRestarts {
            convergedCols = checkCount
            break
        }

        // Thick Restart: compress V, TV, MV to the `actualKeep` kept Ritz vectors without any extra SparseSolve!
        if hasMass {
            Element.GEMM(m: n, n: actualKeep, k: mUsed,
                         α: 1, a: MV, ld: n, op: .N,
                         b: zKeep, ld: mUsed, op: .N,
                         β: 0, c: ritzMV, ld: n)
            Element.Copy(x: ritzMV, inc: 1, y: MV, inc: 1, length: n * actualKeep)
        }
        Element.Copy(x: ritzPhi, inc: 1, y: V, inc: 1, length: n * actualKeep)
        Element.Copy(x: ritzTPhi, inc: 1, y: TV, inc: 1, length: n * actualKeep)

        // Seed expansion block from the residuals of the least-converged Ritz vectors
        unconvergedOrder.sort { $0.0 > $1.0 }
        let seedCols = min(blockSize, mMax - actualKeep)
        var newUsed = actualKeep
        for s in 0..<seedCols {
            let uCol = U.advanced(by: s * n)
            if s < unconvergedOrder.count {
                let idx = unconvergedOrder[s].1
                let theta = ritzVals[wantedIndices[idx]]
                Element.Copy(x: ritzTPhi.advanced(by: idx * n), inc: 1, y: uCol, inc: 1, length: n)
                Element.AXPY(n: n, alpha: Element.fromReal(-theta), x: ritzPhi.advanced(by: idx * n), y: uCol)
            } else {
                for r in 0..<n { uCol[r] = Element.randomUnit(state: &rng) }
            }
            let pNorm = mNorm(uCol, wVec)
            let ok = try appendOrthonormalColumn(from: uCol, preNorm: pNorm, at: newUsed)
            if ok { newUsed &+= 1 }
        }
        mUsed = newUsed
        curStart = actualKeep
        tvComputedUpTo = actualKeep
    }

    guard convergedCols > 0 else {
        return SparseEigenResult<Element>(values: [],
                                          vectors: .init(rows: n, cols: 0, ldr: 1, ldc: n, store: []),
                                          iterations: totalMatVecs)
    }

    // 5. Final Direct (K, M) Rayleigh-Ritz Polish on ritzPhi[:, 0..<convergedCols]
    // Re-orthonormalize ritzPhi[:, 0..<convergedCols] in M-inner product to guarantee machine-precision Φ^H M Φ = I,
    // then diagonalize K_sub = Φ^H K Φ directly (eliminating any 1/theta - eps shift-invert roundoff!).
    for c in 0..<convergedCols {
        let colPtr = ritzPhi.advanced(by: c * n)
        let pNorm = mNorm(colPtr, wVec)
        _ = try appendOrthonormalColumn(from: colPtr, preNorm: pNorm, at: c)
    }

    // U[:, 0..<convergedCols] = K * V[:, 0..<convergedCols]
    Element.MultiplySymmetricMatrix(n: n,
                                    nrhs: convergedCols,
                                    colStart: triuK.colStart,
                                    rowIndex: triuK.rowIndex,
                                    valArray: triuK.valArray,
                                    triangle: .upper,
                                    X: V, ldX: n,
                                    Y: U, ldY: n)

    // Hmat[0..<convergedCols, 0..<convergedCols] = V^H * (K * V)
    Element.GEMM(m: convergedCols, n: convergedCols, k: n,
                 α: 1,
                 a: V, ld: n, op: Element.blasConjTransposeOp,
                 b: U, ld: n, op: .N,
                 β: 0,
                 c: Hmat, ld: mMax)
    let half = Element.fromReal(Real(1) / Real(2))
    for c in 0..<convergedCols {
        for r in 0...c {
            let avg = half * (Hmat[c * mMax + r] + Element.conjugate(Hmat[r * mMax + c]))
            Hmat[c * mMax + r] = (r == c) ? Element.fromReal(Element.realPart(avg)) : avg
            Hmat[r * mMax + c] = Element.conjugate(Hmat[c * mMax + r])
        }
    }

    let polishInfo = Element.denseHermitianEigen(m: convergedCols, a: Hmat, ldA: mMax, w: polishedVals)
    guard polishInfo == 0 else {
        throw LinAlgError.convergenceFailed(operation: "eigs(direct Rayleigh-Ritz polish)", iterations: totalMatVecs)
    }

    // Filter by optional maxEigenvalue (polishedVals is already sorted ascending!)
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
) throws -> (SparseSolver<Element>.Factorization, Element.Magnitude, Bool) {
    typealias Real = Element.Magnitude
    let symKind = Element.defaultSymmetricKind
    let scale = characteristicScaleRatio(triuK: triuK, triuM: triuM)
    var kMax: Real = .zero
    for v in triuK.valArray {
        let m = v.magnitude
        if m > kMax { kMax = m }
    }
    if kMax <= .zero { kMax = 1 }

    // Probe vector (1 + random perturbation so every connected component's rigid-body / constant mode is excited)
    var probeRng: UInt64 = 0xD1B54A32D192ED03
    let probeRHS = Array<Element>(unsafeUninitializedCapacity: n) { buf, count in
        for i in 0..<n {
            buf[i] = Element.fromReal(1) + Element.fromReal(Real(0.25)) * Element.randomUnit(state: &probeRng)
        }
        count = n
    }
    let rhsNorm = probeRHS.withUnsafeBufferPointer { Element.Norm(n: n, x: $0.baseAddress.unsafelyUnwrapped, inc: 1) }
    let maxAcceptableAmp = 1 / Real.ulpOfOne.squareRoot() // ~6.7e7 in Float64, ~2.9e3 in Float32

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
        let solNorm = sol.withUnsafeBufferPointer { Element.Norm(n: n, x: $0.baseAddress.unsafelyUnwrapped, inc: 1) }
        if !solNorm.isFinite || solNorm * kMax > maxAcceptableAmp * max(rhsNorm, 1) {
            return false
        }
        for i in 0..<n {
            ax[i] -= probeRHS[i]
        }
        let resNorm = ax.withUnsafeBufferPointer { Element.Norm(n: n, x: $0.baseAddress.unsafelyUnwrapped, inc: 1) }
        return resNorm.isFinite && resNorm <= Real.ulpOfOne.squareRoot() * Real(10) * max(rhsNorm, 1)
    }

    // Pass 1: Exact SPD/HPD Cholesky at user-requested sigma (only accepted if genuinely nonsingular & well-conditioned!)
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
        return (SparseSolver<Element>.Factorization(rawValue: rawChol0, backingCSC: .some(exactShifted)), sigma, true)
    }
    var lastStatus = Element.FactorizationStatus(factorization: rawChol0)
    Element.Cleanup(factorization: rawChol0)

    // Pass 2: Adaptive positive shift (sigmaEff = sigma - eps) for semi-definite K >= 0 (e.g., rigid-body zero modes)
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
            return (SparseSolver<Element>.Factorization(rawValue: rawChol, backingCSC: .some(shifted)), sigmaTry, true)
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
            return (SparseSolver<Element>.Factorization(rawValue: rawLDLT, backingCSC: .some(shifted)), sigmaTry, false)
        }
        Element.Cleanup(factorization: rawLDLT)
    }

    throw LinAlgError.factorizationFailed(operation: "eigs(SparseFactor)", status: Int(lastStatus.rawValue))
}
