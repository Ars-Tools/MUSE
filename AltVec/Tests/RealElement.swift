//
//  RealElement.swift
//  MUSE
//
//  Unit tests for generic RealElement operations on Float32 and Float64.
//

import Darwin
import Testing
import AltVec

@Suite("AltVec RealElement Tests")
struct RealElementTestCases {

    private static func verifyScalarArithmeticAndFMA<T: RealElement>(_: T.Type, tol: Float64) {
        let n = 33
        var ramp = [T](repeating: .zero, count: n)
        T.Ramp(initial: T(1.5), increment: T(0.25), result: &ramp, inc: 1, length: n)
        for i in 0..<n {
            #expect(abs(ramp[i].float64 - (1.5 + 0.25 * Float64(i))) <= tol)
        }

        // Strided Ramp
        let stride = 2
        var stridedRamp = [T](repeating: T(-99.0), count: n * stride)
        T.Ramp(initial: T(-2.0), increment: T(0.5), result: &stridedRamp, inc: stride, length: n)
        for i in 0..<n {
            #expect(abs(stridedRamp[i * stride].float64 - (-2.0 + 0.5 * Float64(i))) <= tol)
            #expect(stridedRamp[i * stride + 1] == T(-99.0))
        }

        // Move2D (submatrix 3 cols x 4 rows from srcStride 5 into dstStride 4)
        let src: [T] = (0..<20).map { T(Float64($0 + 1)) }
        var dst = [T](repeating: T(-1.0), count: 16)
        T.Move2D(columns: 3, rows: 4, source: src, srcStride: 5, destination: &dst, dstStride: 4)
        for r in 0..<4 {
            for c in 0..<3 {
                #expect(dst[r * 4 + c] == src[r * 5 + c])
            }
            #expect(dst[r * 4 + 3] == T(-1.0))
        }

        let x: [T] = (0..<n).map { T(Float64($0) * 0.5 + 1.0) }
        let y: [T] = (0..<n).map { T(Float64($0) * -0.25 + 3.0) }
        var out = [T](repeating: .zero, count: n)

        // Add(x, scalar)
        T.Add(x: x, inc: 1, scalar: T(2.5), z: &out, inc: 1, length: n)
        for i in 0..<n {
            #expect(abs(out[i].float64 - (x[i].float64 + 2.5)) <= tol)
        }

        // Sub(x, scalar) -> x - scalar
        T.Sub(x: x, inc: 1, scalar: T(2.5), z: &out, inc: 1, length: n)
        for i in 0..<n {
            #expect(abs(out[i].float64 - (x[i].float64 - 2.5)) <= tol)
        }

        // Sub(scalar, y) -> scalar - y
        T.Sub(scalar: T(10.0), y: y, inc: 1, z: &out, inc: 1, length: n)
        for i in 0..<n {
            #expect(abs(out[i].float64 - (10.0 - y[i].float64)) <= tol)
        }

        // Div(x, scalar) -> x / scalar
        T.Div(x: x, inc: 1, scalar: T(4.0), z: &out, inc: 1, length: n)
        for i in 0..<n {
            #expect(abs(out[i].float64 - (x[i].float64 / 4.0)) <= tol)
        }

        // Div(scalar, x) -> scalar / x
        T.Div(scalar: T(12.0), y: x, inc: 1, z: &out, inc: 1, length: n)
        for i in 0..<n {
            #expect(abs(out[i].float64 - (12.0 / x[i].float64)) <= tol * max(1.0, abs(12.0 / x[i].float64)))
        }

        // FMA(x, y, scalarZ) -> x * y + scalarZ
        T.FMA(x: x, inc: 1, y: y, inc: 1, scalarZ: T(1.25), w: &out, inc: 1, length: n)
        for i in 0..<n {
            let ref = Darwin.fma(x[i].float64, y[i].float64, 1.25)
            #expect(abs(out[i].float64 - ref) <= tol * max(1.0, abs(ref)))
        }

        // FMA(x, scalarY, z) -> x * scalarY + y
        T.FMA(x: x, inc: 1, scalarY: T(-1.5), z: y, inc: 1, w: &out, inc: 1, length: n)
        for i in 0..<n {
            let ref = Darwin.fma(x[i].float64, -1.5, y[i].float64)
            #expect(abs(out[i].float64 - ref) <= tol * max(1.0, abs(ref)))
        }

        // FMA(x, scalarY, scalarZ) -> x * scalarY + scalarZ
        T.FMA(x: x, inc: 1, scalarY: T(2.0), scalarZ: T(-3.5), w: &out, inc: 1, length: n)
        for i in 0..<n {
            let ref = Darwin.fma(x[i].float64, 2.0, -3.5)
            #expect(abs(out[i].float64 - ref) <= tol * max(1.0, abs(ref)))
        }
    }

