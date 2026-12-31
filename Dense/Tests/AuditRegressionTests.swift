//
//  AuditRegressionTests.swift
//  MUSE
//
import Testing
import Layout
@testable import Dense

@Suite("Dense Audit Regressions")
struct DenseAuditRegressionTests {
    @Test("MatBuf row and column slice setters write to exact coordinates at non-zero row/col")
    func matBufSliceSetters() {
        // Row-major 3x4 matrix
        var rm = MatBuf<Float64>(rows: [
            [ 1,  2,  3,  4],
            [ 5,  6,  7,  8],
            [ 9, 10, 11, 12],
        ])
        rm[2, 1..<3] = VecBuf<Float64>([100, 200])[0...]
        #expect(rm[2, 0] == 9 && rm[2, 1] == 100 && rm[2, 2] == 200 && rm[2, 3] == 12)
        #expect(rm[0, 1] == 2 && rm[1, 1] == 6)

        rm[0..<2, 3] = VecBuf<Float64>([-40, -80])[0...]
        #expect(rm[0, 3] == -40 && rm[1, 3] == -80 && rm[2, 3] == 12)

        // Column-major 3x4 matrix
        var cm = MatBuf<Float64>(cols: [
            [1, 5,  9],
            [2, 6, 10],
            [3, 7, 11],
            [4, 8, 12],
        ])
        cm[2, 1..<3] = VecBuf<Float64>([100, 200])[0...]
        cm[0..<2, 3] = VecBuf<Float64>([-40, -80])[0...]
        for r in 0..<3 {
            for c in 0..<4 {
                #expect(cm[r, c] == rm[r, c])
            }
        }
    }

    @Test("Basic.Transpose rectangular [Range, Range] slice subscript")
    func transposeRangeSlice() throws {
        // x is 2x4, so y = Transpose(x) is 4x2
        let x = MatBuf<Int>(rows: [
            [10, 20, 30, 40],
            [50, 60, 70, 80],
        ])
        let y = Basic<Int>.Transpose(source: x)
        let sub = y[1..<4, 0..<2] // 3x2 submatrix of y
        #expect(sub.rows == 3 && sub.cols == 2)
        let mat = try MatBuf(sub)
        for r in 0..<3 {
            for c in 0..<2 {
                #expect(mat[r, c] == x[c, r + 1])
            }
        }
    }

    @Test("NDArray 3D slice setter and async BLAS.DOT (Col, Row, Row) GEMM")
    func tensorSliceSetterAndAsyncGEMM() async throws {
        var nd = [
            [[1.0, 2.0, 3.0], [4.0, 5.0, 6.0]],
            [[7.0, 8.0, 9.0], [10.0, 11.0, 12.0]],
        ] as NDArray<Float64>
        let patch = [
            [[100.0, 200.0]],
        ] as NDArray<Float64>
        nd[[1..<2, 0..<1, 1..<3]] = patch[[0..<1, 0..<1, 0..<2]]
        #expect(try nd[[1, 0, 0]][] == 7.0)
        #expect(try nd[[1, 0, 1]][] == 100.0)
        #expect(try nd[[1, 0, 2]][] == 200.0)
        #expect(try nd[[1, 1, 2]][] == 12.0)

        // Exercise async Tensor evaluation of BLAS.DOT with Column-major A (3x2), Row-major B (2x4), strategy = .rowMajor
        struct AsyncMatrix<Base: Matrix>: Matrix {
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

        let aCol = MatBuf<Float64>(cols: [
            [1, 2, 3],
            [4, 5, 6],
        ])
        let bRow = MatBuf<Float64>(rows: [
            [ 1,  0, -1,  2],
            [ 3,  1,  2, -1],
        ])
        let asyncDot = BLAS<Float64>.DOT(order: .rowMajor, width: 1, x: AsyncMatrix(base: aCol), y: bRow)
        let asyncMat = try await MatBuf<Float64>(asyncDot, for: .rowMajor)
        let syncMat = try await MatBuf<Float64>(aCol • bRow, for: .rowMajor)
        #expect(asyncMat.store == syncMat.store)
        // Row 0 of A*B: [1*1 + 4*3, 1*0 + 4*1, 1*(-1) + 4*2, 1*2 + 4*(-1)] = [13, 4, 7, -2]
        #expect(asyncMat[0, 0] == 13 && asyncMat[0, 1] == 4 && asyncMat[0, 2] == 7 && asyncMat[0, 3] == -2)
    }
}
