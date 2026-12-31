//
//  Sparse+BackendReal.swift
//  MUSE
//
@preconcurrency import Accelerate
import AltVec
import func BLAS.dot
import func BLAS.axpy
import func BLAS.scal
import func BLAS.gemm
import enum BLAS.op_t
import func LAPACK.syev
import func LAPACK.syevd
import func LAPACK.sbevd
import Dense
import Sparse

@inlinable@_transparent
package func makeRealSparseAttributes(symmetry: SparseSymmetry, op: Op) -> SparseAttributes_t {
    var attr = SparseAttributes_t()
    switch symmetry {
    case .ordinary:
        switch op {
        case .T, .C:
            attr.transpose = true
        case .N:
            break
        }
    case .symmetric(let tri), .hermitian(let tri):
        attr.kind = SparseSymmetric
        attr.triangle = tri.rawValue
    }
    return attr
}

// MARK: - Float32 (float32_t)
extension Float32: SparseSolverCompatibleElement {
    public typealias SparseOpaqueFactorization = SparseOpaqueFactorization_Float
    public typealias SparseOpaquePreconditioner = SparseOpaquePreconditioner_Float

    @inlinable@_transparent public static var isHermitianComplex: Bool { false }
    @inlinable@_transparent public static var defaultSymmetricKind: SparseSymmetry { .symmetric(.upper) }
    @inlinable@_transparent public static var blasConjTransposeOp: op_t { .T }
    @inlinable@_transparent public static var defaultEigenTolerance: Float32 { 1e-5 }
    @inlinable@_transparent public static var shiftRegularizationBase: Float32 { 5e-2 }

    @inlinable@_transparent public static func conjugate(_ x: Float32) -> Float32 { x }
    @inlinable@_transparent public static func realPart(_ x: Float32) -> Float32 { x }
    @inlinable@_transparent public static func fromReal(_ r: Float32) -> Float32 { r }
    @inlinable@_transparent public static func randomUnit(state: inout UInt64) -> Float32 {
        Float32(splitMix64Next(&state))
    }
    @inlinable@_transparent public static func fillRandomUnit(state: inout UInt64, dst: UnsafeMutablePointer<Float32>, count: Int) {
        guard count > 0 else { return }
        Float32.FillUniform01(state: &state, result: dst, inc: 1, length: count)
        Float32.FMA(x: dst, inc: 1, scalarY: 2, scalarZ: -1, w: dst, inc: 1, length: count)
    }

    @inlinable@_transparent
    public static func hermitianInner(n: Int, x: UnsafePointer<Float32>, y: UnsafePointer<Float32>) -> Float32 {
        dot(n, x, 1, y, 1)
    }

    @inlinable@_transparent
    public static func AXPY(n: Int, alpha: Float32, x: UnsafePointer<Float32>, y: UnsafeMutablePointer<Float32>) {
        axpy(n, alpha, x, 1, y, 1)
    }

    @inlinable@_transparent
    public static func scaleReal(n: Int, alpha: Float32, x: UnsafeMutablePointer<Float32>) {
        scal(n, alpha, x, 1)
    }

    @inlinable@_transparent
    public static func ritzVectors(n: Int, m: Int, k: Int,
                                   V: UnsafePointer<Float32>,
                                   S: UnsafePointer<Float32>,
                                   out: UnsafeMutablePointer<Float32>) {
        gemm(n, k, m, 1, V, n, .N, S, m, .N, 0, out, n)
    }

    @discardableResult
    @inlinable@_transparent
    public static func denseHermitianEigen(m: Int,
                                           a: UnsafeMutablePointer<Float32>,
                                           ldA: Int,
                                           w: UnsafeMutablePointer<Float32>,
                                           computeVectors: Bool) -> Int {
        switch computeVectors {
        case false:
            let query = syev(m, a, max(1, ldA), .U, false, w, nil, -1)
            if query < 0 { return query }
            let lw = max(1, query)
            let work = UnsafeMutablePointer<Float32>.allocate(capacity: lw)
            defer { work.deallocate() }
            return syev(m, a, max(1, ldA), .U, false, w, work, lw)
        case true:
            var wQuery: Float32 = 0
            var iQuery: Int = 0
            let qInfo = syevd(m, a, max(1, ldA), .U, true, w, &wQuery, -1, &iQuery, -1)
            if qInfo != 0 { return qInfo }
            let lw = max(1, Int(wQuery))
            let liw = max(1, iQuery)
            let work = UnsafeMutablePointer<Float32>.allocate(capacity: lw)
            defer { work.deallocate() }
            let iwork = UnsafeMutablePointer<Int>.allocate(capacity: liw)
            defer { iwork.deallocate() }
            return syevd(m, a, max(1, ldA), .U, true, w, work, lw, iwork, liw)
        }
    }

