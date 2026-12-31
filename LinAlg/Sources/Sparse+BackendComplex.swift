//
//  Sparse+BackendComplex.swift
//  MUSE
//
@preconcurrency import Accelerate
import AltVec
import func BLAS.axpy
import func BLAS.scal
import func BLAS.gemm
import enum BLAS.op_t
import func LAPACK.heev
import func LAPACK.heevd
import func LAPACK.hbevd
import Dense
import Sparse
import typealias Numerics.Complex64
import typealias Numerics.Complex128

@inlinable@_transparent
package func makeComplexSparseAttributes(symmetry: SparseSymmetry, op: Op) -> SparseAttributesComplex_t {
    var attr = SparseAttributesComplex_t()
    switch symmetry {
    case .ordinary:
        switch op {
        case .T:
            attr.transpose = true
        case .C:
            attr.transpose = true
            attr.conjugate_transpose = true
        case .N:
            break
        }
    case .symmetric(let tri):
        attr.kind = SparseSymmetric
        attr.triangle = tri.rawValue
    case .hermitian(let tri):
        attr.kind = SparseHermitian
        attr.triangle = tri.rawValue
    }
    return attr
}

// MARK: - Complex64 (complex64_t)
extension Complex64: SparseSolverCompatibleElement {
    public typealias SparseOpaqueFactorization = SparseOpaqueFactorization_Complex_Float
    public typealias SparseOpaquePreconditioner = SparseOpaquePreconditioner_Complex_Float

    @inlinable@_transparent public static var isHermitianComplex: Bool { true }
    @inlinable@_transparent public static var defaultSymmetricKind: SparseSymmetry { .hermitian(.upper) }
    @inlinable@_transparent public static var blasConjTransposeOp: op_t { .C }
    @inlinable@_transparent public static var defaultEigenTolerance: Float32 { 1e-5 }
    @inlinable@_transparent public static var shiftRegularizationBase: Float32 { 5e-2 }

    @inlinable@_transparent public static func conjugate(_ x: Complex64) -> Complex64 { x.conj }
    @inlinable@_transparent public static func realPart(_ x: Complex64) -> Float32 { x.real }
    @inlinable@_transparent public static func fromReal(_ r: Float32) -> Complex64 { .init(real: r, imag: 0) }
    @inlinable@_transparent public static func randomUnit(state: inout UInt64) -> Complex64 {
        .init(real: Float32(splitMix64Next(&state)), imag: Float32(splitMix64Next(&state)))
    }
    @inlinable@_transparent public static func fillRandomUnit(state: inout UInt64, dst: UnsafeMutablePointer<Complex64>, count: Int) {
        guard count > 0 else { return }
        let fp = UnsafeMutableRawPointer(dst).assumingMemoryBound(to: Float32.self)
        Float32.FillUniform01(state: &state, result: fp, inc: 1, length: 2 * count)
        Float32.FMA(x: fp, inc: 1, scalarY: 2, scalarZ: -1, w: fp, inc: 1, length: 2 * count)
    }

    @inlinable@_transparent
    public static func hermitianInner(n: Int, x: UnsafePointer<Complex64>, y: UnsafePointer<Complex64>) -> Complex64 {
        Inner(n: n, conjx: x, inc: 1, y: y, inc: 1)
    }

    @inlinable@_transparent
    public static func AXPY(n: Int, alpha: Complex64, x: UnsafePointer<Complex64>, y: UnsafeMutablePointer<Complex64>) {
        axpy(n, alpha.rawValue, x.rawPointer, 1, y.mutableRawPointer, 1)
    }

    @inlinable@_transparent
    public static func scaleReal(n: Int, alpha: Float32, x: UnsafeMutablePointer<Complex64>) {
        let fp = UnsafeMutableRawPointer(x).assumingMemoryBound(to: Float32.self)
        scal(2 * n, alpha, fp, 1)
    }

    @inlinable@_transparent
    public static func ritzVectors(n: Int, m: Int, k: Int,
                                   V: UnsafePointer<Complex64>,
                                   S: UnsafePointer<Float32>,
                                   out: UnsafeMutablePointer<Complex64>) {
        let vReal = UnsafeRawPointer(V).assumingMemoryBound(to: Float32.self)
        let outReal = UnsafeMutableRawPointer(out).assumingMemoryBound(to: Float32.self)
        gemm(2 * n, k, m, 1, vReal, 2 * n, .N, S, m, .N, 0, outReal, 2 * n)
    }

