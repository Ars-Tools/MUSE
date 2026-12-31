//
//  AuditRegressionTests.swift
//  MUSE
//
import Testing
import Layout
import Dense
@testable import Sparse

@Suite("Sparse Audit Regressions")
struct SparseAuditRegressionTests {
    @Test("CCS slice setters, empty k..<k slices across CCS/CRS/COO/DOK, and MSK rectangular masking")
    func sliceSettersEmptyRangesAndMask() {
        var ccs = CCS<Float64>(cols: [
            [1, 2, 3],
            [4, 5, 6],
            [7, 8, 9],
        ])
        ccs[1..<3, 2] = Vector<Float64>.DOK(shape: 2, [(0, 80.0), (1, 90.0)])
        #expect(ccs[0, 2] == 7 && ccs[1, 2] == 80 && ccs[2, 2] == 90)

        ccs[2, 0..<2] = Vector<Float64>.DOK(shape: 2, [(0, 30.0), (1, 60.0)])
        #expect(ccs[2, 0] == 30 && ccs[2, 1] == 60 && ccs[2, 2] == 90)

        // Empty non-zero range 2..<2 must not trap on any sparse matrix format
        #expect(ccs[2..<2, 0..<3].rows == 0 && ccs[0..<3, 2..<2].cols == 0)
        let crs = CRS<Float64>(ccs)
        #expect(crs[2..<2, 0..<3].rows == 0 && crs[0..<3, 2..<2].cols == 0)
        let coo = COO<Float64>(ccs)
        #expect(coo[2..<2, 0..<3].rows == 0 && coo[0..<3, 2..<2].cols == 0)
        let dok = DOK<Float64>(ccs)
        #expect(dok[2..<2, 0..<3].rows == 0 && dok[0..<3, 2..<2].cols == 0)

        // Rectangular Logical.MSK.Matrix (2x3) with non-rectangular active entries {(0, 0), (1, 2)}
        let mskSrc = CRS<Float64>(rows: [
            [10, 20, 30],
            [40, 50, 60],
        ])
        var msk = MSK(shape: (2, 3))
        msk[0, 0] = true
        msk[1, 2] = true
        let masked = mskSrc[msk]
        #expect(masked.rows == 2 && masked.cols == 3)
        #expect(masked[0, 0] == 10 && masked[0, 1] == 0 && masked[0, 2] == 0)
        #expect(masked[1, 0] == 0 && masked[1, 1] == 0 && masked[1, 2] == 60)
        let maskedCRS = CRS<Float64>(masked)
        #expect(maskedCRS[0, 0] == 10 && maskedCRS[0, 2] == 0 && maskedCRS[1, 0] == 0 && maskedCRS[1, 2] == 60)
    }

    @Test("Solver.SD sync evaluation with column-major B / row-major output")
    func sparseDenseMultiplySyncLayouts() throws {
        let sCRS = CRS<Float64>(rows: [
            [1, 2, 0],
            [0, 3, 4],
        ])
        let sCCS = CCS<Float64>(sCRS)
        // Column-major dense B (3x2)
        let bCol = MatBuf<Float64>(cols: [
            [1, 2, 3],
            [4, 5, 6],
        ])
        // Request .rowMajor evaluation -> exercises case ((1, ldb), (ldc, 1))!
        let sdCRS = try MatBuf<Float64>(sCRS • bCol, for: .rowMajor)
        let sdCCS = try MatBuf<Float64>(sCCS • bCol, for: .rowMajor)
        // Expected: [[1+4, 4+10], [6+12, 15+24]] = [[5, 14], [18, 39]]
        #expect(sdCRS[0, 0] == 5 && sdCRS[0, 1] == 14 && sdCRS[1, 0] == 18 && sdCRS[1, 1] == 39)
        #expect(sdCCS.store == sdCRS.store)
    }

    @Test("Solver.SD and Solver.DS async Tensor evaluation")
    func sparseDenseMultiplyAsync() async throws {
        let sCRS = CRS<Float64>(rows: [
            [1, 2, 0],
            [0, 3, 4],
        ])
        let sCCS = CCS<Float64>(sCRS)
        let bCol = MatBuf<Float64>(cols: [
            [1, 2, 3],
            [4, 5, 6],
        ])

        struct AsyncMatrix<Base: Dense.Matrix>: Dense.Matrix {
            typealias Element = Base.Element
            typealias Storage = Base.Storage
            typealias S = Base.S
            typealias T = Base.T
            typealias U = Base.U
            typealias V = Base.V
            let base: Base
            var rows: Int { base.rows }
            var cols: Int { base.cols }
            var transpose: T { base.transpose }
            subscript(row: Int, col: Int) -> U { base[row, col] }
            subscript(row: Int, col: some RangeExpression<Int>) -> V { base[row, col] }
            subscript(row: some RangeExpression<Int>, col: Int) -> V { base[row, col] }
            subscript(row: some RangeExpression<Int>, col: some RangeExpression<Int>) -> S { base[row, col] }
            func evaluation(for strategy: MemoryStrategy) throws -> (Array<Int>, @Sendable () async -> Storage) {
                try base.evaluation(for: strategy)
            }
        }

        let sdAsyncCRS = try await MatBuf<Float64>(Solver<Float64>.SD(order: .default, x: sCRS, y: AsyncMatrix(base: bCol)), for: .rowMajor)
        #expect(sdAsyncCRS[0, 0] == 5 && sdAsyncCRS[0, 1] == 14 && sdAsyncCRS[1, 0] == 18 && sdAsyncCRS[1, 1] == 39)

        let aRow = MatBuf<Float64>(rows: [
            [1, 2],
            [3, 4],
        ])
        let dsAsyncNode = Solver<Float64>.DS(order: .default, x: AsyncMatrix(base: aRow), y: sCCS)
        let asyncMat = try await MatBuf<Float64>(dsAsyncNode, for: .rowMajor)
        let syncMat = try await MatBuf<Float64>(aRow • sCCS, for: .rowMajor)
        #expect(asyncMat.store == syncMat.store)
        // [[1, 2], [3, 4]] * [[1, 2, 0], [0, 3, 4]] = [[1, 8, 8], [3, 18, 16]]
        #expect(asyncMat[0, 0] == 1 && asyncMat[0, 1] == 8 && asyncMat[0, 2] == 8)
        #expect(asyncMat[1, 0] == 3 && asyncMat[1, 1] == 18 && asyncMat[1, 2] == 16)
    }
}