    private static func verifyExtremaClipConvolveAndReductions<T: RealElement>(_: T.Type, tol: Float64) {
        let a: [T] = [-4.5, -1.25, 0.0, 2.75, 6.0, -0.5].map { T($0) }
        let b: [T] = [-2.0, -3.0, 1.5, 2.0, 8.0, -0.5].map { T($0) }
        let n = a.count
        var out = [T](repeating: .zero, count: n)

        T.Abs(x: a, inc: 1, y: &out, inc: 1, length: n)
        for i in 0..<n {
            #expect(out[i].float64 == abs(a[i].float64))
        }

        T.Nabs(x: a, inc: 1, y: &out, inc: 1, length: n)
        for i in 0..<n {
            #expect(out[i].float64 == -abs(a[i].float64))
        }

        T.Max(x: a, inc: 1, y: b, inc: 1, z: &out, inc: 1, length: n)
        for i in 0..<n {
            #expect(out[i].float64 == max(a[i].float64, b[i].float64))
        }

        T.Min(x: a, inc: 1, y: b, inc: 1, z: &out, inc: 1, length: n)
        for i in 0..<n {
            #expect(out[i].float64 == min(a[i].float64, b[i].float64))
        }

        T.Clip(x: a, inc: 1, low: T(-1.5), high: T(3.0), z: &out, inc: 1, length: n)
        for i in 0..<n {
            let expected = min(max(a[i].float64, -1.5), 3.0)
            #expect(out[i].float64 == expected)
        }

        // Reductions
        let sumExpected = a.reduce(0.0) { $0 + $1.float64 }
        let sumSqExpected = a.reduce(0.0) { $0 + $1.float64 * $1.float64 }
        #expect(abs(T.Sum(x: a, inc: 1, length: n).float64 - sumExpected) <= tol)
        #expect(abs(T.SumOfSquares(x: a, inc: 1, length: n).float64 - sumSqExpected) <= tol * sumSqExpected)
        #expect(T.MaxValue(x: a, inc: 1, length: n).float64 == 6.0)
        #expect(T.MinValue(x: a, inc: 1, length: n).float64 == -4.5)

        // Linear convolution via filterEnd + filterInc = -1:
        // signal = [1, 2, 3, 4, 5], filter = [2, -1, 0.5] (P = 3, N = 3)
        // y[n] = sum_{k=0}^{2} signal[n + 2 - k] * filter[k]
        // n=0: 3*2 + 2*(-1) + 1*0.5 = 4.5
        // n=1: 4*2 + 3*(-1) + 2*0.5 = 6.0
        // n=2: 5*2 + 4*(-1) + 3*0.5 = 7.5
        let sig: [T] = [1.0, 2.0, 3.0, 4.0, 5.0].map { T($0) }
        let flt: [T] = [2.0, -1.0, 0.5].map { T($0) }
        var convOut = [T](repeating: .zero, count: 3)
        flt.withUnsafeBufferPointer { fltBuf in
            let fltEnd = fltBuf.baseAddress!.advanced(by: fltBuf.count - 1)
            T.Convolve(signal: sig, inc: 1, filterEnd: fltEnd, filterInc: -1,
                       result: &convOut, inc: 1, resultLength: 3, filterLength: flt.count)
        }
        #expect(abs(convOut[0].float64 - 4.5) <= tol)
        #expect(abs(convOut[1].float64 - 6.0) <= tol)
        #expect(abs(convOut[2].float64 - 7.5) <= tol)
    }