    @discardableResult
    @inlinable@_transparent
    public static func denseHermitianEigen(m: Int,
                                           a: UnsafeMutablePointer<Complex64>,
                                           ldA: Int,
                                           w: UnsafeMutablePointer<Float32>,
                                           computeVectors: Bool) -> Int {
        switch computeVectors {
        case false:
            let rw = UnsafeMutablePointer<Float32>.allocate(capacity: max(1, 3 * m - 2))
            defer { rw.deallocate() }
            let query = heev(m, a.mutableRawPointer, max(1, ldA), .U, false, w, nil, -1, rw)
            if query < 0 { return query }
            let lw = max(1, query)
            let work = UnsafeMutablePointer<Complex64>.allocate(capacity: lw)
            defer { work.deallocate() }
            return heev(m, a.mutableRawPointer, max(1, ldA), .U, false, w, work.mutableRawPointer, lw, rw)
        case true:
            var wQuery = Complex64.zero
            var rwQuery: Float32 = 0
            var iQuery: Int = 0
            let qInfo = withUnsafeMutablePointer(to: &wQuery) { wp in
                heevd(m, a.mutableRawPointer, max(1, ldA), .U, true, w,
                      wp.mutableRawPointer, -1, &rwQuery, -1, &iQuery, -1)
            }
            if qInfo != 0 { return qInfo }
            let lw = max(1, Int(wQuery.real))
            let lrw = max(1, Int(rwQuery))
            let liw = max(1, iQuery)
            let work = UnsafeMutablePointer<Complex64>.allocate(capacity: lw)
            defer { work.deallocate() }
            let rwork = UnsafeMutablePointer<Float32>.allocate(capacity: lrw)
            defer { rwork.deallocate() }
            let iwork = UnsafeMutablePointer<Int>.allocate(capacity: liw)
            defer { iwork.deallocate() }
            return heevd(m, a.mutableRawPointer, max(1, ldA), .U, true, w,
                         work.mutableRawPointer, lw, rwork, lrw, iwork, liw)
        }
    }

    @discardableResult
    @inlinable@_transparent
    public static func bandedHermitianEigen(m: Int,
                                            kd: Int,
                                            ab: UnsafeMutablePointer<Complex64>,
                                            ldAB: Int,
                                            w: UnsafeMutablePointer<Float32>,
                                            z: UnsafeMutablePointer<Complex64>,
                                            ldZ: Int,
                                            computeVectors: Bool) -> Int {
        var wQuery = Complex64.zero
        var rwQuery: Float32 = 0
        var iQuery: Int = 0
        let qInfo = withUnsafeMutablePointer(to: &wQuery) { wp in
            hbevd(m, kd, ab.mutableRawPointer, max(1, ldAB), .U, computeVectors, w,
                  z.mutableRawPointer, max(1, ldZ),
                  wp.mutableRawPointer, -1, &rwQuery, -1, &iQuery, -1)
        }
        if qInfo != 0 { return qInfo }
        let lw = max(1, Int(wQuery.real))
        let lrw = max(1, Int(rwQuery))
        let liw = max(1, iQuery)
        let work = UnsafeMutablePointer<Complex64>.allocate(capacity: lw)
        defer { work.deallocate() }
        let rwork = UnsafeMutablePointer<Float32>.allocate(capacity: lrw)
        defer { rwork.deallocate() }
        let iwork = UnsafeMutablePointer<Int>.allocate(capacity: liw)
        defer { iwork.deallocate() }
        return hbevd(m, kd, ab.mutableRawPointer, max(1, ldAB), .U, computeVectors, w,
                     z.mutableRawPointer, max(1, ldZ),
                     work.mutableRawPointer, lw, rwork, lrw, iwork, liw)
    }

