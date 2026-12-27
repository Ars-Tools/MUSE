//
//  TypeCast.swift
//  MUSE
//
//  Unit tests for Complex64 <-> Complex128 contiguous and strided vector conversions.
//

import Testing
import Numerics
import AltVec

@Suite("AltVec TypeCast Tests")
struct TypeCastTestCases {

    @Test("Contiguous (inc == 1) Complex128 <-> Complex64 conversion")
    func contiguousComplexConversion() {
        let count = 257
        let src128: [Complex128] = (0..<count).map { i in
            let fi = Float64(i)
            return Complex128(real: fi * 0.125 - 16.0, imag: -fi * 0.25 + 8.5)
        }

        var mid64 = [Complex64](repeating: .zero, count: count)
        Complex64.Copy(x: src128, inc: 1, y: &mid64, inc: 1, length: count)

        for i in 0..<count {
            #expect(abs(Float64(mid64[i].real) - src128[i].real) <= 1e-6 * max(1.0, abs(src128[i].real)))
            #expect(abs(Float64(mid64[i].imag) - src128[i].imag) <= 1e-6 * max(1.0, abs(src128[i].imag)))
        }

        var roundtrip128 = [Complex128](repeating: .zero, count: count)
        Complex128.Copy(x: mid64, inc: 1, y: &roundtrip128, inc: 1, length: count)

        for i in 0..<count {
            #expect(roundtrip128[i].real == Float64(mid64[i].real))
            #expect(roundtrip128[i].imag == Float64(mid64[i].imag))
        }
    }

    @Test("Strided (inc > 1) Complex128 <-> Complex64 conversion preserves untouched lanes")
    func stridedComplexConversion() {
        let length = 64
        let incx = 2
        let incy = 3
        let sentinel64 = Complex64(real: -999.5, imag: 777.25)
        let sentinel128 = Complex128(real: -555.125, imag: 333.75)

        var src128 = [Complex128](repeating: sentinel128, count: length * incx)
        for k in 0..<length {
            src128[k * incx] = Complex128(real: Float64(k) * 0.5 + 1.25, imag: -Float64(k) * 0.75 - 0.5)
        }

        var dst64 = [Complex64](repeating: sentinel64, count: length * incy)
        Complex128.Copy(x: src128, inc: incx, y: &dst64, inc: incy, length: length)

        for idx in 0..<dst64.count {
            if idx % incy == 0 {
                let k = idx / incy
                #expect(dst64[idx].real == Float32(src128[k * incx].real))
                #expect(dst64[idx].imag == Float32(src128[k * incx].imag))
            } else {
                #expect(dst64[idx] == sentinel64)
            }
        }

        var dst128 = [Complex128](repeating: sentinel128, count: length * incx)
        Complex64.Copy(x: dst64, inc: incy, y: &dst128, inc: incx, length: length)

        for idx in 0..<dst128.count {
            if idx % incx == 0 {
                let k = idx / incx
                #expect(dst128[idx].real == Float64(dst64[k * incy].real))
                #expect(dst128[idx].imag == Float64(dst64[k * incy].imag))
            } else {
                #expect(dst128[idx] == sentinel128)
            }
        }

        // Zero-length safety
        Complex64.Copy(x: src128, inc: 1, y: &dst64, inc: 1, length: 0)
    }
}