    private static func verifyRealVForceOps<T: RealElement>(_: T.Type, tol: Float64) {
        let vals: [Float64] = [0.25, 0.75, 1.5, 2.25, 3.8, 9.0]
        let n = vals.count
        let x = vals.map { T($0) }
        let signedVals: [Float64] = [-2.9, -1.1, -0.2, 0.7, 1.9, 3.4]
        let sx = signedVals.map { T($0) }

        var out = [T](repeating: .zero, count: n)
        var sOut = [T](repeating: .zero, count: n)
        var cOut = [T](repeating: .zero, count: n)

        // Contiguous trunc, rec, rsqrt, sincos, pows, copysign
        T.trunc(sx, 1, &out, 1, n)
        for i in 0..<n {
            #expect(out[i].float64 == Darwin.trunc(sx[i].float64))
        }

        T.rec(x, 1, &out, 1, n)
        for i in 0..<n {
            #expect(abs(out[i].float64 - (1.0 / vals[i])) <= tol * max(1.0, 1.0 / vals[i]))
        }

        T.rsqrt(x, 1, &out, 1, n)
        for i in 0..<n {
            let ref = 1.0 / Darwin.sqrt(vals[i])
            #expect(abs(out[i].float64 - ref) <= tol * max(1.0, ref))
        }

        T.sincos(sx, 1, &sOut, 1, &cOut, 1, n)
        for i in 0..<n {
            #expect(abs(sOut[i].float64 - Darwin.sin(signedVals[i])) <= tol)
            #expect(abs(cOut[i].float64 - Darwin.cos(signedVals[i])) <= tol)
        }

        T.pows(x, 1, T(1.5), &out, 1, n)
        for i in 0..<n {
            let ref = Darwin.pow(vals[i], 1.5)
            #expect(abs(out[i].float64 - ref) <= tol * max(1.0, ref))
        }

        T.copysign(x, 1, sx, 1, &out, 1, n)
        for i in 0..<n {
            #expect(out[i].float64 == Darwin.copysign(x[i].float64, sx[i].float64))
        }

        // Strided sincos & pows & rec verification (IA = 2, IS = 3, IC = 2)
        var xStrided = [T](repeating: T(-77.0), count: n * 2)
        for i in 0..<n { xStrided[i * 2] = x[i] }
        var sStrided = [T](repeating: T(99.0), count: n * 3)
        var cStrided = [T](repeating: T(88.0), count: n * 2)

        T.sincos(xStrided, 2, &sStrided, 3, &cStrided, 2, n)
        for i in 0..<n {
            #expect(abs(sStrided[i * 3].float64 - Darwin.sin(vals[i])) <= tol)
            #expect(sStrided[i * 3 + 1] == T(99.0))
            #expect(abs(cStrided[i * 2].float64 - Darwin.cos(vals[i])) <= tol)
            #expect(cStrided[i * 2 + 1] == T(88.0))
        }

        T.pows(xStrided, 2, T(2.0), &cStrided, 2, n)
        for i in 0..<n {
            #expect(abs(cStrided[i * 2].float64 - (vals[i] * vals[i])) <= tol * max(1.0, vals[i] * vals[i]))
            #expect(cStrided[i * 2 + 1] == T(88.0))
        }
    }

    @Test("Float32 RealElement full suite")
    func float32RealElement() {
        Self.verifyScalarArithmeticAndFMA(Float32.self, tol: 1e-5)
        Self.verifyExtremaClipConvolveAndReductions(Float32.self, tol: 1e-5)
        Self.verifyRealVForceOps(Float32.self, tol: 1e-5)
    }

    @Test("Float64 RealElement full suite")
    func float64RealElement() {
        Self.verifyScalarArithmeticAndFMA(Float64.self, tol: 1e-13)
        Self.verifyExtremaClipConvolveAndReductions(Float64.self, tol: 1e-13)
        Self.verifyRealVForceOps(Float64.self, tol: 1e-13)
    }
}
