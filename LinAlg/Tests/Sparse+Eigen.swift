//
//  Sparse+Eigen.swift
//  MUSE
//
import Darwin
import Testing
import Numerics
import Dense
import Sparse
import LinAlg

@Suite
struct SparseEigenTestCases {

    // MARK: - Helpers

    private func build1DLaplacianReal<T: BinaryFloatingPoint & MutableSparseScalar<T>>(
        n: Int,
        freeBoundaries: Bool = false
    ) -> CCS<T> {
        var entries: Array<(SIMD2<Int>, T)> = []
        entries.reserveCapacity(3 * n)
        for i in 0..<n {
            let diag: T = freeBoundaries ? ((i == 0 || i == n - 1) ? 1 : 2) : 2
            entries.append((SIMD2(i, i), diag))
            if i + 1 < n {
                entries.append((SIMD2(i, i + 1), -1))
                entries.append((SIMD2(i + 1, i), -1))
            }
        }
        return CCS<T>(shape: (n, n), entries)
    }

    private func build1DConsistentMassReal<T: BinaryFloatingPoint & MutableSparseScalar<T>>(n: Int) -> CCS<T> {
        var entries: Array<(SIMD2<Int>, T)> = []
        entries.reserveCapacity(3 * n)
        let fourSixth = T(4) / T(6)
        let oneSixth = T(1) / T(6)
        for i in 0..<n {
            entries.append((SIMD2(i, i), fourSixth))
            if i + 1 < n {
                entries.append((SIMD2(i, i + 1), oneSixth))
                entries.append((SIMD2(i + 1, i), oneSixth))
            }
        }
        return CCS<T>(shape: (n, n), entries)
    }

    private func verifyRealGeneralizedEigen<T: SparseSolverCompatibleElement & BinaryFloatingPoint>(
        K: CCS<T>,
        M: Optional<CCS<T>>,
        result: SparseEigenResult<T>,
        residualTol: T,
        orthoTol: T
    ) {
        let n = K.rows
        let k = result.values.count
        #expect(result.vectors.rows == n)
        #expect(result.vectors.cols == k)

        for idx in 1..<k {
            #expect(result.values[idx - 1] <= result.values[idx] + residualTol)
        }

        // Verify K φ_j = λ_j M φ_j and Φ^T M Φ = I
        var mCols = Array<Array<T>>(repeating: Array(repeating: .zero, count: n), count: k)
        for j in 0..<k {
            var phi = Array<T>(repeating: .zero, count: n)
            for r in 0..<n {
                phi[r] = result.vectors[r, j]
            }
            var kPhi = Array<T>(repeating: .zero, count: n)
            var mPhi = Array<T>(repeating: .zero, count: n)
            for col in 0..<n {
                for p in K.colStart[col]..<K.colStart[col + 1] {
                    let row = Int(K.rowIndex[p])
                    kPhi[row] += K.valArray[p] * phi[col]
                }
                if let M {
                    for p in M.colStart[col]..<M.colStart[col + 1] {
                        let row = Int(M.rowIndex[p])
                        mPhi[row] += M.valArray[p] * phi[col]
                    }
                } else {
                    mPhi[col] = phi[col]
                }
            }
            mCols[j] = mPhi

            let lam = result.values[j]
            var resSq: T = .zero
            var normK: T = .zero
            var normM: T = .zero
            for r in 0..<n {
                let diff = kPhi[r] - lam * mPhi[r]
                resSq += diff * diff
                normK += kPhi[r] * kPhi[r]
                normM += mPhi[r] * mPhi[r]
            }
            let scale = max(T(1), normK.squareRoot() + abs(lam) * normM.squareRoot())
            #expect(resSq.squareRoot() / scale < residualTol)
        }

        for i in 0..<k {
            for j in 0..<k {
                var dotVal: T = .zero
                for r in 0..<n {
                    dotVal += result.vectors[r, i] * mCols[j][r]
                }
                let expected: T = (i == j) ? 1 : 0
                #expect(abs(dotVal - expected) < orthoTol)
            }
        }
    }

    // MARK: - Float64 Tests

    @Test
    func float64StandardDirichletLaplacian() throws {
        let n = 60
        let k = 8
        let K = build1DLaplacianReal(n: n) as CCS<Float64>
        let res = try eigs(K, count: k)
        #expect(res.values.count == k)

        for m in 0..<k {
            let exact = 2.0 - 2.0 * Darwin.cos(Double(m + 1) * .pi / Double(n + 1))
            #expect(abs(res.values[m] - exact) < 1e-11)
        }
        verifyRealGeneralizedEigen(K: K, M: nil, result: res, residualTol: 1e-11, orthoTol: 1e-12)
    }

