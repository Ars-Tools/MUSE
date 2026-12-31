//
//  AuditRegressionTests.swift
//  MUSE
//
import Testing
import Complex
import MKL
import BLAS
import LAPACK
import vFORCE
import simd

@inline(__always)
private func c64(_ r: Float32, _ i: Float32) -> complex64_t {
    complex_make(simd_float2(r, i))
}

@inline(__always)
private func c128(_ r: Float64, _ i: Float64) -> complex128_t {
    complex_make(simd_double2(r, i))
}

@Suite("AMX Audit Regressions")
struct AMXAuditRegressionTests {
    @Test("complex64_t getrf and getri use cgetrf_ / cgetri_ (small and >64 heap path)")
    func complex64LUAndInverse() {
        // 2x2 column-major: A = [[2+i, 1], [1-i, 3+2i]]
        var a: [complex64_t] = [
            c64(2, 1),
            c64(1, -1),
            c64(1, 0),
            c64(3, 2),
        ]
        let aOrig = a
        var ipiv: [Int] = [0, 0]
        let rfInfo = getrf(2, 2, &a, 2, &ipiv)
        #expect(rfInfo == 0)

        let riInfo = getri(2, &a, 2, ipiv, nil, 0)
        #expect(riInfo == 0)

        // Verify aOrig * a == I_2
        for c in 0..<2 {
            for r in 0..<2 {
                var sum = simd_float2(0, 0)
                for k in 0..<2 {
                    sum = cfma(aOrig[k * 2 + r], a[c * 2 + k], complex_make(sum)).vector
                }
                let expected: Float32 = (r == c) ? 1 : 0
                #expect(abs(sum.x - expected) < 1e-5)
                #expect(abs(sum.y) < 1e-5)
            }
        }

        // Exercise n = 70 (> 64 heap workspace fallback) on diagonal matrix
        let n = 70
        var diag = [complex64_t](repeating: c64(0, 0), count: n * n)
        for i in 0..<n {
            diag[i * n + i] = c64(2, 1) // 1 / (2 + i) = (2 - i) / 5 = 0.4 - 0.2i
        }
        var piv70 = [Int](repeating: 0, count: n)
        #expect(getrf(n, n, &diag, n, &piv70) == 0)
        #expect(getri(n, &diag, n, piv70, nil, 0) == 0)
        #expect(abs(diag[0].r - 0.4) < 1e-6)
        #expect(abs(diag[0].i - (-0.2)) < 1e-6)
        #expect(abs(diag[(n - 1) * n + (n - 1)].r - 0.4) < 1e-6)
        #expect(abs(diag[(n - 1) * n + (n - 1)].i - (-0.2)) < 1e-6)
    }

    @Test("complex64_t vDSP_fma VVV uses single-precision vDSP_zvma without buffer overrun")
    func complex64FMANoOverrun() {
        let x: [complex64_t] = [c64(1, 2), c64(3, -1)]
        let y: [complex64_t] = [c64(2, -1), c64(-1, 4)]
        let z: [complex64_t] = [c64(0.5, 1.5), c64(2, 3)]
        let canary = c64(12345, -67890)
        var w: [complex64_t] = [c64(0, 0), c64(0, 0), canary, canary]

        vDSP_fma(x, 1, y, 1, z, 1, &w, 1, 2)
        // (1+2i)*(2-i) + (0.5+1.5i) = (4+3i) + (0.5+1.5i) = 4.5 + 4.5i
        #expect(abs(w[0].r - 4.5) < 1e-5)
        #expect(abs(w[0].i - 4.5) < 1e-5)
        // (3-i)*(-1+4i) + (2+3i) = (1+13i) + (2+3i) = 3 + 16i
        #expect(abs(w[1].r - 3.0) < 1e-5)
        #expect(abs(w[1].i - 16.0) < 1e-5)
        // Canaries untouched!
        #expect(w[2].r == canary.r && w[2].i == canary.i)
        #expect(w[3].r == canary.r && w[3].i == canary.i)
    }

