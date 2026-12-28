//
//  Dense+LU.swift
//  MUSE
//
import Testing
import Numerics
import Layout
import Dense
import Sparse
import LinAlg

@Suite
struct DenseLUTestCases {
    @Test
    func luSolveAndInverse() throws {
        let A = MatBuf<Float64>(rows: [
            [1, 1, 1],
            [0, 2, 2],
            [0, 0, 3],
        ])
        let solver = try LAPACK<Float64>.LU(factorize: A)
        #expect(abs(solver.det - 6.0) < 1e-12)

        let inv = solver.inv
        let ident = try MatBuf<Float64>(A • inv, for: .rowMajor)
        for r in 0..<3 {
            for c in 0..<3 {
                let expected = (r == c) ? 1.0 : 0.0
                #expect(abs(ident[r, c] - expected) < 1e-12)
            }
        }

        let b = [
            [1.0, 2.0, 6.0],
            [2.0, 3.0, 4.0],
            [2.0, 5.0, 8.0],
        ] as NDArray<Float64>
        let x = solver.solve(b: b)
        let reconstructed = try NDArray<Float64>(A • x, for: .rowMajor)
        for idx in 0..<reconstructed.store.count {
            #expect(abs(reconstructed.store[idx] - b.store[idx]) < 1e-12)
        }
    }

    @Test
    func luUnifiedSparsePermutationPLU() throws {
        // Requires non-trivial row pivoting
        let A = MatBuf<Float64>(rows: [
            [0.0, 2.0, 1.0],
            [1.0, -1.0, 3.0],
            [4.0, 1.0, -2.0],
        ])
        let lu = try LAPACK<Float64>.LU(factorize: A)
        let P: CCS<Float64> = lu.p
        let luProd = try MatBuf<Float64>(lu.l • lu.u, for: .columnMajor)
        let plu = try MatBuf<Float64>(P • luProd, for: .rowMajor)
        for r in 0..<3 {
            for c in 0..<3 {
                #expect(abs(plu[r, c] - A[r, c]) < 1e-12)
            }
        }
        // det(A) = 0 - 2*(-2 - 12) + 1*(1 - (-4)) = 28 + 5 = 33
        #expect(abs(lu.det - 33.0) < 1e-11)
    }
}
