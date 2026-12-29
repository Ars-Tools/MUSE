//
//  Radical+.swift
//  MUSE
//
import Darwin
import Testing
@testable import Numerics

@Suite("MUSE.Numerics Radical Tests")
struct RadicalTestCases {

    @Test("Prime factorization of 0, ±1, musical ratios, and 64-bit semiprimes")
    func primeFactorizationAndZeroHeapUnits() {
        let z: Radical128 = 0
        let posOne: Radical128 = 1
        let negOne: Radical128 = -1
        #expect(z.signum == 0 && z.factors.isEmpty && z.isZero && z.isRational)
        #expect(posOne.signum == 1 && posOne.factors.isEmpty && posOne.isOne && posOne.isRational)
        #expect(negOne.signum == -1 && negOne.factors.isEmpty && negOne.isRational)
        #expect(Float64(z) == 0.0 && Float64(posOne) == 1.0 && Float64(negOne) == -1.0)

        // Pythagorean comma: 3^12 / 2^19 = 531441 / 524288
        let comma = Radical128(Rational128(numerator: 531_441, denominator: 524_288))
        #expect(comma.factors.count == 2)
        #expect(comma.factors[0].prime == 2 && comma.factors[0].exponent == Rational128(numerator: -19, denominator: 1))
        #expect(comma.factors[1].prime == 3 && comma.factors[1].exponent == Rational128(numerator: 12, denominator: 1))
        #expect(comma.exactRational() == Rational128(numerator: 531_441, denominator: 524_288))

        // Large 64-bit semiprime: 1_000_000_007 * 1_000_000_009 = 1_000_000_016_000_000_063
        let p1: UInt64 = 1_000_000_007
        let p2: UInt64 = 1_000_000_009
        let semi = Radical128(p1 * p2)
        #expect(semi.factors.count == 2)
        #expect(semi.factors[0].prime == p1 && semi.factors[0].exponent == 1)
        #expect(semi.factors[1].prime == p2 && semi.factors[1].exponent == 1)
    }

    @Test("Exact radical algebra: √12 / √27 == 2/3 and (5^(1/4))^4 == 5")
    func exactRadicalCancellationAndMeantonePower() {
        let half = Rational128(numerator: 1, denominator: 2)
        let lhs = Radical128(12).pow(half) / Radical128(27).pow(half)
        let rhs = Radical128(Rational128(numerator: 2, denominator: 3))
        #expect(lhs == rhs)
        #expect(lhs.isRational)
        #expect(lhs.exactRational() == Rational128(numerator: 2, denominator: 3))
        #expect(Float64(lhs) == 2.0 / 3.0)

        // Quarter-comma meantone generator: (5^(1/4))^4 == 5 exactly with zero drift
        let meantoneFifth4 = Rational128(numerator: 5, denominator: 1)
            .pow(Rational128(numerator: 1, denominator: 4))
            .pow(4)
        #expect(meantoneFifth4 == Radical128(5))
        #expect(meantoneFifth4.isRational)
        #expect(meantoneFifth4.exactRational() == Rational128(numerator: 5, denominator: 1))

        // Irrational √2 returns nil from exactRational()
        let sqrt2 = Radical128.squareRoot(Rational128(2))
        #expect(!sqrt2.isRational)
        #expect(sqrt2.exactRational() == nil)
        #expect(abs(Float64(sqrt2) - 2.0.squareRoot()) <= Float64.ulpOfOne)

        // Odd root of negative rational: (-8 / 27)^(1/3) == -2/3
        let cbrtNeg = Radical128(base: Rational128(numerator: -8, denominator: 27),
                                 exponent: Rational128(numerator: 1, denominator: 3))
        #expect(cbrtNeg == Radical128(Rational128(numerator: -2, denominator: 3)))
        #expect(cbrtNeg.exactRational() == Rational128(numerator: -2, denominator: 3))
    }

