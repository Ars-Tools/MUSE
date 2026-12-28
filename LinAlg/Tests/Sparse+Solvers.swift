//
//  Sparse+Solvers.swift
//  MUSE
//
import Testing
import Numerics
import Dense
import Sparse
import LinAlg

@Suite
struct SparseSolverTestCases {
    @Test
    func zeroCopyCCSandCRSInitializers() {
        let ccs = CCS<Float64>(
            rows: 3,
            cols: 3,
            colStart: [0, 2, 4, 5],
            rowIndex: [0, 2, 1, 2, 2],
            valArray: [4.0, -1.0, 3.0, 0.5, 5.0]
        )
        #expect(ccs.colStart == [0, 2, 4, 5])
        #expect(ccs.rowIndex == [0, 2, 1, 2, 2])
        #expect(ccs[0, 0] == 4.0)
        #expect(ccs[2, 0] == -1.0)
        #expect(ccs[2, 1] == 0.5)
        #expect(ccs[0, 2] == 0.0)

        let crs = CRS<Float64>(
            rows: 2,
            cols: 3,
            rowStart: [0, 2, 3],
            colIndex: [0, 2, 1],
            valArray: [1.5, -2.5, 7.0]
        )
        #expect(crs.rowStart == [0, 2, 3])
        #expect(crs[0, 2] == -2.5)
        #expect(crs[1, 1] == 7.0)
    }

    @Test
    func directQRSolveAndCholeskySolve() throws {
        let A = CCS<Float64>(cols: [
            [4.0, -1.0, 0.0],
            [-1.0, 4.0, -1.0],
            [0.0, -1.0, 4.0],
        ])
        let bMat = MatBuf<Float64>(rows: [
            [1.0, 3.0],
            [2.0, 4.0],
            [3.0, 5.0],
        ])

        let xQR = solve(qr: A, b: bMat)
        let axQR = try MatBuf<Float64>(A • xQR, for: .rowMajor)
        for r in 0..<3 {
            for c in 0..<2 {
                #expect(abs(axQR[r, c] - bMat[r, c]) < 1e-11)
            }
        }

        let xChol = solve(cholesky: A, b: bMat)
        let axChol = try MatBuf<Float64>(A • xChol, for: .rowMajor)
        for r in 0..<3 {
            for c in 0..<2 {
                #expect(abs(axChol[r, c] - bMat[r, c]) < 1e-11)
            }
        }
    }

    @Test
    func iterativeSolversCGAndLSMR() throws {
        let A = CRS<Float64>(rows: [
            [4.0, -1.0, 0.0],
            [-1.0, 4.0, -1.0],
            [0.0, -1.0, 4.0],
        ])
        let bMat = MatBuf<Float64>(rows: [
            [1.0, 2.0],
            [2.0, 3.0],
            [3.0, 4.0],
        ])

        let xCG = solve(cg: A, b: bMat)
        let axCG = try MatBuf<Float64>(A • xCG, for: .rowMajor)
        for r in 0..<3 {
            for c in 0..<2 {
                #expect(abs(axCG[r, c] - bMat[r, c]) < 1e-6)
            }
        }

        let xLSMR = solve(lsmr: A, b: bMat)
        let axLSMR = try MatBuf<Float64>(A • xLSMR, for: .rowMajor)
        for r in 0..<3 {
            for c in 0..<2 {
                #expect(abs(axLSMR[r, c] - bMat[r, c]) < 1e-5)
            }
        }
    }

    @Test
    func householderQRAndDet() throws {
        let A = CCS<Float64>(cols: [
            [3.0, 1.0, 0.0],
            [1.0, 4.0, 2.0],
            [0.0, 2.0, 5.0],
        ])
        // det = 3*(20 - 4) - 1*(5 - 0) = 48 - 5 = 43
        let d = Householder<Float64>.det(A)
        #expect(abs(d - 43.0) < 1e-10)

        let (q, r) = Householder<Float64>.QR(A)
        let qr = CCS<Float64>(q • r)
        for row in 0..<3 {
            for col in 0..<3 {
                #expect(abs(qr[row, col] - A[row, col]) < 1e-10)
            }
        }
    }
}
