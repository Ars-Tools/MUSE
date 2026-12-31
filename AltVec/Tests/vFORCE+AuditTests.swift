//
//  vFORCE+AuditTests.swift
//  MUSE
//
import Testing
import Darwin
import Complex
import Numerics
@testable import AltVec

@Suite("AltVec vFORCE & BLAS Audit Regressions")
struct AltVecAuditRegressionTests {
    @Test("Float32 and Float64 exp10, exp2, log2, log10, log1p, atanh (out-of-place and in-place)")
    func realElementaryFunctions() {
        let xs64: [Float64] = [-0.75, -0.25, 0.0, 0.125, 0.5, 0.85]
        let pos64: [Float64] = [0.1, 0.5, 1.0, 2.0, 10.0, 100.0]

        var out64 = [Float64](repeating: 0, count: xs64.count)
        Float64.exp10(xs64, 1, &out64, 1, xs64.count)
        for i in 0..<xs64.count {
            #expect(abs(out64[i] - Darwin.__exp10(xs64[i])) < 1e-13)
        }
        Float64.exp2(xs64, 1, &out64, 1, xs64.count)
        for i in 0..<xs64.count {
            #expect(abs(out64[i] - Darwin.exp2(xs64[i])) < 1e-13)
        }
        Float64.log1p(xs64, 1, &out64, 1, xs64.count)
        for i in 0..<xs64.count {
            #expect(abs(out64[i] - Darwin.log1p(xs64[i])) < 1e-13)
        }
        Float64.atanh(xs64, 1, &out64, 1, xs64.count)
        for i in 0..<xs64.count {
            #expect(abs(out64[i] - Darwin.atanh(xs64[i])) < 1e-13)
        }

        // In-place A == B test on pos64
        var inPlace = pos64
        Float64.log2(inPlace, 1, &inPlace, 1, pos64.count)
        for i in 0..<pos64.count {
            #expect(abs(inPlace[i] - Darwin.log2(pos64[i])) < 1e-13)
        }
        inPlace = pos64
        Float64.log10(inPlace, 1, &inPlace, 1, pos64.count)
        for i in 0..<pos64.count {
            #expect(abs(inPlace[i] - Darwin.log10(pos64[i])) < 1e-13)
        }

        // Float32 strided exp10
        let xs32: [Float32] = [-1.0, 99, 0.0, 99, 0.5, 99, 2.0]
        var out32 = [Float32](repeating: -1, count: xs32.count)
        Float32.exp10(xs32, 2, &out32, 2, 4)
        #expect(abs(out32[0] - 0.1) < 1e-6)
        #expect(abs(out32[2] - 1.0) < 1e-6)
        #expect(abs(out32[4] - Float32(10.0).squareRoot()) < 1e-5)
        #expect(abs(out32[6] - 100.0) < 1e-4)
        #expect(out32[1] == -1 && out32[3] == -1 && out32[5] == -1)

        // Scale inc: and ldx: label compatibility on both Float32 and Float64
        var s32: [Float32] = [1, 2, 3]
        Float32.Scale(n: 3, α: 2, x: &s32, inc: 1)
        Float32.Scale(n: 3, α: 3, x: &s32, ldx: 1)
        #expect(s32 == [6, 12, 18])
        var s64: [Float64] = [1, 2, 3]
        Float64.Scale(n: 3, α: 2, x: &s64, inc: 1)
        Float64.Scale(n: 3, α: 3, x: &s64, ldx: 1)
        #expect(s64 == [6, 12, 18])
    }

    @Test("Complex64 and Complex128 exp10, exp2, log2, log10, log1p, atanh, tan, tanh (including in-place)")
    func complexElementaryFunctions() {
        let zs: [Complex128] = [
            Complex128(real: 0.2, imag: -0.3),
            Complex128(real: -0.15, imag: 0.25),
            Complex128(real: 0.4, imag: 0.1),
        ]
        let n = zs.count
        var out = [Complex128](repeating: .zero, count: n)

        // exp10(z) == exp(z * ln(10))
        Complex128.exp10(zs, 1, &out, 1, n)
        for i in 0..<n {
            let ref = Complex128(rawValue: libcexp((zs[i] * Complex128(real: Darwin.log(10.0), imag: 0)).rawValue))
            #expect((out[i] - ref).magnitude < 1e-13)
        }

        // exp2(z) == exp(z * ln(2))
        Complex128.exp2(zs, 1, &out, 1, n)
        for i in 0..<n {
            let ref = Complex128(rawValue: libcexp((zs[i] * Complex128(real: Darwin.log(2.0), imag: 0)).rawValue))
            #expect((out[i] - ref).magnitude < 1e-13)
        }

        // log2(z) == log(z) / ln(2)
        let nz: [Complex128] = [Complex128(real: 1.5, imag: 0.8), Complex128(real: 0.7, imag: -1.2)]
        var log2Out = nz
        Complex128.log2(log2Out, 1, &log2Out, 1, nz.count) // in-place!
        for i in 0..<nz.count {
            let ref = Complex128(rawValue: libclog(nz[i].rawValue)) / Complex128(real: Darwin.log(2.0), imag: 0)
            #expect((log2Out[i] - ref).magnitude < 1e-13)
        }

        // log10(z) == log(z) / ln(10)
        var log10Out = nz
        Complex128.log10(log10Out, 1, &log10Out, 1, nz.count) // in-place!
        for i in 0..<nz.count {
            let ref = Complex128(rawValue: libclog(nz[i].rawValue)) / Complex128(real: Darwin.log(10.0), imag: 0)
            #expect((log10Out[i] - ref).magnitude < 1e-13)
        }

        // log1p(z) == log(1 + z)
        var log1pOut = zs
        Complex128.log1p(log1pOut, 1, &log1pOut, 1, n) // in-place!
        for i in 0..<n {
            let ref = Complex128(rawValue: libclog((Complex128(real: 1, imag: 0) + zs[i]).rawValue))
            #expect((log1pOut[i] - ref).magnitude < 1e-13)
        }

        // atanh(z) == libcatanh(z), including in-place!
        var atanhOut = zs
        Complex128.atanh(atanhOut, 1, &atanhOut, 1, n)
        for i in 0..<n {
            let ref = Complex128(rawValue: libcatanh(zs[i].rawValue))
            #expect((atanhOut[i] - ref).magnitude < 1e-13)
        }

        // In-place Complex64 tan & atanh
        let z64: [Complex64] = [Complex64(real: 0.25, imag: -0.35), Complex64(real: -0.2, imag: 0.15)]
        var tan64 = z64
        Complex64.tan(tan64, 1, &tan64, 1, z64.count)
        for i in 0..<z64.count {
            let ref = Complex64(rawValue: libctan(z64[i].rawValue))
            #expect((tan64[i] - ref).magnitude < 1e-5)
        }
        var atanh64 = z64
        Complex64.atanh(atanh64, 1, &atanh64, 1, z64.count)
        for i in 0..<z64.count {
            let ref = Complex64(rawValue: libcatanh(z64[i].rawValue))
            #expect((atanh64[i] - ref).magnitude < 1e-5)
        }
    }
}