    @Test("Spherical harmonic normalization N_l^m via Legendre factorial(80) without integer overflow")
    func sphericalHarmonicFactorialNormalization() {
        // N_l^m (algebraic part without 1/√π) = sqrt( ((2l + 1) / 4) * (l - m)! / (l + m)! )
        // 1) l = 40, m = 38 -> (l - m)! = 2!, (l + m)! = 78! (~1.13e115 >> Int128.max)
        let l = 40
        let m = 38
        let half = Rational128(numerator: 1, denominator: 2)
        let radN40_38 = (
            Radical128(Rational128(numerator: Int64(2 * l + 1), denominator: 4))
            * Radical128.factorial(l - m)
            / Radical128.factorial(l + m)
        ).pow(half)

        // Exact IEEE Float64 product reference (78! ≈ 1.13e115 < Double.greatestFiniteMagnitude):
        var prod40_38 = Float64(2 * l + 1) / 4.0
        for k in (l - m + 1)...(l + m) {
            prod40_38 /= Float64(k)
        }
        let ref40_38 = prod40_38.squareRoot()
        let val40_38 = Float64(radN40_38)
        #expect(val40_38.isNormal)
        #expect(abs(val40_38 - ref40_38) / ref40_38 < 1e-15)

        // 2) Sectorial l = 40, m = 40 using factorial(80):
        //    80! / 78! == 80 * 79, and N_40^40 = sqrt(81 / (4 * 80!))
        let radFact80 = Radical128.factorial(80)
        let ratio80_78 = radFact80 / Radical128.factorial(78)
        #expect(ratio80_78.exactRational() == Rational128(numerator: 80 * 79, denominator: 1))

        let radN40_40 = (
            Radical128(Rational128(numerator: 81, denominator: 4))
            * Radical128.factorial(0)
            / radFact80
        ).pow(half)
        var prod80 = 81.0 / 4.0
        for k in 1...80 {
            prod80 /= Float64(k)
        }
        let ref40_40 = prod80.squareRoot()
        let val40_40 = Float64(radN40_40)
        #expect(abs(val40_40 - ref40_40) / ref40_40 < 1e-15)
    }

    @Test("Comparable & Hashable on ultra-close commas (schisma, kleisma, Mercator, and <1e-13 limb fallback)")
    func ultraCloseComparableAndOctaveNormalization() {
        let one: Radical128 = 1

        // Kirnberger schisma: 32805 / 32768 = 3^8 * 5 / 2^15 ≈ 1.00112915 (+1.9537 cents)
        let schisma = Radical128(Rational128(numerator: 32_805, denominator: 32_768))
        #expect(schisma > one)
        #expect(schisma.inverse < one)

        // Semicomma / Kleisma: 15625 / 15552 = 5^6 / (2^6 * 3^5) ≈ 1.0046939 (+8.107 cents)
        let kleisma = Radical128(Rational128(numerator: 15_625, denominator: 15_552))
        #expect(kleisma > one)
        #expect(schisma < kleisma)

        // Mercator's comma: 3^53 / 2^84 (exceeds 64-bit integer range!)
        let mercator = Radical128(3).pow(53) / Radical128(2).pow(84)
        #expect(mercator > one)
        #expect(mercator.exactRational(as: Rational128.self) == nil) // > Int64.max
        #expect(mercator.exactRational(as: Rational256.self) != nil) // fits Int128!

        // Ultra-close ratio with |log2(lhs/rhs)| ≈ 1.44e-14 < 1e-11 triggering exact multi-limb integer fallback!
        let a = Radical128(100_000_000_000_001 as UInt64)
        let b = Radical128(100_000_000_000_000 as UInt64)
        #expect(abs((a / b).log2Magnitude) < 1e-13)
        #expect(a > b)
        #expect(b < a)
        #expect(-a < -b)

        // Octave normalization into [1, 2) and Set/Dictionary canonical hashing
        let twelfthFifth = Radical128(3).pow(12)
        let (pc, oct) = twelfthFifth.octaveNormalized()
        #expect(oct == 19)
        #expect(pc == Radical128(Rational128(numerator: 531_441, denominator: 524_288)))
        #expect(pc >= one && pc < Radical128(2))

        let set = Set([
            Radical128(base: Rational128(numerator: 4, denominator: 9), exponent: Rational128(numerator: 1, denominator: 2)),
            Radical128(Rational128(numerator: 2, denominator: 3)),
            Radical128(Rational128(numerator: 6, denominator: 9))
        ])
        #expect(set.count == 1)
    }
}