    @discardableResult
    @inlinable@_transparent
    public static func bandedHermitianEigen(m: Int,
                                            kd: Int,
                                            ab: UnsafeMutablePointer<Float32>,
                                            ldAB: Int,
                                            w: UnsafeMutablePointer<Float32>,
                                            z: UnsafeMutablePointer<Float32>,
                                            ldZ: Int,
                                            computeVectors: Bool) -> Int {
        var wQuery: Float32 = 0
        var iQuery: Int = 0
        let qInfo = sbevd(m, kd, ab, max(1, ldAB), .U, computeVectors, w, z, max(1, ldZ), &wQuery, -1, &iQuery, -1)
        if qInfo != 0 { return qInfo }
        let lw = max(1, Int(wQuery))
        let liw = max(1, iQuery)
        let work = UnsafeMutablePointer<Float32>.allocate(capacity: lw)
        defer { work.deallocate() }
        let iwork = UnsafeMutablePointer<Int>.allocate(capacity: liw)
        defer { iwork.deallocate() }
        return sbevd(m, kd, ab, max(1, ldAB), .U, computeVectors, w, z, max(1, ldZ), work, lw, iwork, liw)
    }

    @inlinable@_transparent
    public static func MultiplySymmetricMatrix(n: Int,
                                               nrhs: Int,
                                               colStart: UnsafePointer<Int>,
                                               rowIndex: UnsafePointer<Int32>,
                                               valArray: UnsafePointer<Float32>,
                                               triangle: SparseTriangle,
                                               X: UnsafePointer<Float32>, ldX: Int,
                                               Y: UnsafeMutablePointer<Float32>, ldY: Int) {
        var attr = SparseAttributes_t()
        attr.kind = SparseSymmetric
        attr.triangle = triangle.rawValue
        let structure = SparseMatrixStructure(rowCount: .init(n), columnCount: .init(n),
                                              columnStarts: .init(mutating: colStart),
                                              rowIndices: .init(mutating: rowIndex),
                                              attributes: attr, blockSize: 1)
        SparseMultiply(SparseMatrix_Float(structure: structure, data: .init(mutating: valArray)),
                       DenseMatrix_Float(rowCount: .init(n), columnCount: .init(nrhs), columnStride: .init(ldX), attributes: .init(), data: .init(mutating: X)),
                       DenseMatrix_Float(rowCount: .init(n), columnCount: .init(nrhs), columnStride: .init(ldY), attributes: .init(), data: Y))
    }

    @inlinable@_transparent
    public static func Factorization(type: SparseFactorization_t,
                                     m: Int, n: Int,
                                     colStart: UnsafePointer<Int>,
                                     rowIndex: UnsafePointer<Int32>,
                                     valArray: UnsafePointer<Float32>,
                                     symmetry: SparseSymmetry,
                                     opA: Op) -> SparseOpaqueFactorization {
        let attr = makeRealSparseAttributes(symmetry: symmetry, op: opA)
        let structure = SparseMatrixStructure(rowCount: .init(m), columnCount: .init(n),
                                              columnStarts: .init(mutating: colStart),
                                              rowIndices: .init(mutating: rowIndex),
                                              attributes: attr, blockSize: 1)
        return SparseFactor(type, SparseMatrix_Float(structure: structure, data: .init(mutating: valArray)))
    }

    @inlinable@_transparent
    public static func FactorizationStatus(factorization: SparseOpaqueFactorization) -> SparseStatus_t {
        factorization.status
    }