    @inlinable@_transparent
    public static func MultiplySymmetricMatrix(n: Int,
                                               nrhs: Int,
                                               colStart: UnsafePointer<Int>,
                                               rowIndex: UnsafePointer<Int32>,
                                               valArray: UnsafePointer<Complex64>,
                                               triangle: SparseTriangle,
                                               X: UnsafePointer<Complex64>, ldX: Int,
                                               Y: UnsafeMutablePointer<Complex64>, ldY: Int) {
        var attr = SparseAttributesComplex_t()
        attr.kind = SparseHermitian
        attr.triangle = triangle.rawValue
        let structure = SparseMatrixStructureComplex(rowCount: .init(n), columnCount: .init(n),
                                                     columnStarts: .init(mutating: colStart),
                                                     rowIndices: .init(mutating: rowIndex),
                                                     attributes: attr, blockSize: 1)
        SparseMultiply(SparseMatrix_Complex_Float(structure: structure, data: .init(valArray)),
                       DenseMatrix_Complex_Float(rowCount: .init(n), columnCount: .init(nrhs), columnStride: .init(ldX), attributes: .init(), data: .init(X)),
                       DenseMatrix_Complex_Float(rowCount: .init(n), columnCount: .init(nrhs), columnStride: .init(ldY), attributes: .init(), data: .init(Y)))
    }

    @inlinable@_transparent
    public static func Factorization(type: SparseFactorization_t,
                                     m: Int, n: Int,
                                     colStart: UnsafePointer<Int>,
                                     rowIndex: UnsafePointer<Int32>,
                                     valArray: UnsafePointer<Complex64>,
                                     symmetry: SparseSymmetry,
                                     opA: Op) -> SparseOpaqueFactorization {
        let attr = makeComplexSparseAttributes(symmetry: symmetry, op: opA)
        let structure = SparseMatrixStructureComplex(rowCount: .init(m), columnCount: .init(n),
                                                     columnStarts: .init(mutating: colStart),
                                                     rowIndices: .init(mutating: rowIndex),
                                                     attributes: attr, blockSize: 1)
        return SparseFactor(type, SparseMatrix_Complex_Float(structure: structure, data: .init(valArray)))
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
                             Y: UnsafePointer<Complex64>, ldY: Int, opY: Op,
                             X: UnsafeMutablePointer<Complex64>, ldX: Int, opX: Op) {
        let y = switch opY {
        case .T:
            DenseMatrix_Complex_Float(rowCount: .init(nrhs), columnCount: .init(m), columnStride: .init(ldY),
                                      attributes: .init().t, data: .init(Y))
        case .C:
            DenseMatrix_Complex_Float(rowCount: .init(nrhs), columnCount: .init(m), columnStride: .init(ldY),
                                      attributes: .init().c, data: .init(Y))
        case .N:
            DenseMatrix_Complex_Float(rowCount: .init(m), columnCount: .init(nrhs), columnStride: .init(ldY),
                                      attributes: .init(), data: .init(Y))
        }
        let x = switch opX {
        case .T:
            DenseMatrix_Complex_Float(rowCount: .init(nrhs), columnCount: .init(n), columnStride: .init(ldX),
                                      attributes: .init().t, data: .init(X))
        case .C:
            DenseMatrix_Complex_Float(rowCount: .init(nrhs), columnCount: .init(n), columnStride: .init(ldX),
                                      attributes: .init().c, data: .init(X))
        case .N:
            DenseMatrix_Complex_Float(rowCount: .init(n), columnCount: .init(nrhs), columnStride: .init(ldX),
                                      attributes: .init(), data: .init(X))
        }
        SparseSolve(factorization, y, x)
    }

    @inlinable@_transparent
    public static func SolveVector(factorization: SparseOpaqueFactorization,
                                   n: Int,
                                   b: UnsafePointer<Complex64>,
                                   x: UnsafeMutablePointer<Complex64>) {
        SparseSolve(factorization,
                    DenseVector_Complex_Float(count: .init(n), data: .init(b)),
                    DenseVector_Complex_Float(count: .init(n), data: .init(x)))
    }

