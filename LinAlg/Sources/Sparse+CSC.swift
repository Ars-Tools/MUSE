//
//  Sparse+CSC.swift
//  MUSE
//
@preconcurrency import Accelerate
import Dense
import Sparse
import typealias Layout.MemoryStrategy

public struct CSCStorage<Element: SparseSolverCompatibleElement>: Sendable {
    public let rows: Int
    public let cols: Int
    public let colStart: Array<Int>
    public let rowIndex: Array<Int32>
    public let valArray: Array<Element>

    @inlinable
    public init(rows: Int, cols: Int, colStart: Array<Int>, rowIndex: Array<Int32>, valArray: Array<Element>) {
        self.rows = rows
        self.cols = cols
        self.colStart = colStart
        self.rowIndex = rowIndex
        self.valArray = valArray
    }
}

/// Materializes an arbitrary `SparseMatrix<Element>` into sorted, duplicate-free CSC (`CSCStorage<Element>`),
/// using zero-copy fast paths when `source` is already sorted `CCS<Element>` or symmetric `CRS<Element>`.
package func materializeCSC<Element: SparseSolverCompatibleElement>(
    _ source: some SparseMatrix<Element>,
    symmetricOrHermitian: Bool = false
) -> CSCStorage<Element> {
    let m = source.rows
    let n = source.cols
    guard m > 0 && n > 0 else {
        return CSCStorage(rows: max(0, m), cols: max(0, n),
                          colStart: Array(repeating: 0, count: max(0, n) + 1),
                          rowIndex: [], valArray: [])
    }

    if let ccs = source as? CCS<Element> {
        if isStrictlySortedCSC(cols: n, colStart: ccs.colStart, rowIndex: ccs.rowIndex) {
            return CSCStorage(rows: m, cols: n,
                              colStart: ccs.colStart,
                              rowIndex: ccs.rowIndex,
                              valArray: ccs.valArray)
        }
        return sortAndCoalesceCSC(rows: m, cols: n,
                                  colStart: ccs.colStart,
                                  rowIndex: ccs.rowIndex,
                                  valArray: ccs.valArray)
    }

    if symmetricOrHermitian, m == n, let crs = source as? CRS<Element> {
        let vals: Array<Element> = switch Element.isHermitianComplex {
        case false:
            crs.valArray
        case true:
            crs.valArray.map(Element.conjugate)
        }
        if isStrictlySortedCSC(cols: n, colStart: crs.rowStart, rowIndex: crs.colIndex) {
            return CSCStorage(rows: m, cols: n,
                              colStart: crs.rowStart,
                              rowIndex: crs.colIndex,
                              valArray: vals)
        }
        return sortAndCoalesceCSC(rows: m, cols: n,
                                  colStart: crs.rowStart,
                                  rowIndex: crs.colIndex,
                                  valArray: vals)
    }

    switch source.lil(for: .columnMajor) {
    case (.columnMajor, let lil):
        var colStart = Array<Int>()
        colStart.reserveCapacity(n + 1)
        colStart.append(0)
        var rowIndex = Array<Int32>()
        var valArray = Array<Element>()
        var colEntries = Array<(Int32, Element)>()
        for colSeq in lil.prefix(n) {
            colEntries.removeAll(keepingCapacity: true)
            for (r, v) in colSeq where v != .zero && 0 <= r && r < m {
                colEntries.append((Int32(r), v))
            }
            appendSortedCoalescedColumn(&colEntries, toRowIndex: &rowIndex, toValArray: &valArray)
            colStart.append(rowIndex.count)
        }
        while colStart.count < n + 1 {
            colStart.append(rowIndex.count)
        }
        return CSCStorage(rows: m, cols: n, colStart: colStart, rowIndex: rowIndex, valArray: valArray)

    case (.rowMajor, let lil):
        // Two-pass flat transpose without Dictionary allocations; row iteration naturally yields sorted row indices!
        var colCounts = Array<Int>(repeating: 0, count: n)
        var rowLists = Array<Array<(Int, Element)>>()
        rowLists.reserveCapacity(m)
        for rowSeq in lil.prefix(m) {
            var entries = Array<(Int, Element)>()
            for (c, v) in rowSeq where v != .zero && 0 <= c && c < n {
                entries.append((c, v))
                colCounts[c] &+= 1
            }
            rowLists.append(entries)
        }
        var colStart = Array<Int>(repeating: 0, count: n + 1)
        for c in 0..<n {
            colStart[c + 1] = colStart[c] &+ colCounts[c]
        }
        let nnz = colStart[n]
        var cursor = colStart
        var rowIndex = Array<Int32>(repeating: 0, count: nnz)
        var valArray = Array<Element>(repeating: .zero, count: nnz)
        for (r, entries) in rowLists.enumerated() {
            let r32 = Int32(r)
            for (c, v) in entries {
                let dst = cursor[c]
                rowIndex[dst] = r32
                valArray[dst] = v
                cursor[c] = dst &+ 1
            }
        }
        if isStrictlySortedCSC(cols: n, colStart: colStart, rowIndex: rowIndex) {
            return CSCStorage(rows: m, cols: n, colStart: colStart, rowIndex: rowIndex, valArray: valArray)
        }
        return sortAndCoalesceCSC(rows: m, cols: n, colStart: colStart, rowIndex: rowIndex, valArray: valArray)
    }
}