    @Test
    func float64GeneralizedFEMAndCutoff() throws {
        let n = 80
        let k = 12
        let K = build1DLaplacianReal(n: n) as CCS<Float64>
        let M = build1DConsistentMassReal(n: n) as CCS<Float64>

        // Exact generalized eigenvalues of 1D linear FEM on unit grid:
        // lambda_m = (2 - 2 cos theta) / (4/6 + 2/6 cos theta), theta = m*pi/(n+1)
        let res = try eigs(K, mass: M, count: k)
        #expect(res.values.count == k)
        for m in 0..<k {
            let theta = Double(m + 1) * .pi / Double(n + 1)
            let exact = (2.0 - 2.0 * Darwin.cos(theta)) / ((4.0 + 2.0 * Darwin.cos(theta)) / 6.0)
            #expect(abs(res.values[m] - exact) < 1e-10)
        }
        verifyRealGeneralizedEigen(K: K, M: M, result: res, residualTol: 1e-11, orthoTol: 1e-12)

        // Test maxEigenvalue upper cutoff (soundboard f_max filter)
        let cutoff = res.values[4] + 0.5 * (res.values[5] - res.values[4])
        let filtered = try eigs(K, mass: M, count: k, maxEigenvalue: cutoff)
        #expect(filtered.values.count == 5)
        for m in 0..<5 {
            #expect(filtered.values[m] <= cutoff)
            #expect(abs(filtered.values[m] - res.values[m]) < 1e-11)
        }
    }

    @Test
    func float64SemiDefiniteFreeBoundaryAndDegenerateModes() throws {
        // Two decoupled free-free 1D chains => TWO exact rigid-body zero eigenvalues (lambda_0 = lambda_1 = 0)
        // AND every elastic mode has multiplicity 2!
        let chainLen = 25
        let n = 2 * chainLen
        var kEntries: Array<(SIMD2<Int>, Float64)> = []
        var mEntries: Array<(SIMD2<Int>, Float64)> = []
        for chain in 0..<2 {
            let base = chain * chainLen
            for i in 0..<chainLen {
                let idx = base + i
                let diag = (i == 0 || i == chainLen - 1) ? 1.0 : 2.0
                kEntries.append((SIMD2(idx, idx), diag))
                mEntries.append((SIMD2(idx, idx), 1.0 + 0.2 * Double(i % 3)))
                if i + 1 < chainLen {
                    kEntries.append((SIMD2(idx, idx + 1), -1.0))
                    kEntries.append((SIMD2(idx + 1, idx), -1.0))
                    mEntries.append((SIMD2(idx, idx + 1), 0.1))
                    mEntries.append((SIMD2(idx + 1, idx), 0.1))
                }
            }
        }
        let K = CCS<Float64>(shape: (n, n), kEntries)
        let M = CCS<Float64>(shape: (n, n), mEntries)

        let res = try eigs(K, mass: M, count: 8)
        #expect(res.values.count == 8)
        // First two modes must be the two zero rigid-body modes
        #expect(abs(res.values[0]) < 1e-11)
        #expect(abs(res.values[1]) < 1e-11)
        // Subsequent degenerate pairs must match each other
        #expect(abs(res.values[2] - res.values[3]) < 1e-10)
        #expect(abs(res.values[4] - res.values[5]) < 1e-10)
        #expect(res.values[2] > 1e-3)

        verifyRealGeneralizedEigen(K: K, M: M, result: res, residualTol: 1e-10, orthoTol: 1e-11)
    }

    @Test
    func float64InteriorShiftLDLTAndLazySparseInputs() throws {
        let n = 40
        let K = build1DLaplacianReal(n: n) as CCS<Float64>
        let M = build1DConsistentMassReal(n: n) as CCS<Float64>

        // Interior shift sigma = 1.5 (strictly inside spectrum (0, 12))
        let resInterior = try eigs(K, mass: M, count: 4, sigma: 1.5)
        #expect(resInterior.values.count == 4)
        verifyRealGeneralizedEigen(K: K, M: M, result: resInterior, residualTol: 1e-10, orthoTol: 1e-11)

        // Lazy SparseMatrix expression `2.0 * K + 0.5 * M` passed directly to `eigs`
        let lazyOp = 2.0 * K + 0.5 * M
        let resLazy = try eigs(lazyOp, mass: M, count: 5)
        let refDirect = try eigs(K, mass: M, count: 5)
        for i in 0..<5 {
            #expect(abs(resLazy.values[i] - (2.0 * refDirect.values[i] + 0.5)) < 1e-10)
        }
    }