    @inlinable@_transparent
    public static func MultiplySymmetricVector(n: Int,
                                               colStart: UnsafePointer<Int>,
                                               rowIndex: UnsafePointer<Int32>,
                                               valArray: UnsafePointer<Complex64>,
                                               triangle: SparseTriangle,
                                               x: UnsafePointer<Complex64>,
                                               y: UnsafeMutablePointer<Complex64>) {
        var attr = SparseAttributesComplex_t()
        attr.kind = SparseHermitian
        attr.triangle = triangle.rawValue
        let structure = SparseMatrixStructureComplex(rowCount: .init(n), columnCount: .init(n),
                                                     columnStarts: .init(mutating: colStart),
                                                     rowIndices: .init(mutating: rowIndex),
                                                     attributes: attr, blockSize: 1)
        SparseMultiply(SparseMatrix_Complex_Float(structure: structure, data: .init(valArray)),
                       DenseVector_Complex_Float(count: .init(n), data: .init(x)),
                       DenseVector_Complex_Float(count: .init(n), data: .init(y)))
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
                                      valArray: UnsafePointer<Complex64>,
                                      symmetry: SparseSymmetry,
                                      op: Op) -> SparseOpaquePreconditioner {
        let attr = makeComplexSparseAttributes(symmetry: symmetry, op: op)
        let structure = SparseMatrixStructureComplex(rowCount: .init(m), columnCount: .init(n),
                                                     columnStarts: .init(mutating: colStart),
                                                     rowIndices: .init(mutating: rowIndex),
                                                     attributes: attr, blockSize: 1)
        return SparseCreatePreconditioner(type, SparseMatrix_Complex_Float(structure: structure, data: .init(valArray)))
    }

    @discardableResult
    @inlinable@_transparent
    public static func Solve(method: SparseIterativeMethod,
                             preconditioner: SparseOpaquePreconditioner,
                             m: Int, n: Int, nrhs k: Int,
                             colStart: UnsafePointer<Int>,
                             rowIndex: UnsafePointer<Int32>,
                             valArray: UnsafePointer<Complex64>,
                             symmetry: SparseSymmetry,
                             opA: Op,
                             Y: UnsafePointer<Complex64>, ldY: Int, opY: Op,
                             X: UnsafeMutablePointer<Complex64>, ldX: Int, opX: Op) -> SparseIterativeStatus_t {
        let attr = makeComplexSparseAttributes(symmetry: symmetry, op: opA)
        let structure = SparseMatrixStructureComplex(rowCount: .init(m), columnCount: .init(n),
                                                     columnStarts: .init(mutating: colStart),
                                                     rowIndices: .init(mutating: rowIndex),
                                                     attributes: attr, blockSize: 1)
        let (rhsRows, solRows) = switch (symmetry, opA) {
        case (.ordinary, .T), (.ordinary, .C): (n, m)
        default: (m, n)
        }
        let y = switch opY {
        case .T:
            DenseMatrix_Complex_Float(rowCount: .init(k), columnCount: .init(rhsRows), columnStride: .init(ldY),
                                      attributes: .init().t, data: .init(Y))
        case .C:
            DenseMatrix_Complex_Float(rowCount: .init(k), columnCount: .init(rhsRows), columnStride: .init(ldY),
                                      attributes: .init().c, data: .init(Y))
        case .N:
            DenseMatrix_Complex_Float(rowCount: .init(rhsRows), columnCount: .init(k), columnStride: .init(ldY),
                                      attributes: .init(), data: .init(Y))
        }
        let x = switch opX {
        case .T:
            DenseMatrix_Complex_Float(rowCount: .init(k), columnCount: .init(solRows), columnStride: .init(ldX),
                                      attributes: .init().t, data: .init(X))
        case .C:
            DenseMatrix_Complex_Float(rowCount: .init(k), columnCount: .init(solRows), columnStride: .init(ldX),
                                      attributes: .init().c, data: .init(X))
        case .N:
            DenseMatrix_Complex_Float(rowCount: .init(solRows), columnCount: .init(k), columnStride: .init(ldX),
                                      attributes: .init(), data: .init(X))
        }
        return SparseSolve(method, SparseMatrix_Complex_Float(structure: structure, data: .init(valArray)), y, x, preconditioner)
    }

    @inlinable@_transparent
    public static func Cleanup(preconditioner: SparseOpaquePreconditioner) {
        SparseCleanup(preconditioner)
    }