@inlinable
package func isStrictlySortedCSC(cols: Int, colStart: Array<Int>, rowIndex: Array<Int32>) -> Bool {
    guard colStart.count >= cols + 1 else { return false }
    return colStart.withUnsafeBufferPointer { cs in
        rowIndex.withUnsafeBufferPointer { ri in
            for c in 0..<cols {
                let start = cs[c]
                let end = cs[c + 1]
                if start > end || end > ri.count { return false }
                if start + 1 < end {
                    var prev = ri[start]
                    if prev < 0 { return false }
                    for p in (start + 1)..<end {
                        let cur = ri[p]
                        if cur <= prev { return false }
                        prev = cur
                    }
                } else if start < end && ri[start] < 0 {
                    return false
                }
            }
            return true
        }
    }
}

package func sortAndCoalesceCSC<Element: SparseSolverCompatibleElement>(
    rows: Int,
    cols: Int,
    colStart: Array<Int>,
    rowIndex: Array<Int32>,
    valArray: Array<Element>
) -> CSCStorage<Element> {
    var newColStart = Array<Int>()
    newColStart.reserveCapacity(cols + 1)
    newColStart.append(0)
    var newRowIndex = Array<Int32>()
    newRowIndex.reserveCapacity(rowIndex.count)
    var newValArray = Array<Element>()
    newValArray.reserveCapacity(valArray.count)
    var colEntries = Array<(Int32, Element)>()

    for c in 0..<cols {
        colEntries.removeAll(keepingCapacity: true)
        let s = colStart[c]
        let e = colStart[c + 1]
        for p in s..<e {
            let r = rowIndex[p]
            let v = valArray[p]
            if v != .zero && 0 <= r && Int(r) < rows {
                colEntries.append((r, v))
            }
        }
        appendSortedCoalescedColumn(&colEntries, toRowIndex: &newRowIndex, toValArray: &newValArray)
        newColStart.append(newRowIndex.count)
    }
    return CSCStorage(rows: rows, cols: cols, colStart: newColStart, rowIndex: newRowIndex, valArray: newValArray)
}

@inline(__always)
private func appendSortedCoalescedColumn<Element: SparseSolverCompatibleElement>(
    _ colEntries: inout Array<(Int32, Element)>,
    toRowIndex: inout Array<Int32>,
    toValArray: inout Array<Element>
) {
    guard !colEntries.isEmpty else { return }
    colEntries.sort { $0.0 < $1.0 }
    var curRow = colEntries[0].0
    var curVal = colEntries[0].1
    for idx in 1..<colEntries.count {
        let (r, v) = colEntries[idx]
        if r == curRow {
            curVal += v
        } else {
            if curVal != .zero {
                toRowIndex.append(curRow)
                toValArray.append(curVal)
            }
            curRow = r
            curVal = v
        }
    }
    if curVal != .zero {
        toRowIndex.append(curRow)
        toValArray.append(curVal)
    }
}