    // MARK: - Float32 Tests

    @Test
    func float32GeneralizedAndSemiDefinite() throws {
        let n = 40
        let k = 6
        let K = build1DLaplacianReal(n: n, freeBoundaries: true) as CCS<Float32>
        let M = build1DConsistentMassReal(n: n) as CCS<Float32>

        let res = try eigs(K, mass: M, count: k)
        #expect(res.values.count == k)
        #expect(abs(res.values[0]) < 1e-4)
        #expect(res.values[1] > 1e-3)
        verifyRealGeneralizedEigen(K: K, M: M, result: res, residualTol: 5e-5, orthoTol: 1e-4)
    }

    // MARK: - Complex128 & Complex64 Hermitian Tests

    @Test
    func complex128HermitianGeneralizedAndSemiDefinite() throws {
        // Magnetic / Bloch-phase Hermitian chain: H_{i, i+1} = -exp(-i*phi), H_{i+1, i} = -exp(+i*phi)
        // Unitary gauge equivalence preserves exact real spectrum of free-free Laplacian (with zero mode lambda_0 = 0!),
        // while eigenvectors are genuinely complex!
        let n = 50
        let k = 7
        let phase = 0.37
        let hopUpper = Complex128(real: -Darwin.cos(phase), imag: Darwin.sin(phase))
        let hopLower = hopUpper.conj

        var kEntries: Array<(SIMD2<Int>, Complex128)> = []
        var mEntries: Array<(SIMD2<Int>, Complex128)> = []
        let mOffUpper = Complex128(real: 0.1 * Darwin.cos(phase), imag: -0.1 * Darwin.sin(phase))
        let mOffLower = mOffUpper.conj

        for i in 0..<n {
            let d = (i == 0 || i == n - 1) ? 1.0 : 2.0
            kEntries.append((SIMD2(i, i), Complex128(real: d, imag: 0)))
            mEntries.append((SIMD2(i, i), Complex128(real: 1.2, imag: 0)))
            if i + 1 < n {
                kEntries.append((SIMD2(i, i + 1), hopUpper))
                kEntries.append((SIMD2(i + 1, i), hopLower))
                mEntries.append((SIMD2(i, i + 1), mOffUpper))
                mEntries.append((SIMD2(i + 1, i), mOffLower))
            }
        }
        let K = CCS<Complex128>(shape: (n, n), kEntries)
        let M = CCS<Complex128>(shape: (n, n), mEntries)

        let res = try eigs(K, mass: M, count: k)
        #expect(res.values.count == k)
        #expect(abs(res.values[0]) < 1e-11)

        // Verify K φ_j = λ_j M φ_j and Hermitian M-orthonormality Φ^H M Φ = I
        var mCols = Array<Array<Complex128>>(repeating: Array(repeating: .zero, count: n), count: k)
        for j in 0..<k {
            var phi = Array<Complex128>(repeating: .zero, count: n)
            for r in 0..<n { phi[r] = res.vectors[r, j] }

            var kPhi = Array<Complex128>(repeating: .zero, count: n)
            var mPhi = Array<Complex128>(repeating: .zero, count: n)
            for col in 0..<n {
                for p in K.colStart[col]..<K.colStart[col + 1] {
                    kPhi[Int(K.rowIndex[p])] += K.valArray[p] * phi[col]
                }
                for p in M.colStart[col]..<M.colStart[col + 1] {
                    mPhi[Int(M.rowIndex[p])] += M.valArray[p] * phi[col]
                }
            }
            mCols[j] = mPhi

            let lam = Complex128(real: res.values[j], imag: 0)
            var resSq = 0.0
            var normK = 0.0
            var normM = 0.0
            for r in 0..<n {
                let diff = kPhi[r] - lam * mPhi[r]
                resSq += diff.magnitude * diff.magnitude
                normK += kPhi[r].magnitude * kPhi[r].magnitude
                normM += mPhi[r].magnitude * mPhi[r].magnitude
            }
            let scale = max(1.0, normK.squareRoot() + abs(res.values[j]) * normM.squareRoot())
            #expect(resSq.squareRoot() / scale < 1e-11)
        }

        for i in 0..<k {
            for j in 0..<k {
                var inner = Complex128.zero
                for r in 0..<n {
                    inner += res.vectors[r, i].conj * mCols[j][r]
                }
                let expected = (i == j) ? Complex128(real: 1, imag: 0) : .zero
                #expect((inner - expected).magnitude < 1e-12)
            }
        }
    }