    public static func solveSymmetricEigen(
        n: Int,
        triuK: CSCStorage<Complex64>,
        triuM: Optional<CSCStorage<Complex64>>,
        count: Int,
        sigma: Float32,
        maxEigenvalue: Optional<Float32>,
        tolerance: Optional<Float32>,
        maxSubspace: Optional<Int>,
        seed: UInt64
    ) throws -> SparseEigenResult<Complex64> {
        try shiftInvertLanczosKernel(n: n, triuK: triuK, triuM: triuM,
                                     count: count, sigma: sigma,
                                     maxEigenvalue: maxEigenvalue,
                                     tolerance: tolerance,
                                     maxSubspace: maxSubspace,
                                     seed: seed)
    }
}

// MARK: - Complex128 (complex128_t)
extension Complex128: SparseSolverCompatibleElement {
    public typealias SparseOpaqueFactorization = SparseOpaqueFactorization_Complex_Double
    public typealias SparseOpaquePreconditioner = SparseOpaquePreconditioner_Complex_Double

    @inlinable@_transparent public static var isHermitianComplex: Bool { true }
    @inlinable@_transparent public static var defaultSymmetricKind: SparseSymmetry { .hermitian(.upper) }
    @inlinable@_transparent public static var blasConjTransposeOp: op_t { .C }
    @inlinable@_transparent public static var defaultEigenTolerance: Float64 { 1e-10 }
    @inlinable@_transparent public static var shiftRegularizationBase: Float64 { 1e-3 }

    @inlinable@_transparent public static func conjugate(_ x: Complex128) -> Complex128 { x.conj }
    @inlinable@_transparent public static func realPart(_ x: Complex128) -> Float64 { x.real }
    @inlinable@_transparent public static func fromReal(_ r: Float64) -> Complex128 { .init(real: r, imag: 0) }
    @inlinable@_transparent public static func randomUnit(state: inout UInt64) -> Complex128 {
        .init(real: splitMix64Next(&state), imag: splitMix64Next(&state))
    }
    @inlinable@_transparent public static func fillRandomUnit(state: inout UInt64, dst: UnsafeMutablePointer<Complex128>, count: Int) {
        guard count > 0 else { return }
        let dp = UnsafeMutableRawPointer(dst).assumingMemoryBound(to: Float64.self)
        Float64.FillUniform01(state: &state, result: dp, inc: 1, length: 2 * count)
        Float64.FMA(x: dp, inc: 1, scalarY: 2, scalarZ: -1, w: dp, inc: 1, length: 2 * count)
    }

    @inlinable@_transparent
    public static func hermitianInner(n: Int, x: UnsafePointer<Complex128>, y: UnsafePointer<Complex128>) -> Complex128 {
        Inner(n: n, conjx: x, inc: 1, y: y, inc: 1)
    }

    @inlinable@_transparent
    public static func AXPY(n: Int, alpha: Complex128, x: UnsafePointer<Complex128>, y: UnsafeMutablePointer<Complex128>) {
        axpy(n, alpha.rawValue, x.rawPointer, 1, y.mutableRawPointer, 1)
    }

    @inlinable@_transparent
    public static func scaleReal(n: Int, alpha: Float64, x: UnsafeMutablePointer<Complex128>) {
        let dp = UnsafeMutableRawPointer(x).assumingMemoryBound(to: Float64.self)
        scal(2 * n, alpha, dp, 1)
    }

    @inlinable@_transparent
    public static func ritzVectors(n: Int, m: Int, k: Int,
                                   V: UnsafePointer<Complex128>,
                                   S: UnsafePointer<Float64>,
                                   out: UnsafeMutablePointer<Complex128>) {
        let vReal = UnsafeRawPointer(V).assumingMemoryBound(to: Float64.self)
        let outReal = UnsafeMutableRawPointer(out).assumingMemoryBound(to: Float64.self)
        gemm(2 * n, k, m, 1, vReal, 2 * n, .N, S, m, .N, 0, outReal, 2 * n)
    }