/// Extracts canonical upper-triangular CSC (`row <= col`) required by Apple Accelerate's
/// `SparseSymmetric` / `SparseHermitian` (`SparseUpperTriangle`) factorizations and `SparseMultiply`.
package func extractUpperTriangle<Element: SparseSolverCompatibleElement>(
    _ csc: CSCStorage<Element>
) -> CSCStorage<Element> {
    let n = csc.cols
    precondition(csc.rows == n, "symmetric/Hermitian CSC requires square matrix")

    var hasUpper = false
    var hasLower = false
    var hasComplexDiag = false

    csc.colStart.withUnsafeBufferPointer { cs in
        csc.rowIndex.withUnsafeBufferPointer { ri in
            csc.valArray.withUnsafeBufferPointer { va in
                for c in 0..<n {
                    let c32 = Int32(c)
                    for p in cs[c]..<cs[c + 1] {
                        let r = ri[p]
                        if r < c32 {
                            hasUpper = true
                        } else if r > c32 {
                            hasLower = true
                        } else if Element.isHermitianComplex {
                            let v = va[p]
                            if v != Element.fromReal(Element.realPart(v)) {
                                hasComplexDiag = true
                            }
                        }
                    }
                }
            }
        }
    }

    // Zero-copy fast path when input already stores only the upper triangle with real diagonal
    if !hasLower && !hasComplexDiag {
        return csc
    }

    // Lower-triangle-only input: transpose (+ conjugate if Hermitian) into upper triangle
    if hasLower && !hasUpper {
        var counts = Array<Int>(repeating: 0, count: n)
        csc.colStart.withUnsafeBufferPointer { cs in
            csc.rowIndex.withUnsafeBufferPointer { ri in
                for c in 0..<n {
                    let c32 = Int32(c)
                    for p in cs[c]..<cs[c + 1] {
                        let r = ri[p]
                        if r >= c32 {
                            counts[Int(r)] &+= 1
                        }
                    }
                }
            }
        }
        var newCS = Array<Int>(repeating: 0, count: n + 1)
        for c in 0..<n {
            newCS[c + 1] = newCS[c] &+ counts[c]
        }
        let nnz = newCS[n]
        var cursor = newCS
        var newRI = Array<Int32>(repeating: 0, count: nnz)
        var newVA = Array<Element>(repeating: .zero, count: nnz)
        for c in 0..<n {
            let c32 = Int32(c)
            for p in csc.colStart[c]..<csc.colStart[c + 1] {
                let r = csc.rowIndex[p]
                if r >= c32 {
                    let dstCol = Int(r)
                    let pos = cursor[dstCol]
                    newRI[pos] = c32
                    let raw = csc.valArray[p]
                    newVA[pos] = (r == c32) ? Element.fromReal(Element.realPart(raw)) : Element.conjugate(raw)
                    cursor[dstCol] = pos &+ 1
                }
            }
        }
        return CSCStorage(rows: n, cols: n, colStart: newCS, rowIndex: newRI, valArray: newVA)
    }

    // General full-storage symmetric/Hermitian input: 2-pass filter of `row <= col`
    var newCS = Array<Int>(repeating: 0, count: n + 1)
    csc.colStart.withUnsafeBufferPointer { cs in
        csc.rowIndex.withUnsafeBufferPointer { ri in
            var total = 0
            for c in 0..<n {
                let c32 = Int32(c)
                for p in cs[c]..<cs[c + 1] where ri[p] <= c32 {
                    total &+= 1
                }
                newCS[c + 1] = total
            }
        }
    }
    let nnz = newCS[n]
    let newRI = Array<Int32>(unsafeUninitializedCapacity: nnz) { buf, count in
        var pos = 0
        csc.colStart.withUnsafeBufferPointer { cs in
            csc.rowIndex.withUnsafeBufferPointer { ri in
                for c in 0..<n {
                    let c32 = Int32(c)
                    for p in cs[c]..<cs[c + 1] {
                        let r = ri[p]
                        if r <= c32 {
                            buf[pos] = r
                            pos &+= 1
                        }
                    }
                }
            }
        }
        count = pos
    }
    let newVA = Array<Element>(unsafeUninitializedCapacity: nnz) { buf, count in
        var pos = 0
        csc.colStart.withUnsafeBufferPointer { cs in
            csc.rowIndex.withUnsafeBufferPointer { ri in
                csc.valArray.withUnsafeBufferPointer { va in
                    for c in 0..<n {
                        let c32 = Int32(c)
                        for p in cs[c]..<cs[c + 1] {
                            let r = ri[p]
                            if r <= c32 {
                                let v = va[p]
                                buf[pos] = (r == c32) ? Element.fromReal(Element.realPart(v)) : v
                                pos &+= 1
                            }
                        }
                    }
                }
            }
        }
        count = pos
    }
    return CSCStorage(rows: n, cols: n, colStart: newCS, rowIndex: newRI, valArray: newVA)
}

