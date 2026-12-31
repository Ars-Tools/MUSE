//
//  AuditRegressionTests.swift
//  MUSE
//
import Testing
@testable import Numerics

@Suite("Numerics Audit Regressions")
struct NumericsAuditRegressionTests {
    private func genericDiv<Z: ComplexNumber>(_ lhs: Z, _ rhs: Z) -> Z where Z.FloatLiteralType: BinaryFloatingPoint {
        lhs / rhs
    }

    @Test("Generic ComplexNumber./ imaginary sign and Smith overflow scaling")
    func genericComplexDivision() {
        // (3 + 4i) / (1 + 2i) = (11 - 2i) / 5 = 2.2 - 0.4i
        let a = Complex128(real: 3.0, imag: 4.0)
        let b = Complex128(real: 1.0, imag: 2.0)
        let q = genericDiv(a, b)
        #expect(abs(q.real - 2.2) < 1e-15)
        #expect(abs(q.imag - (-0.4)) < 1e-15)

        // Extreme exponent where c^2 + d^2 would overflow IEEE-754 Double (> 1.79e308)
        let bigA = Complex128(real: 7e250, imag: -4e250)
        let bigB = Complex128(real: 3e250, imag: 4e250)
        let bigQ = genericDiv(bigA, bigB)
        #expect(abs(bigQ.real - 0.2) < 1e-14)
        #expect(abs(bigQ.imag - (-1.6)) < 1e-14)
    }

    @Test("Rational IEEE-754 infinity/NaN/zero/floatLiteral, infinity addition, negative-denominator rounding, and signed min abs")
    func rationalAndIntegerEdgeCases() {
        let posInf = Rational<Int>(Double.infinity)
        let negInf = Rational<Int>(-Double.infinity)
        let nanVal = Rational<Int>(Double.nan)
        #expect(posInf.factor == (1, 0))
        #expect(negInf.factor == (-1, 0))
        #expect(nanVal.isNaN)

        // Infinity arithmetic: (+inf) + (+inf) == +inf, (-inf) + (-inf) == -inf, (+inf) + (-inf) == NaN
        #expect((posInf + posInf) == posInf)
        #expect((negInf + negInf) == negInf)
        #expect((posInf + negInf).isNaN)
        #expect((posInf - negInf) == posInf)
        #expect((posInf - posInf).isNaN)

        // floatLiteral 0.0 and large exponent (> 2^63)
        let zeroLit: Rational64 = 0.0
        #expect(zeroLit == Rational64(numerator: 0, denominator: 1))
        let hugeLit: Rational64 = 1.0e30
        #expect(hugeLit == Rational64(numerator: 1, denominator: 0))
        let tinyLit: Rational64 = 1.0e-30
        #expect(tinyLit == Rational64(numerator: 0, denominator: 1))

        // Unnormalized negative denominator roundingIfNeeded fast-path
        let unnorm = Rational(numerator: -3, denominator: -4)
        #expect(unnorm.rounding(denominator: 4, toward: .nearest) == Rational(numerator: 3, denominator: 4))
        #expect(unnorm.rounding(denominator: 2, toward: .positive) == Rational(numerator: 1, denominator: 1))

        // Numerics.abs on signed .min clamps safely without trapping
        #expect(Numerics.abs(Int8.min) == Int8.max)
        #expect(Numerics.abs(Int8(-42)) == 42)
    }
}