    @discardableResult
    @inlinable@_transparent
    public static func denseHermitianEigen(m: Int,
                                           a: UnsafeMutablePointer<Complex128>,
                                           ldA: Int,
                                           w: UnsafeMutablePointer<Float64>,
                                           computeVectors: Bool) -> Int {
        switch computeVectors {
        case false:
            let rw = UnsafeMutablePointer<Float64>.allocate(capacity: max(1, 3 * m - 2))
            defer { rw.deallocate() }
            let query = heev(m, a.mutableRawPointer, max(1, ldA), .U, false, w, nil, -1, rw)
            if query < 0 { return query }
            let lw = max(1, query)
            let work = UnsafeMutablePointer<Complex128>.allocate(capacity: lw)
            defer { work.deallocate() }
            return heev(m, a.mutableRawPointer, max(1, ldA), .U, false, w, work.mutableRawPointer, lw, rw)
        case true:
            var wQuery = Complex128.zero
            var rwQuery: Float64 = 0
            var iQuery: Int = 0
            let qInfo = withUnsafeMutablePointer(to: &wQuery) { wp in
                heevd(m, a.mutableRawPointer, max(1, ldA), .U, true, w,
                      wp.mutableRawPointer, -1, &rwQuery, -1, &iQuery, -1)
            }
            if qInfo != 0 { return qInfo }
            let lw = max(1, Int(wQuery.real))
            let lrw = max(1, Int(rwQuery))
            let liw = max(1, iQuery)
            let work = UnsafeMutablePointer<Complex128>.allocate(capacity: lw)
            defer { work.deallocate() }
            let rwork = UnsafeMutablePointer<Float64>.allocate(capacity: lrw)
            defer { rwork.deallocate() }
            let iwork = UnsafeMutablePointer<Int>.allocate(capacity: liw)
            defer { iwork.deallocate() }
            return heevd(m, a.mutableRawPointer, max(1, ldA), .U, true, w,
                         work.mutableRawPointer, lw, rwork, lrw, iwork, liw)
        }
    }

    @discardableResult
    @inlinable@_transparent
    public static func bandedHermitianEigen(m: Int,
                                            kd: Int,
                                            ab: UnsafeMutablePointer<Complex128>,
                                            ldAB: Int,
                                            w: UnsafeMutablePointer<Float64>,
                                            z: UnsafeMutablePointer<Complex128>,
                                            ldZ: Int,
                                            computeVectors: Bool) -> Int {
        var wQuery = Complex128.zero
        var rwQuery: Float64 = 0
        var iQuery: Int = 0
        let qInfo = withUnsafeMutablePointer(to: &wQuery) { wp in
            hbevd(m, kd, ab.mutableRawPointer, max(1, ldAB), .U, computeVectors, w,
                  z.mutableRawPointer, max(1, ldZ),
                  wp.mutableRawPointer, -1, &rwQuery, -1, &iQuery, -1)
        }
        if qInfo != 0 { return qInfo }
        let lw = max(1, Int(wQuery.real))
        let lrw = max(1, Int(rwQuery))
        let liw = max(1, iQuery)
        let work = UnsafeMutablePointer<Complex128>.allocate(capacity: lw)
        defer { work.deallocate() }
        let rwork = UnsafeMutablePointer<Float64>.allocate(capacity: lrw)
        defer { rwork.deallocate() }
        let iwork = UnsafeMutablePointer<Int>.allocate(capacity: liw)
        defer { iwork.deallocate() }
        return hbevd(m, kd, ab.mutableRawPointer, max(1, ldAB), .U, computeVectors, w,
                     z.mutableRawPointer, max(1, ldZ),
                     work.mutableRawPointer, lw, rwork, lrw, iwork, liw)
    }

    @inlinable@_transparent
    public static func MultiplySymmetricMatrix(n: Int,
                                               nrhs: Int,
                                               colStart: UnsafePointer<Int>,
                                               rowIndex: UnsafePointer<Int32>,
                                               valArray: UnsafePointer<Complex128>,
                                               triangle: SparseTriangle,
                                               X: UnsafePointer<Complex128>, ldX: Int,
                                               Y: UnsafeMutablePointer<Complex128>, ldY: Int) {
        var attr = SparseAttributesComplex_t()
        attr.kind = SparseHermitian
        attr.triangle = triangle.rawValue
        let structure = SparseMatrixStructureComplex(rowCount: .init(n), columnCount: .init(n),
                                                     columnStarts: .init(mutating: colStart),
                                                     rowIndices: .init(mutating: rowIndex),
                                                     attributes: attr, blockSize: 1)
        SparseMultiply(SparseMatrix_Complex_Double(structure: structure, data: .init(valArray)),
                       DenseMatrix_Complex_Double(rowCount: .init(n), columnCount: .init(nrhs), columnStride: .init(ldX), attributes: .init(), data: .init(X)),
                       DenseMatrix_Complex_Double(rowCount: .init(n), columnCount: .init(nrhs), columnStride: .init(ldY), attributes: .init(), data: .init(Y)))
    }