/// Forms upper-triangular CSC of `K - sigma * M` (or `K - sigma * I` when `triuM == nil`)
/// via a two-pass sorted column merge with zero Dictionary allocations.
package func shiftedUpperTriangle<Element: SparseSolverCompatibleElement>(
    triuK: CSCStorage<Element>,
    triuM: Optional<CSCStorage<Element>>,
    sigma: Element.Magnitude
) -> CSCStorage<Element> {
    let n = triuK.cols
    if sigma == .zero && triuM != nil {
        return triuK
    }

    switch triuM {
    case .none:
        if sigma == .zero {
            return triuK
        }
        let negSigma = Element.fromReal(-sigma)
        var newCS = Array<Int>(repeating: 0, count: n + 1)
        triuK.colStart.withUnsafeBufferPointer { ks in
            triuK.rowIndex.withUnsafeBufferPointer { kr in
                var total = 0
                for c in 0..<n {
                    let s = ks[c]
                    let e = ks[c + 1]
                    let hasDiag = (e > s) && (kr[e - 1] == Int32(c))
                    total &+= (e - s) &+ (hasDiag ? 0 : 1)
                    newCS[c + 1] = total
                }
            }
        }
        let nnz = newCS[n]
        var newRI = Array<Int32>(repeating: 0, count: nnz)
        var newVA = Array<Element>(repeating: .zero, count: nnz)
        var pos = 0
        for c in 0..<n {
            let c32 = Int32(c)
            let s = triuK.colStart[c]
            let e = triuK.colStart[c + 1]
            var hadDiag = false
            for p in s..<e {
                let r = triuK.rowIndex[p]
                let v = triuK.valArray[p]
                newRI[pos] = r
                if r == c32 {
                    newVA[pos] = Element.fromReal(Element.realPart(v) - sigma)
                    hadDiag = true
                } else {
                    newVA[pos] = v
                }
                pos &+= 1
            }
            if !hadDiag {
                newRI[pos] = c32
                newVA[pos] = negSigma
                pos &+= 1
            }
        }
        return CSCStorage(rows: n, cols: n, colStart: newCS, rowIndex: newRI, valArray: newVA)

    case .some(let mCSC):
        var newCS = Array<Int>(repeating: 0, count: n + 1)
        triuK.colStart.withUnsafeBufferPointer { ks in
            triuK.rowIndex.withUnsafeBufferPointer { kr in
                mCSC.colStart.withUnsafeBufferPointer { ms in
                    mCSC.rowIndex.withUnsafeBufferPointer { mr in
                        var total = 0
                        for c in 0..<n {
                            var pk = ks[c]
                            let ek = ks[c + 1]
                            var pm = ms[c]
                            let em = ms[c + 1]
                            while pk < ek && pm < em {
                                let rk = kr[pk]
                                let rm = mr[pm]
                                if rk < rm {
                                    pk &+= 1
                                } else if rm < rk {
                                    pm &+= 1
                                } else {
                                    pk &+= 1
                                    pm &+= 1
                                }
                                total &+= 1
                            }
                            total &+= (ek - pk) &+ (em - pm)
                            newCS[c + 1] = total
                        }
                    }
                }
            }
        }
        let nnz = newCS[n]
        var newRI = Array<Int32>(repeating: 0, count: nnz)
        var newVA = Array<Element>(repeating: .zero, count: nnz)
        let negSigmaElem = Element.fromReal(-sigma)
        var pos = 0
        for c in 0..<n {
            let c32 = Int32(c)
            var pk = triuK.colStart[c]
            let ek = triuK.colStart[c + 1]
            var pm = mCSC.colStart[c]
            let em = mCSC.colStart[c + 1]
            while pk < ek && pm < em {
                let rk = triuK.rowIndex[pk]
                let rm = mCSC.rowIndex[pm]
                if rk < rm {
                    newRI[pos] = rk
                    newVA[pos] = triuK.valArray[pk]
                    pk &+= 1
                } else if rm < rk {
                    newRI[pos] = rm
                    let mv = mCSC.valArray[pm]
                    let term = negSigmaElem * mv
                    newVA[pos] = (rm == c32) ? Element.fromReal(Element.realPart(term)) : term
                    pm &+= 1
                } else {
                    newRI[pos] = rk
                    let comb = triuK.valArray[pk] + negSigmaElem * mCSC.valArray[pm]
                    newVA[pos] = (rk == c32) ? Element.fromReal(Element.realPart(comb)) : comb
                    pk &+= 1
                    pm &+= 1
                }
                pos &+= 1
            }
            while pk < ek {
                let rk = triuK.rowIndex[pk]
                newRI[pos] = rk
                let kv = triuK.valArray[pk]
                newVA[pos] = (rk == c32) ? Element.fromReal(Element.realPart(kv)) : kv
                pk &+= 1
                pos &+= 1
            }
            while pm < em {
                let rm = mCSC.rowIndex[pm]
                newRI[pos] = rm
                let term = negSigmaElem * mCSC.valArray[pm]
                newVA[pos] = (rm == c32) ? Element.fromReal(Element.realPart(term)) : term
                pm &+= 1
                pos &+= 1
            }
        }
        return CSCStorage(rows: n, cols: n, colStart: newCS, rowIndex: newRI, valArray: newVA)
    }
}