    @Test("complex64_t & complex128_t vDSP_div VS honors strides and prevents overflow")
    func complexVectorScalarDiv() {
        let x64: [complex64_t] = [
            c64(7e30, -4e30),
            c64(99, 99),
            c64(-2e30, 11e30),
        ]
        let y64 = c64(3e30, 4e30)
        let sentinel64 = c64(-77, 88)
        var z64 = [complex64_t](repeating: sentinel64, count: 6)
        vDSP_div(x64, 2, y64, &z64, 3, 2)

        // (7 - 4i) / (3 + 4i) = (5 - 40i) / 25 = 0.2 - 1.6i
        #expect(abs(z64[0].r - 0.2) < 1e-5)
        #expect(abs(z64[0].i - (-1.6)) < 1e-5)
        // (-2 + 11i) / (3 + 4i) = (38 + 41i) / 25 = 1.52 + 1.64i
        #expect(abs(z64[3].r - 1.52) < 1e-5)
        #expect(abs(z64[3].i - 1.64) < 1e-5)
        // Untouched stride slots
        #expect(z64[1].r == sentinel64.r && z64[2].r == sentinel64.r && z64[4].r == sentinel64.r)

        let x128: [complex128_t] = [
            c128(7e250, -4e250),
            c128(-2e250, 11e250),
        ]
        let y128 = c128(3e250, 4e250)
        var z128 = [complex128_t](repeating: c128(0, 0), count: 2)
        vDSP_div(x128, 1, y128, &z128, 1, 2)
        #expect(abs(z128[0].r - 0.2) < 1e-13)
        #expect(abs(z128[0].i - (-1.6)) < 1e-13)
        #expect(abs(z128[1].r - 1.52) < 1e-13)
        #expect(abs(z128[1].i - 1.64) < 1e-13)
    }

    @Test("vDSP_conj(complex128_t), vDSP_phas(complex64_t), libcproj(complex64_t), complex gesvj, null gels query, sparse_gather_dot")
    func complexHelpersAndGESVJ() {
        let arr128: [complex128_t] = [c128(1.25, -3.5), c128(-2.0, 4.75)]
        var conjOut = [complex128_t](repeating: c128(0, 0), count: 2)
        vDSP_conj(arr128, 1, &conjOut, 1, 2)
        #expect(conjOut[0].r == 1.25 && conjOut[0].i == 3.5)
        #expect(conjOut[1].r == -2.0 && conjOut[1].i == -4.75)

        let arr64: [complex64_t] = [c64(0, 2), c64(-3, 0)]
        var phaseOut: [Float32] = [0, 0]
        vDSP_phas(arr64, 1, &phaseOut, 1, 2)
        #expect(abs(phaseOut[0] - (.pi / 2)) < 1e-6)
        #expect(abs(abs(phaseOut[1]) - .pi) < 1e-6)

        let projInf = libcproj(c64(3, -.infinity))
        #expect(projInf.r == .infinity && projInf.i.sign == .minus)

        // Null-pointer workspace queries for complex gels / gglse
        let qGels = gels(4, 2, 1, nil as UnsafeMutablePointer<complex64_t>?, 4, .N, nil, 4, nil, -1)
        #expect(qGels > 0)
        let qGglse = gglse(4, 3, 2, nil as UnsafeMutablePointer<complex128_t>?, 4, nil, 2, nil, nil, nil, nil, -1)
        #expect(qGglse > 0)

        // Complex gesvj workspace query + execution on 2x2 diagonal [3+4i, 0; 0, 5-12i] -> singular values 13, 5
        var mat: [complex128_t] = [
            c128(3, 4), c128(0, 0),
            c128(0, 0), c128(5, -12),
        ]
        var sv: [Float64] = [0, 0]
        var vMat = [complex128_t](repeating: c128(0, 0), count: 4)
        let qSvj = gesvj(2, 2, &mat, 2, .G, &sv, 2, &vMat, 2, nil, -1, nil, -1)
        #expect(qSvj.x > 0 && qSvj.y > 0)
        var cwork = [complex128_t](repeating: c128(0, 0), count: max(6, Int(qSvj.x)))
        var rwork = [Float64](repeating: 0, count: max(6, Int(qSvj.y)))
        let svjRes = gesvj(2, 2, &mat, 2, .G, &sv, 2, &vMat, 2, &cwork, cwork.count, &rwork, rwork.count)
        #expect(svjRes.x == 0)
        let sortedSV = sv.sorted()
        #expect(abs(sortedSV[0] - 5.0) < 1e-12)
        #expect(abs(sortedSV[1] - 13.0) < 1e-12)

        // sparse_gather_dot & sparse_gather_dotc
        let xm: [complex128_t] = [c128(1, 2), c128(3, -1)]
        let xi: [Int64] = [0, 2]
        let ym: [complex128_t] = [c128(2, -1), c128(99, 99), c128(4, 5)]
        let uDot = sparse_gather_dot(2, xm, xi, ym, 1)
        let cDot = sparse_gather_dotc(2, xm, xi, ym, 1)
        // unconj: (1+2i)(2-i) + (3-i)(4+5i) = (4+3i) + (17+11i) = 21 + 14i
        #expect(abs(uDot.r - 21) < 1e-12 && abs(uDot.i - 14) < 1e-12)
        // conj(x): (1-2i)(2-i) + (3+i)(4+5i) = (0-5i) + (7+19i) = 7 + 14i
        #expect(abs(cDot.r - 7) < 1e-12 && abs(cDot.i - 14) < 1e-12)
    }
}