    @inlinable@_transparent
    public static func SymbolicFactorization(factorization: SparseOpaqueFactorization) -> SparseOpaqueSymbolicFactorization {
        factorization.symbolicFactorization
    }

    @inlinable@_transparent
    public static func Solve(factorization: SparseOpaqueFactorization,
                             m: Int, n: Int, nrhs: Int,
                             Y: UnsafePointer<Float32>, ldY: Int, opY: Op,
                             X: UnsafeMutablePointer<Float32>, ldX: Int, opX: Op) {
        let y = switch opY {
        case .T, .C:
            DenseMatrix_Float(rowCount: .init(nrhs), columnCount: .init(m), columnStride: .init(ldY),
                              attributes: .init().t, data: .init(mutating: Y))
        case .N:
            DenseMatrix_Float(rowCount: .init(m), columnCount: .init(nrhs), columnStride: .init(ldY),
                              attributes: .init(), data: .init(mutating: Y))
        }
        let x = switch opX {
        case .T, .C:
            DenseMatrix_Float(rowCount: .init(nrhs), columnCount: .init(n), columnStride: .init(ldX),
                              attributes: .init().t, data: X)
        case .N:
            DenseMatrix_Float(rowCount: .init(n), columnCount: .init(nrhs), columnStride: .init(ldX),
                              attributes: .init(), data: X)
        }
        SparseSolve(factorization, y, x)
    }

    @inlinable@_transparent
    public static func SolveVector(factorization: SparseOpaqueFactorization,
                                   n: Int,
                                   b: UnsafePointer<Float32>,
                                   x: UnsafeMutablePointer<Float32>) {
        SparseSolve(factorization,
                    DenseVector_Float(count: .init(n), data: .init(mutating: b)),
                    DenseVector_Float(count: .init(n), data: x))
    }

    @inlinable@_transparent
    public static func MultiplySymmetricVector(n: Int,
                                               colStart: UnsafePointer<Int>,
                                               rowIndex: UnsafePointer<Int32>,
                                               valArray: UnsafePointer<Float32>,
                                               triangle: SparseTriangle,
                                               x: UnsafePointer<Float32>,
                                               y: UnsafeMutablePointer<Float32>) {
        var attr = SparseAttributes_t()
        attr.kind = SparseSymmetric
        attr.triangle = triangle.rawValue
        let structure = SparseMatrixStructure(rowCount: .init(n), columnCount: .init(n),
                                              columnStarts: .init(mutating: colStart),
                                              rowIndices: .init(mutating: rowIndex),
                                              attributes: attr, blockSize: 1)
        SparseMultiply(SparseMatrix_Float(structure: structure, data: .init(mutating: valArray)),
                       DenseVector_Float(count: .init(n), data: .init(mutating: x)),
                       DenseVector_Float(count: .init(n), data: y))
    }

    @inlinable@_transparent
    public static func Cleanup(factorization: SparseOpaqueFactorization) {
        SparseCleanup(factorization)
    }

    @inlinable@_transparent
    public static func Preconditioner(type: SparsePreconditioner_t,
                                      m: Int, n: Int,
                                      colStart: UnsafePointer<Int>,
                                      rowIndex: UnsafePointer<Int32>,
                                      valArray: UnsafePointer<Float32>,
                                      symmetry: SparseSymmetry,
                                      op: Op) -> SparseOpaquePreconditioner {
        let attr = makeRealSparseAttributes(symmetry: symmetry, op: op)
        let structure = SparseMatrixStructure(rowCount: .init(m), columnCount: .init(n),
                                              columnStarts: .init(mutating: colStart),
                                              rowIndices: .init(mutating: rowIndex),
                                              attributes: attr, blockSize: 1)
        return SparseCreatePreconditioner(type, SparseMatrix_Float(structure: structure, data: .init(mutating: valArray)))
    }