    @Test
    func complex64HermitianGeneralized() throws {
        let n = 36
        let k = 5
        let phase: Float32 = 0.42
        let hopUpper = Complex64(real: -Darwin.cosf(phase), imag: Darwin.sinf(phase))
        let hopLower = hopUpper.conj

        var kEntries: Array<(SIMD2<Int>, Complex64)> = []
        var mEntries: Array<(SIMD2<Int>, Complex64)> = []
        for i in 0..<n {
            kEntries.append((SIMD2(i, i), Complex64(real: 2.0, imag: 0)))
            mEntries.append((SIMD2(i, i), Complex64(real: 1.1, imag: 0)))
            if i + 1 < n {
                kEntries.append((SIMD2(i, i + 1), hopUpper))
                kEntries.append((SIMD2(i + 1, i), hopLower))
                mEntries.append((SIMD2(i, i + 1), Complex64(real: 0.08, imag: -0.04)))
                mEntries.append((SIMD2(i + 1, i), Complex64(real: 0.08, imag: 0.04)))
            }
        }
        let K = CCS<Complex64>(shape: (n, n), kEntries)
        let M = CCS<Complex64>(shape: (n, n), mEntries)

        let res = try eigs(K, mass: M, count: k)
        #expect(res.values.count == k)

        var mCols = Array<Array<Complex64>>(repeating: Array(repeating: .zero, count: n), count: k)
        for j in 0..<k {
            var phi = Array<Complex64>(repeating: .zero, count: n)
            for r in 0..<n { phi[r] = res.vectors[r, j] }

            var kPhi = Array<Complex64>(repeating: .zero, count: n)
            var mPhi = Array<Complex64>(repeating: .zero, count: n)
            for col in 0..<n {
                for p in K.colStart[col]..<K.colStart[col + 1] {
                    kPhi[Int(K.rowIndex[p])] += K.valArray[p] * phi[col]
                }
                for p in M.colStart[col]..<M.colStart[col + 1] {
                    mPhi[Int(M.rowIndex[p])] += M.valArray[p] * phi[col]
                }
            }
            mCols[j] = mPhi

            let lam = Complex64(real: res.values[j], imag: 0)
            var resSq: Float32 = 0
            var normK: Float32 = 0
            var normM: Float32 = 0
            for r in 0..<n {
                let diff = kPhi[r] - lam * mPhi[r]
                resSq += diff.magnitude * diff.magnitude
                normK += kPhi[r].magnitude * kPhi[r].magnitude
                normM += mPhi[r].magnitude * mPhi[r].magnitude
            }
            let scale = max(Float32(1), normK.squareRoot() + abs(res.values[j]) * normM.squareRoot())
            #expect(resSq.squareRoot() / scale < 5e-5)
        }

        for i in 0..<k {
            for j in 0..<k {
                var inner = Complex64.zero
                for r in 0..<n {
                    inner += res.vectors[r, i].conj * mCols[j][r]
                }
                let expected = (i == j) ? Complex64(real: 1, imag: 0) : .zero
                #expect((inner - expected).magnitude < 1e-4)
            }
        }
    }