    @inlinable@_transparent
    public static func Factorization(type: SparseFactorization_t,
                                     m: Int, n: Int,
                                     colStart: UnsafePointer<Int>,
                                     rowIndex: UnsafePointer<Int32>,
                                     valArray: UnsafePointer<Complex128>,
                                     symmetry: SparseSymmetry,
                                     opA: Op) -> SparseOpaqueFactorization {
        let attr = makeComplexSparseAttributes(symmetry: symmetry, op: opA)
        let structure = SparseMatrixStructureComplex(rowCount: .init(m), columnCount: .init(n),
                                                     columnStarts: .init(mutating: colStart),
                                                     rowIndices: .init(mutating: rowIndex),
                                                     attributes: attr, blockSize: 1)
        return SparseFactor(type, SparseMatrix_Complex_Double(structure: structure, data: .init(valArray)))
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
                             Y: UnsafePointer<Complex128>, ldY: Int, opY: Op,
                             X: UnsafeMutablePointer<Complex128>, ldX: Int, opX: Op) {
        let y = switch opY {
        case .T:
            DenseMatrix_Complex_Double(rowCount: .init(nrhs), columnCount: .init(m), columnStride: .init(ldY),
                                       attributes: .init().t, data: .init(Y))
        case .C:
            DenseMatrix_Complex_Double(rowCount: .init(nrhs), columnCount: .init(m), columnStride: .init(ldY),
                                       attributes: .init().c, data: .init(Y))
        case .N:
            DenseMatrix_Complex_Double(rowCount: .init(m), columnCount: .init(nrhs), columnStride: .init(ldY),
                                       attributes: .init(), data: .init(Y))
        }
        let x = switch opX {
        case .T:
            DenseMatrix_Complex_Double(rowCount: .init(nrhs), columnCount: .init(n), columnStride: .init(ldX),
                                       attributes: .init().t, data: .init(X))
        case .C:
            DenseMatrix_Complex_Double(rowCount: .init(nrhs), columnCount: .init(n), columnStride: .init(ldX),
                                       attributes: .init().c, data: .init(X))
        case .N:
            DenseMatrix_Complex_Double(rowCount: .init(n), columnCount: .init(nrhs), columnStride: .init(ldX),
                                       attributes: .init(), data: .init(X))
        }
        SparseSolve(factorization, y, x)
    }

    @inlinable@_transparent
    public static func SolveVector(factorization: SparseOpaqueFactorization,
                                   n: Int,
                                   b: UnsafePointer<Complex128>,
                                   x: UnsafeMutablePointer<Complex128>) {
        SparseSolve(factorization,
                    DenseVector_Complex_Double(count: .init(n), data: .init(b)),
                    DenseVector_Complex_Double(count: .init(n), data: .init(x)))
    }

    @inlinable@_transparent
    public static func MultiplySymmetricVector(n: Int,
                                               colStart: UnsafePointer<Int>,
                                               rowIndex: UnsafePointer<Int32>,
                                               valArray: UnsafePointer<Complex128>,
                                               triangle: SparseTriangle,
                                               x: UnsafePointer<Complex128>,
                                               y: UnsafeMutablePointer<Complex128>) {
        var attr = SparseAttributesComplex_t()
        attr.kind = SparseHermitian
        attr.triangle = triangle.rawValue
        let structure = SparseMatrixStructureComplex(rowCount: .init(n), columnCount: .init(n),
                                                     columnStarts: .init(mutating: colStart),
                                                     rowIndices: .init(mutating: rowIndex),
                                                     attributes: attr, blockSize: 1)
        SparseMultiply(SparseMatrix_Complex_Double(structure: structure, data: .init(valArray)),
                       DenseVector_Complex_Double(count: .init(n), data: .init(x)),
                       DenseVector_Complex_Double(count: .init(n), data: .init(y)))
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
                                      valArray: UnsafePointer<Complex128>,
                                      symmetry: SparseSymmetry,
                                      op: Op) -> SparseOpaquePreconditioner {
        let attr = makeComplexSparseAttributes(symmetry: symmetry, op: op)
        let structure = SparseMatrixStructureComplex(rowCount: .init(m), columnCount: .init(n),
                                                     columnStarts: .init(mutating: colStart),
                                                     rowIndices: .init(mutating: rowIndex),
                                                     attributes: attr, blockSize: 1)
        return SparseCreatePreconditioner(type, SparseMatrix_Complex_Double(structure: structure, data: .init(valArray)))
    }