    @discardableResult
    @inlinable@_transparent
    public static func Solve(method: SparseIterativeMethod,
                             preconditioner: SparseOpaquePreconditioner,
                             m: Int, n: Int, nrhs k: Int,
                             colStart: UnsafePointer<Int>,
                             rowIndex: UnsafePointer<Int32>,
                             valArray: UnsafePointer<Float32>,
                             symmetry: SparseSymmetry,
                             opA: Op,
                             Y: UnsafePointer<Float32>, ldY: Int, opY: Op,
                             X: UnsafeMutablePointer<Float32>, ldX: Int, opX: Op) -> SparseIterativeStatus_t {
        let attr = makeRealSparseAttributes(symmetry: symmetry, op: opA)
        let structure = SparseMatrixStructure(rowCount: .init(m), columnCount: .init(n),
                                              columnStarts: .init(mutating: colStart),
                                              rowIndices: .init(mutating: rowIndex),
                                              attributes: attr, blockSize: 1)
        let (rhsRows, solRows) = switch (symmetry, opA) {
        case (.ordinary, .T), (.ordinary, .C): (n, m)
        default: (m, n)
        }
        let y = switch opY {
        case .T, .C:
            DenseMatrix_Float(rowCount: .init(k), columnCount: .init(rhsRows), columnStride: .init(ldY),
                              attributes: .init().t, data: .init(mutating: Y))
        case .N:
            DenseMatrix_Float(rowCount: .init(rhsRows), columnCount: .init(k), columnStride: .init(ldY),
                              attributes: .init(), data: .init(mutating: Y))
        }
        let x = switch opX {
        case .T, .C:
            DenseMatrix_Float(rowCount: .init(k), columnCount: .init(solRows), columnStride: .init(ldX),
                              attributes: .init().t, data: X)
        case .N:
            DenseMatrix_Float(rowCount: .init(solRows), columnCount: .init(k), columnStride: .init(ldX),
                              attributes: .init(), data: X)
        }
        return SparseSolve(method, SparseMatrix_Float(structure: structure, data: .init(mutating: valArray)), y, x, preconditioner)
    }

    @inlinable@_transparent
    public static func Cleanup(preconditioner: SparseOpaquePreconditioner) {
        SparseCleanup(preconditioner)
    }

    public static func solveSymmetricEigen(
        n: Int,
        triuK: CSCStorage<Float32>,
        triuM: Optional<CSCStorage<Float32>>,
        count: Int,
        sigma: Float32,
        maxEigenvalue: Optional<Float32>,
        tolerance: Optional<Float32>,
        maxSubspace: Optional<Int>,
        seed: UInt64
    ) throws -> SparseEigenResult<Float32> {
        try shiftInvertLanczosKernel(n: n, triuK: triuK, triuM: triuM,
                                     count: count, sigma: sigma,
                                     maxEigenvalue: maxEigenvalue,
                                     tolerance: tolerance,
                                     maxSubspace: maxSubspace,
                                     seed: seed)
    }
}

// MARK: - Float64 (float64_t)
extension Float64: SparseSolverCompatibleElement {
    public typealias SparseOpaqueFactorization = SparseOpaqueFactorization_Double
    public typealias SparseOpaquePreconditioner = SparseOpaquePreconditioner_Double

    @inlinable@_transparent public static var isHermitianComplex: Bool { false }
    @inlinable@_transparent public static var defaultSymmetricKind: SparseSymmetry { .symmetric(.upper) }
    @inlinable@_transparent public static var blasConjTransposeOp: op_t { .T }
    @inlinable@_transparent public static var defaultEigenTolerance: Float64 { 1e-10 }
    @inlinable@_transparent public static var shiftRegularizationBase: Float64 { 1e-3 }

    @inlinable@_transparent public static func conjugate(_ x: Float64) -> Float64 { x }
    @inlinable@_transparent public static func realPart(_ x: Float64) -> Float64 { x }
    @inlinable@_transparent public static func fromReal(_ r: Float64) -> Float64 { r }
    @inlinable@_transparent public static func randomUnit(state: inout UInt64) -> Float64 {
        splitMix64Next(&state)
    }
    @inlinable@_transparent public static func fillRandomUnit(state: inout UInt64, dst: UnsafeMutablePointer<Float64>, count: Int) {
        guard count > 0 else { return }
        Float64.FillUniform01(state: &state, result: dst, inc: 1, length: count)
        Float64.FMA(x: dst, inc: 1, scalarY: 2, scalarZ: -1, w: dst, inc: 1, length: count)
    }

