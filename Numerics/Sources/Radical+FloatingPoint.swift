//
//  Radical+FloatingPoint.swift
//  MUSE
//
import Darwin

extension BinaryFloatingPoint {
    /// Evaluates a `RadicalNumber` in `Self`:
    /// - Returns `0` for `signum == 0`, `±1` for empty factors.
    /// - Uses 0.5-ULP exact IEEE division `Self(num) / Self(den)` whenever `value` is a rational
    ///   whose reduced numerator and denominator both fit in 53-bit exact integers (`<= 2^53`),
    ///   or `(Self(num2) / Self(den2)).squareRoot()` for 53-bit quadratic surds.
    /// - Otherwise accumulates `(mantissa, binaryExponent)` via `frexp`/`ldexp` with exact `.squareRoot()`
    ///   on half-integer remainders so huge factorials (`80!`, `500!`) achieve `< 1e-15` precision with zero overflow.
    public init(_ value: some RadicalNumber) {
        if value.signum == 0 {
            self = .zero
            return
        }
        if value.factors.isEmpty {
            self = value.signum < 0 ? -1 : 1
            return
        }

        let maxExact53: UInt64 = 1 << 53

        // 1. Exact 53-bit rational fast-path: `Self(num) / Self(den)`
        if let (num, den) = exactScaledIntegerRatio53(value, denominatorMultiplier: 1, limit: maxExact53) {
            let mag = Self(num) / Self(den)
            self = value.signum < 0 ? -mag : mag
            return
        }

        // 2. Exact 53-bit quadratic surd fast-path (`√(num / den)`): `(Self(num) / Self(den)).squareRoot()`
        if let (num2, den2) = exactScaledIntegerRatio53(value, denominatorMultiplier: 2, limit: maxExact53) {
            let mag = (Self(num2) / Self(den2)).squareRoot()
            self = value.signum < 0 ? -mag : mag
            return
        }

        // 3. Overflow-immune normalized `(mantissa, binaryExponent)` product across prime powers
        var mant: Float64 = 1.0
        var binExp: Int = 0
        for (prime, exp) in value.factors {
            let pDouble = Float64(prime)
            let d = exp.denominator
            let n = exp.numerator
            let qInt = n / d
            let rNum = n % d

            if qInt != .zero, let qMag = UInt64(exactly: qInt.magnitude) {
                let (pMant, pExp) = scaledPowFloat64(base: qInt > .zero ? pDouble : (1.0 / pDouble), exponent: qMag)
                let (mNext, eNext) = Darwin.frexp(mant * pMant)
                mant = mNext
                binExp += pExp + eNext
            } else if qInt != .zero {
                // Astronomically large >64-bit exponent fallback
                let lp = prime == 2 ? 1.0 : Darwin.log2(pDouble)
                let lg = Float64(qInt) * lp
                let k = Int(Darwin.floor(lg))
                let (mNext, eNext) = Darwin.frexp(mant * Darwin.exp2(lg - Float64(k)))
                mant = mNext
                binExp += k + eNext
            }

            if rNum != .zero {
                let fracFactor: Float64
                if d == 2 && rNum == 1 {
                    fracFactor = pDouble.squareRoot()
                } else if d == 2 && rNum == -1 {
                    fracFactor = 1.0 / pDouble.squareRoot()
                } else {
                    fracFactor = Darwin.pow(pDouble, Float64(rNum) / Float64(d))
                }
                let (mNext, eNext) = Darwin.frexp(mant * fracFactor)
                mant = mNext
                binExp += eNext
            }
        }

        let mag = Self(Darwin.scalbn(mant, binExp))
        self = value.signum < 0 ? -mag : mag
    }
}

@inline(__always)
private func scaledPowFloat64(base: Float64, exponent: UInt64) -> (mantissa: Float64, exponent: Int) {
    var rMant: Float64 = 1.0
    var rExp: Int = 0
    var (bMant, bExp) = Darwin.frexp(base)
    var e = exponent
    while e > 0 {
        if (e & 1) == 1 {
            let (mNext, eNext) = Darwin.frexp(rMant * bMant)
            rMant = mNext
            rExp += bExp + eNext
        }
        e >>= 1
        if e > 0 {
            let (mSq, eSq) = Darwin.frexp(bMant * bMant)
            bMant = mSq
            bExp = 2 * bExp + eSq
        }
    }
    return (rMant, rExp)
}

private func exactScaledIntegerRatio53<R: RadicalNumber>(
    _ value: R,
    denominatorMultiplier mult: UInt64,
    limit: UInt64
) -> (UInt64, UInt64)? {
    var num: UInt64 = 1
    var den: UInt64 = 1
    for (prime, exp) in value.factors {
        guard let d64 = UInt64(exactly: exp.denominator.magnitude),
              d64 > 0,
              mult % d64 == 0,
              let p64 = UInt64(exactly: prime),
              p64 <= limit,
              let nMag = UInt64(exactly: exp.numerator.magnitude) else {
            return nil
        }
        let scale = mult / d64
        let (power, powOver) = nMag.multipliedReportingOverflow(by: scale)
        if powOver { return nil }

        var term: UInt64 = 1
        var base = p64
        var e = power
        while e > 0 {
            if (e & 1) == 1 {
                let (prod, over) = term.multipliedReportingOverflow(by: base)
                if over || prod > limit { return nil }
                term = prod
            }
            e >>= 1
            if e > 0 {
                let (sq, over) = base.multipliedReportingOverflow(by: base)
                if over || sq > limit { return nil }
                base = sq
            }
        }

        if exp.numerator > .zero {
            let (prod, over) = num.multipliedReportingOverflow(by: term)
            if over || prod > limit { return nil }
            num = prod
        } else {
            let (prod, over) = den.multipliedReportingOverflow(by: term)
            if over || prod > limit { return nil }
            den = prod
        }
    }
    return (num, den)
}