    @Test
    func float64SixRigidBodyZeroModesAnd2DPlateMesh() throws {
        // 1) 6-DOF rigid-body zero modes (simulating 3D unconstrained solid: 6 decoupled free-free chains -> 6 exact zero eigenvalues!)
        let seg = 12
        let n6 = 6 * seg
        var k6: Array<(SIMD2<Int>, Float64)> = []
        var m6: Array<(SIMD2<Int>, Float64)> = []
        for comp in 0..<6 {
            let base = comp * seg
            let stiffScale = 1.0 + 0.15 * Double(comp)
            for i in 0..<seg {
                let idx = base + i
                let d = ((i == 0 || i == seg - 1) ? 1.0 : 2.0) * stiffScale
                k6.append((SIMD2(idx, idx), d))
                m6.append((SIMD2(idx, idx), 1.0 + 0.1 * Double(i % 2)))
                if i + 1 < seg {
                    k6.append((SIMD2(idx, idx + 1), -stiffScale))
                    k6.append((SIMD2(idx + 1, idx), -stiffScale))
                }
            }
        }
        let K6 = CCS<Float64>(shape: (n6, n6), k6)
        let M6 = CCS<Float64>(shape: (n6, n6), m6)
        let res6 = try eigs(K6, mass: M6, count: 12)
        #expect(res6.values.count == 12)
        for z in 0..<6 {
            #expect(abs(res6.values[z]) < 1e-11)
        }
        #expect(res6.values[6] > 1e-2)
        verifyRealGeneralizedEigen(K: K6, M: M6, result: res6, residualTol: 1e-10, orthoTol: 1e-11)

        // 2) 2D square membrane 15x15 = 225 DOFs (exact degenerate (1,2)/(2,1), (1,3)/(3,1), (2,3)/(3,2) modes!)
        // Also verify zero-copy upper-triangle-only CCS input gives identical eigenvalues to full CCS!
        let g = 15
        let n2d = g * g
        var fullEntries: Array<(SIMD2<Int>, Float64)> = []
        var colStart = Array<Int>(repeating: 0, count: n2d + 1)
        var upperRowIdx = Array<Int32>()
        var upperVals = Array<Float64>()

        for cy in 0..<g {
            for cx in 0..<g {
                let col = cy * g + cx
                // Add upper-triangle neighbors in strictly increasing row order: (cy-1, cx), (cy, cx-1), (cy, cx)
                if cy > 0 {
                    let up = (cy - 1) * g + cx
                    upperRowIdx.append(Int32(up))
                    upperVals.append(-1.0)
                    fullEntries.append((SIMD2(up, col), -1.0))
                    fullEntries.append((SIMD2(col, up), -1.0))
                }
                if cx > 0 {
                    let left = cy * g + (cx - 1)
                    upperRowIdx.append(Int32(left))
                    upperVals.append(-1.0)
                    fullEntries.append((SIMD2(left, col), -1.0))
                    fullEntries.append((SIMD2(col, left), -1.0))
                }
                upperRowIdx.append(Int32(col))
                upperVals.append(4.0)
                fullEntries.append((SIMD2(col, col), 4.0))
                colStart[col + 1] = upperRowIdx.count
            }
        }

        let K2DFull = CCS<Float64>(shape: (n2d, n2d), fullEntries)
        let K2DUpperZeroCopy = CCS<Float64>(rows: n2d, cols: n2d, colStart: colStart, rowIndex: upperRowIdx, valArray: upperVals)

        let resFull = try eigs(K2DFull, count: 10)
        let resUpper = try eigs(K2DUpperZeroCopy, count: 10)
        #expect(resFull.values.count == 10)
        #expect(resUpper.values.count == 10)

        // Exact (1,2) and (2,1) degenerate pair at indices 1 and 2
        let lam12Exact = (2.0 - 2.0 * Darwin.cos(1.0 * .pi / Double(g + 1))) + (2.0 - 2.0 * Darwin.cos(2.0 * .pi / Double(g + 1)))
        #expect(abs(resFull.values[1] - lam12Exact) < 1e-11)
        #expect(abs(resFull.values[2] - lam12Exact) < 1e-11)
        for i in 0..<10 {
            #expect(abs(resFull.values[i] - resUpper.values[i]) < 1e-11)
        }
        verifyRealGeneralizedEigen(K: K2DFull, M: nil, result: resFull, residualTol: 1e-11, orthoTol: 1e-12)
    }