package func characteristicScaleRatio<Element: SparseSolverCompatibleElement>(
    triuK: CSCStorage<Element>,
    triuM: Optional<CSCStorage<Element>>
) -> Element.Magnitude {
    var kMax: Element.Magnitude = .zero
    for v in triuK.valArray {
        let mag = v.magnitude
        if mag > kMax { kMax = mag }
    }
    var mMax: Element.Magnitude = 1
    if let triuM {
        mMax = .zero
        for v in triuM.valArray {
            let mag = v.magnitude
            if mag > mMax { mMax = mag }
        }
        if mMax <= .zero { mMax = 1 }
    }
    return kMax > .zero ? (kMax / mMax) : 1
}

package func factorizeShiftInvertOperator<Element: SparseSolverCompatibleElement>(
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
    let ones = Array<Element>(repeating: Element.fromReal(1), count: n)
    let probeRHS = Array<Element>(unsafeUninitializedCapacity: n) { buf, count in
        if let ptr = buf.baseAddress {
            Element.fillRandomUnit(state: &probeRng, dst: ptr, count: n)
            Element.scaleReal(n: n, alpha: Real(0.25), x: ptr)
            Element.AXPY(n: n, alpha: Element.fromReal(1), x: ones, y: ptr)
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
        Element.AXPY(n: n, alpha: Element.fromReal(-1), x: probeRHS, y: &ax)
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