    @inlinable@_transparent
    public static func hermitianInner(n: Int, x: UnsafePointer<Float64>, y: UnsafePointer<Float64>) -> Float64 {
        dot(n, x, 1, y, 1)
    }

    @inlinable@_transparent
    public static func AXPY(n: Int, alpha: Float64, x: UnsafePointer<Float64>, y: UnsafeMutablePointer<Float64>) {
        axpy(n, alpha, x, 1, y, 1)
    }

    @inlinable@_transparent
    public static func scaleReal(n: Int, alpha: Float64, x: UnsafeMutablePointer<Float64>) {
        scal(n, alpha, x, 1)
    }

    @inlinable@_transparent
    public static func ritzVectors(n: Int, m: Int, k: Int,
                                   V: UnsafePointer<Float64>,
                                   S: UnsafePointer<Float64>,
                                   out: UnsafeMutablePointer<Float64>) {
        gemm(n, k, m, 1, V, n, .N, S, m, .N, 0, out, n)
    }

    @discardableResult
    @inlinable@_transparent
    public static func denseHermitianEigen(m: Int,
                                           a: UnsafeMutablePointer<Float64>,
                                           ldA: Int,
                                           w: UnsafeMutablePointer<Float64>,
                                           computeVectors: Bool) -> Int {
        switch computeVectors {
        case false:
            let query = syev(m, a, max(1, ldA), .U, false, w, nil, -1)
            if query < 0 { return query }
            let lw = max(1, query)
            let work = UnsafeMutablePointer<Float64>.allocate(capacity: lw)
            defer { work.deallocate() }
            return syev(m, a, max(1, ldA), .U, false, w, work, lw)
        case true:
            var wQuery: Float64 = 0
            var iQuery: Int = 0
            let qInfo = syevd(m, a, max(1, ldA), .U, true, w, &wQuery, -1, &iQuery, -1)
            if qInfo != 0 { return qInfo }
            let lw = max(1, Int(wQuery))
            let liw = max(1, iQuery)
            let work = UnsafeMutablePointer<Float64>.allocate(capacity: lw)
            defer { work.deallocate() }
            let iwork = UnsafeMutablePointer<Int>.allocate(capacity: liw)
            defer { iwork.deallocate() }
            return syevd(m, a, max(1, ldA), .U, true, w, work, lw, iwork, liw)
        }
    }

    @discardableResult
    @inlinable@_transparent
    public static func bandedHermitianEigen(m: Int,
                                            kd: Int,
                                            ab: UnsafeMutablePointer<Float64>,
                                            ldAB: Int,
                                            w: UnsafeMutablePointer<Float64>,
                                            z: UnsafeMutablePointer<Float64>,
                                            ldZ: Int,
                                            computeVectors: Bool) -> Int {
        var wQuery: Float64 = 0
        var iQuery: Int = 0
        let qInfo = sbevd(m, kd, ab, max(1, ldAB), .U, computeVectors, w, z, max(1, ldZ), &wQuery, -1, &iQuery, -1)
        if qInfo != 0 { return qInfo }
        let lw = max(1, Int(wQuery))
        let liw = max(1, iQuery)
        let work = UnsafeMutablePointer<Float64>.allocate(capacity: lw)
        defer { work.deallocate() }
        let iwork = UnsafeMutablePointer<Int>.allocate(capacity: liw)
        defer { iwork.deallocate() }
        return sbevd(m, kd, ab, max(1, ldAB), .U, computeVectors, w, z, max(1, ldZ), work, lw, iwork, liw)
    }

    @inlinable@_transparent
    public static func MultiplySymmetricMatrix(n: Int,
                                               nrhs: Int,
                                               colStart: UnsafePointer<Int>,
                                               rowIndex: UnsafePointer<Int32>,
                                               valArray: UnsafePointer<Float64>,
                                               triangle: SparseTriangle,
                                               X: UnsafePointer<Float64>, ldX: Int,
                                               Y: UnsafeMutablePointer<Float64>, ldY: Int) {
        var attr = SparseAttributes_t()
        attr.kind = SparseSymmetric
        attr.triangle = triangle.rawValue
        let structure = SparseMatrixStructure(rowCount: .init(n), columnCount: .init(n),
                                              columnStarts: .init(mutating: colStart),
                                              rowIndices: .init(mutating: rowIndex),
                                              attributes: attr, blockSize: 1)
        SparseMultiply(SparseMatrix_Double(structure: structure, data: .init(mutating: valArray)),
                       DenseMatrix_Double(rowCount: .init(n), columnCount: .init(nrhs), columnStride: .init(ldX), attributes: .init(), data: .init(mutating: X)),
                       DenseMatrix_Double(rowCount: .init(n), columnCount: .init(nrhs), columnStride: .init(ldY), attributes: .init(), data: Y))
    }