    @Test
    func soundboardPlateCutoffEarlyStop() throws {
        // 45 x 49 = 2,205 DOF 2D orthotropic plate-like biharmonic/Laplacian mesh,
        // requesting count = 320 with maxEigenvalue selecting ~70 modes (matching Forte AUv3ExtensionTests).
        let nx = 45
        let ny = 49
        let n = nx * ny
        var colStart = Array<Int>(repeating: 0, count: n + 1)
        var kRow = Array<Int32>()
        var kVal = Array<Float64>()
        var mRow = Array<Int32>()
        var mVal = Array<Float64>()
        kRow.reserveCapacity(n * 7)
        kVal.reserveCapacity(n * 7)
        mRow.reserveCapacity(n * 3)
        mVal.reserveCapacity(n * 3)

        let sx = 1.2e6
        let sy = 0.85e6
        for cy in 0..<ny {
            for cx in 0..<nx {
                let col = cy * nx + cx
                if cy >= 1 {
                    let rUp = (cy - 1) * nx + cx
                    kRow.append(Int32(rUp)); kVal.append(-sy)
                    mRow.append(Int32(rUp)); mVal.append(0.08)
                }
                if cx >= 1 {
                    let rL = cy * nx + (cx - 1)
                    kRow.append(Int32(rL)); kVal.append(-sx)
                    mRow.append(Int32(rL)); mVal.append(0.08)
                }
                kRow.append(Int32(col)); kVal.append(2.0 * (sx + sy))
                mRow.append(Int32(col)); mVal.append(1.5)
                colStart[col + 1] = kRow.count
            }
        }
        var mColStart = Array<Int>(repeating: 0, count: n + 1)
        var mCursor = 0
        for cy in 0..<ny {
            for cx in 0..<nx {
                let col = cy * nx + cx
                var cnt = 1
                if cy >= 1 { cnt += 1 }
                if cx >= 1 { cnt += 1 }
                mCursor += cnt
                mColStart[col + 1] = mCursor
            }
        }

        let K = CCS<Float64>(rows: n, cols: n, colStart: colStart, rowIndex: kRow, valArray: kVal)
        let M = CCS<Float64>(rows: n, cols: n, colStart: mColStart, rowIndex: mRow, valArray: mVal)

        // ~65-75 modes lie below maxEig = 2.6e5 out of count = 320
        let maxEig = 2.6e5
        // Warm up Accelerate thread pool once, then time 5 consecutive solves (matching batch FEM tests)
        _ = try eigs(K, mass: M, count: 320, maxEigenvalue: maxEig)
        let t0 = ContinuousClock.now
        var res = try eigs(K, mass: M, count: 320, maxEigenvalue: maxEig)
        for _ in 0..<4 {
            res = try eigs(K, mass: M, count: 320, maxEigenvalue: maxEig)
        }
        let elapsed = (ContinuousClock.now - t0) / 5
        #expect(res.values.count == 74)
        #expect(res.values.last! <= maxEig)
        #expect(res.iterations < 300)
        #expect(elapsed < .milliseconds(150))

        // Verify exact eigenvalue agreement against a direct solve without `maxEigenvalue` cutoff
        let ref = try eigs(K, mass: M, count: res.values.count)
        #expect(ref.values.count == res.values.count)
        for i in 0..<res.values.count {
            #expect(abs(res.values[i] - ref.values[i]) <= 1e-10 * max(1.0, abs(ref.values[i])))
        }

        // Verify symmetric upper-triangle residual K φ_j = λ_j M φ_j and Φ^T M Φ = I on all 74 modes
        let kCnt = res.values.count
        var mCols = Array<Array<Float64>>(repeating: Array(repeating: .zero, count: n), count: kCnt)
        for j in 0..<kCnt {
            var phi = Array<Float64>(repeating: .zero, count: n)
            for r in 0..<n { phi[r] = res.vectors[r, j] }
            var kPhi = Array<Float64>(repeating: .zero, count: n)
            var mPhi = Array<Float64>(repeating: .zero, count: n)
            for col in 0..<n {
                for p in K.colStart[col]..<K.colStart[col + 1] {
                    let row = Int(K.rowIndex[p])
                    let kv = K.valArray[p]
                    kPhi[row] += kv * phi[col]
                    if row < col { kPhi[col] += kv * phi[row] }
                }
                for p in M.colStart[col]..<M.colStart[col + 1] {
                    let row = Int(M.rowIndex[p])
                    let mv = M.valArray[p]
                    mPhi[row] += mv * phi[col]
                    if row < col { mPhi[col] += mv * phi[row] }
                }
            }
            mCols[j] = mPhi
            let lam = res.values[j]
            var resSq = 0.0
            var normK = 0.0
            var normM = 0.0
            for r in 0..<n {
                let d = kPhi[r] - lam * mPhi[r]
                resSq += d * d
                normK += kPhi[r] * kPhi[r]
                normM += mPhi[r] * mPhi[r]
            }
            let scale = max(1.0, normK.squareRoot() + abs(lam) * normM.squareRoot())
            #expect(resSq.squareRoot() / scale < 1e-11)
        }
        for i in stride(from: 0, to: kCnt, by: 7) {
            for j in 0..<kCnt {
                var dotVal = 0.0
                for r in 0..<n { dotVal += res.vectors[r, i] * mCols[j][r] }
                #expect(abs(dotVal - (i == j ? 1.0 : 0.0)) < 1e-12)
            }
        }
    }
}