    @discardableResult
    @inlinable@_transparent
    public static func Solve(method: SparseIterativeMethod,
                             preconditioner: SparseOpaquePreconditioner,
                             m: Int, n: Int, nrhs k: Int,
                             colStart: UnsafePointer<Int>,
                             rowIndex: UnsafePointer<Int32>,
                             valArray: UnsafePointer<Complex128>,
                             symmetry: SparseSymmetry,
                             opA: Op,
                             Y: UnsafePointer<Complex128>, ldY: Int, opY: Op,
                             X: UnsafeMutablePointer<Complex128>, ldX: Int, opX: Op) -> SparseIterativeStatus_t {
        let attr = makeComplexSparseAttributes(symmetry: symmetry, op: opA)
        let structure = SparseMatrixStructureComplex(rowCount: .init(m), columnCount: .init(n),
                                                     columnStarts: .init(mutating: colStart),
                                                     rowIndices: .init(mutating: rowIndex),
                                                     attributes: attr, blockSize: 1)
        let (rhsRows, solRows) = switch (symmetry, opA) {
        case (.ordinary, .T), (.ordinary, .C): (n, m)
        default: (m, n)
        }
        let y = switch opY {
        case .T:
            DenseMatrix_Complex_Double(rowCount: .init(k), columnCount: .init(rhsRows), columnStride: .init(ldY),
                                       attributes: .init().t, data: .init(Y))
        case .C:
            DenseMatrix_Complex_Double(rowCount: .init(k), columnCount: .init(rhsRows), columnStride: .init(ldY),
                                       attributes: .init().c, data: .init(Y))
        case .N:
            DenseMatrix_Complex_Double(rowCount: .init(rhsRows), columnCount: .init(k), columnStride: .init(ldY),
                                       attributes: .init(), data: .init(Y))
        }
        let x = switch opX {
        case .T:
            DenseMatrix_Complex_Double(rowCount: .init(k), columnCount: .init(solRows), columnStride: .init(ldX),
                                       attributes: .init().t, data: .init(X))
        case .C:
            DenseMatrix_Complex_Double(rowCount: .init(k), columnCount: .init(solRows), columnStride: .init(ldX),
                                       attributes: .init().c, data: .init(X))
        case .N:
            DenseMatrix_Complex_Double(rowCount: .init(solRows), columnCount: .init(k), columnStride: .init(ldX),
                                       attributes: .init(), data: .init(X))
        }
        return SparseSolve(method, SparseMatrix_Complex_Double(structure: structure, data: .init(valArray)), y, x, preconditioner)
    }

    @inlinable@_transparent
    public static func Cleanup(preconditioner: SparseOpaquePreconditioner) {
        SparseCleanup(preconditioner)
    }

    public static func solveSymmetricEigen(
        n: Int,
        triuK: CSCStorage<Complex128>,
        triuM: Optional<CSCStorage<Complex128>>,
        count: Int,
        sigma: Float64,
        maxEigenvalue: Optional<Float64>,
        tolerance: Optional<Float64>,
        maxSubspace: Optional<Int>,
        seed: UInt64
    ) throws -> SparseEigenResult<Complex128> {
        try shiftInvertLanczosKernel(n: n, triuK: triuK, triuM: triuM,
                                     count: count, sigma: sigma,
                                     maxEigenvalue: maxEigenvalue,
                                     tolerance: tolerance,
                                     maxSubspace: maxSubspace,
                                     seed: seed)
    }
}