    @inlinable@_transparent
    public static func Factorization(type: SparseFactorization_t,
                                     m: Int, n: Int,
                                     colStart: UnsafePointer<Int>,
                                     rowIndex: UnsafePointer<Int32>,
                                     valArray: UnsafePointer<Float64>,
                                     symmetry: SparseSymmetry,
                                     opA: Op) -> SparseOpaqueFactorization {
        let attr = makeRealSparseAttributes(symmetry: symmetry, op: opA)
        let structure = SparseMatrixStructure(rowCount: .init(m), columnCount: .init(n),
                                              columnStarts: .init(mutating: colStart),
                                              rowIndices: .init(mutating: rowIndex),
                                              attributes: attr, blockSize: 1)
        return SparseFactor(type, SparseMatrix_Double(structure: structure, data: .init(mutating: valArray)))
    }

    @inlinable@_transparent
    public static func FactorizationStatus(factorization: SparseOpaqueFactorization) -> SparseStatus_t {
        factorization.status
    }

    @inlinable@_transparent
    public static func SymbolicFactorization(factorization: SparseOpaqueFactorization) -> SparseOpaqueSymbolicFactorization {
        factorization.symbolicFactorization
    }

    @inlinable@_transparent
    public static func Solve(factorization: SparseOpaqueFactorization,
                             m: Int, n: Int, nrhs: Int,
                             Y: UnsafePointer<Float64>, ldY: Int, opY: Op,
                             X: UnsafeMutablePointer<Float64>, ldX: Int, opX: Op) {
        let y = switch opY {
        case .T, .C:
            DenseMatrix_Double(rowCount: .init(nrhs), columnCount: .init(m), columnStride: .init(ldY),
                               attributes: .init().t, data: .init(mutating: Y))
        case .N:
            DenseMatrix_Double(rowCount: .init(m), columnCount: .init(nrhs), columnStride: .init(ldY),
                               attributes: .init(), data: .init(mutating: Y))
        }
        let x = switch opX {
        case .T, .C:
            DenseMatrix_Double(rowCount: .init(nrhs), columnCount: .init(n), columnStride: .init(ldX),
                               attributes: .init().t, data: X)
        case .N:
            DenseMatrix_Double(rowCount: .init(n), columnCount: .init(nrhs), columnStride: .init(ldX),
                               attributes: .init(), data: X)
        }
        SparseSolve(factorization, y, x)
    }

    @inlinable@_transparent
    public static func SolveVector(factorization: SparseOpaqueFactorization,
                                   n: Int,
                                   b: UnsafePointer<Float64>,
                                   x: UnsafeMutablePointer<Float64>) {
        SparseSolve(factorization,
                    DenseVector_Double(count: .init(n), data: .init(mutating: b)),
                    DenseVector_Double(count: .init(n), data: x))
    }

    @inlinable@_transparent
    public static func MultiplySymmetricVector(n: Int,
                                               colStart: UnsafePointer<Int>,
                                               rowIndex: UnsafePointer<Int32>,
                                               valArray: UnsafePointer<Float64>,
                                               triangle: SparseTriangle,
                                               x: UnsafePointer<Float64>,
                                               y: UnsafeMutablePointer<Float64>) {
        var attr = SparseAttributes_t()
        attr.kind = SparseSymmetric
        attr.triangle = triangle.rawValue
        let structure = SparseMatrixStructure(rowCount: .init(n), columnCount: .init(n),
                                              columnStarts: .init(mutating: colStart),
                                              rowIndices: .init(mutating: rowIndex),
                                              attributes: attr, blockSize: 1)
        SparseMultiply(SparseMatrix_Double(structure: structure, data: .init(mutating: valArray)),
                       DenseVector_Double(count: .init(n), data: .init(mutating: x)),
                       DenseVector_Double(count: .init(n), data: y))
    }

    @inlinable@_transparent
    public static func Cleanup(factorization: SparseOpaqueFactorization) {
        SparseCleanup(factorization)
    }

    @inlinable@_transparent
    public static func Preconditioner(type: SparsePreconditioner_t,
                                      m: Int, n: Int,
                                      colStart: UnsafePointer<Int>,
                                      rowIndex: UnsafePointer<Int32>,
                                      valArray: UnsafePointer<Float64>,
                                      symmetry: SparseSymmetry,
                                      op: Op) -> SparseOpaquePreconditioner {
        let attr = makeRealSparseAttributes(symmetry: symmetry, op: op)
        let structure = SparseMatrixStructure(rowCount: .init(m), columnCount: .init(n),
                                              columnStarts: .init(mutating: colStart),
                                              rowIndices: .init(mutating: rowIndex),
                                              attributes: attr, blockSize: 1)
        return SparseCreatePreconditioner(type, SparseMatrix_Double(structure: structure, data: .init(mutating: valArray)))
    }

    @discardableResult
    @inlinable@_transparent
    public static func Solve(method: SparseIterativeMethod,
                             preconditioner: SparseOpaquePreconditioner,
                             m: Int, n: Int, nrhs k: Int,
                             colStart: UnsafePointer<Int>,
                             rowIndex: UnsafePointer<Int32>,
                             valArray: UnsafePointer<Float64>,
                             symmetry: SparseSymmetry,
                             opA: Op,
                             Y: UnsafePointer<Float64>, ldY: Int, opY: Op,
                             X: UnsafeMutablePointer<Float64>, ldX: Int, opX: Op) -> SparseIterativeStatus_t {
        let attr = makeRealSparseAttributes(symmetry: symmetry, op: opA)
        let structure = SparseMatrixStructure(rowCount: .init(m), columnCount: .init(n),
                                              columnStarts: .init(mutating: colStart),
                                              rowIndices: .init(mutating: rowIndex),
                                              attributes: attr, blockSize: 1)
        let (rhsRows, solRows) = switch (symmetry, opA) {
        case (.ordinary, .T), (.ordinary, .C): (n, m)
        default: (m, n)
        }
        let y = switch opY {
        case .T, .C:
            DenseMatrix_Double(rowCount: .init(k), columnCount: .init(rhsRows), columnStride: .init(ldY),
                               attributes: .init().t, data: .init(mutating: Y))
        case .N:
            DenseMatrix_Double(rowCount: .init(rhsRows), columnCount: .init(k), columnStride: .init(ldY),
                               attributes: .init(), data: .init(mutating: Y))
        }
        let x = switch opX {
        case .T, .C:
            DenseMatrix_Double(rowCount: .init(k), columnCount: .init(solRows), columnStride: .init(ldX),
                               attributes: .init().t, data: X)
        case .N:
            DenseMatrix_Double(rowCount: .init(solRows), columnCount: .init(k), columnStride: .init(ldX),
                               attributes: .init(), data: X)
        }
        return SparseSolve(method, SparseMatrix_Double(structure: structure, data: .init(mutating: valArray)), y, x, preconditioner)
    }

    @inlinable@_transparent
    public static func Cleanup(preconditioner: SparseOpaquePreconditioner) {
        SparseCleanup(preconditioner)
    }

    public static func solveSymmetricEigen(
        n: Int,
        triuK: CSCStorage<Float64>,
        triuM: Optional<CSCStorage<Float64>>,
        count: Int,
        sigma: Float64,
        maxEigenvalue: Optional<Float64>,
        tolerance: Optional<Float64>,
        maxSubspace: Optional<Int>,
        seed: UInt64
    ) throws -> SparseEigenResult<Float64> {
        try shiftInvertLanczosKernel(n: n, triuK: triuK, triuM: triuM,
                                     count: count, sigma: sigma,
                                     maxEigenvalue: maxEigenvalue,
                                     tolerance: tolerance,
                                     maxSubspace: maxSubspace,
                                     seed: seed)
    }
}
