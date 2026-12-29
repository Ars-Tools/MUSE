//
//  Radical+Arithmetic.swift
//  MUSE
//
import Darwin

// MARK: - Multiplicative Group, Negation, Exponentiation & Octave Operations

extension RadicalNumber {
    @inlinable
    public static prefix func - (_ value: Self) -> Self {
        value.signum == 0 ? .zero : Self(canonicalSignum: -value.signum, canonicalFactors: value.factors)
    }

    public static func * (lhs: Self, rhs: Self) -> Self {
        if lhs.signum == 0 || rhs.signum == 0 {
            return .zero
        }
        let outSign = lhs.signum * rhs.signum
        let merged = mergeRadicalFactors(lhs.factors, rhs.factors, subtractRhs: false)
        return Self(canonicalSignum: outSign, canonicalFactors: merged)
    }

    public static func / (lhs: Self, rhs: Self) -> Self {
        precondition(rhs.signum != 0, "Division by zero in Radical")
        if lhs.signum == 0 {
            return .zero
        }
        let outSign = lhs.signum * rhs.signum
        let merged = mergeRadicalFactors(lhs.factors, rhs.factors, subtractRhs: true)
        return Self(canonicalSignum: outSign, canonicalFactors: merged)
    }

    @inlinable
    public static func *= (lhs: inout Self, rhs: Self) {
        lhs = lhs * rhs
    }

    @inlinable
    public static func /= (lhs: inout Self, rhs: Self) {
        lhs = lhs / rhs
    }

    /// Exact rational exponentiation `self^{exponent}` (`q_i -> q_i * exponent`).
    public func pow(_ exponent: Exponent) -> Self {
        precondition(exponent.isFinite, "Radical.pow requires finite exponent")
        guard let canonExp = canonicalizeRadicalExponent(exponent) else {
            return .one
        }
        if signum == 0 {
            precondition(canonExp.numerator > .zero, "Zero Radical cannot be raised to a negative exponent")
            return .zero
        }
        let outSign: Int8
        if signum < 0 {
            precondition(canonExp.denominator % 2 != .zero,
                         "Negative Radical requires an exponent with odd reduced denominator")
            outSign = (canonExp.numerator % 2 != .zero) ? -1 : 1
        } else {
            outSign = 1
        }
        if factors.isEmpty {
            return Self(canonicalSignum: outSign, canonicalFactors: [])
        }
        var scaled = Array<(prime: Base, exponent: Exponent)>()
        scaled.reserveCapacity(factors.count)
        for (prime, exp) in factors {
            if let nextExp = canonicalizeRadicalExponent(exp * canonExp) {
                scaled.append((prime, nextExp))
            }
        }
        return Self(canonicalSignum: outSign, canonicalFactors: scaled)
    }

    /// Exact integer exponentiation `self^{exponent}`.
    @_disfavoredOverload
    @inlinable
    public func pow<I: BinaryInteger>(_ exponent: I) -> Self {
        if exponent == .zero {
            return .one
        }
        guard let typed = Exponent.IntegerLiteralType(exactly: exponent) else {
            preconditionFailure("Integer exponent \(exponent) exceeds Radical.Exponent capacity")
        }
        return pow(Exponent(numerator: typed, denominator: 1))
    }

    /// Multiplies `self` by `2^{delta}` in $O(k)$ without prime factorization (e.g. octave / equal-temperament shifts).
    public func shiftedTwoPower(_ delta: Exponent) -> Self {
        precondition(delta.isFinite, "shiftedTwoPower requires finite delta")
        if signum == 0 {
            return .zero
        }
        guard let canonDelta = canonicalizeRadicalExponent(delta) else {
            return self
        }
        var out = Array<(prime: Base, exponent: Exponent)>()
        if let first = factors.first, first.prime == 2 {
            if let sumTwo = canonicalizeRadicalExponent(first.exponent + canonDelta) {
                out.reserveCapacity(factors.count)
                out.append((2, sumTwo))
                out.append(contentsOf: factors.dropFirst())
            } else {
                out.reserveCapacity(factors.count - 1)
                out.append(contentsOf: factors.dropFirst())
            }
        } else {
            out.reserveCapacity(factors.count + 1)
            out.append((2, canonDelta))
            out.append(contentsOf: factors)
        }
        return Self(canonicalSignum: signum, canonicalFactors: out)
    }

    /// Reduces a strictly positive `Radical` into `[1, 2)` pitch-class equivalence:
    /// `self == normalized * 2^{octave}` with exact `1 <= normalized < 2`.
    public func octaveNormalized() -> (normalized: Self, octave: Int) {
        precondition(signum > 0, "octaveNormalized requires a strictly positive Radical")
        if factors.isEmpty {
            return (self, 0)
        }
        var oct = Int(Darwin.floor(log2Magnitude))
        var cand = shiftedTwoPower(Exponent(numerator: .init(-oct), denominator: 1))
        let one = Self.one
        let two = Self(2)
        while cand < one {
            oct -= 1
            cand = shiftedTwoPower(Exponent(numerator: .init(-oct), denominator: 1))
        }
        while cand >= two {
            oct += 1
            cand = shiftedTwoPower(Exponent(numerator: .init(-oct), denominator: 1))
        }
        return (cand, oct)
    }
}

@usableFromInline
func mergeRadicalFactors<Base: UnsignedInteger, Exponent: RationalNumber>(
    _ lhs: Array<(prime: Base, exponent: Exponent)>,
    _ rhs: Array<(prime: Base, exponent: Exponent)>,
    subtractRhs: Bool
) -> Array<(prime: Base, exponent: Exponent)> where Exponent.IntegerLiteralType: SignedInteger {
    var out = Array<(prime: Base, exponent: Exponent)>()
    out.reserveCapacity(lhs.count + rhs.count)
    var i = 0
    var j = 0
    while i < lhs.count && j < rhs.count {
        let lp = lhs[i].prime
        let rp = rhs[j].prime
        if lp < rp {
            out.append(lhs[i])
            i += 1
        } else if rp < lp {
            let re = rhs[j].exponent
            let adjusted = subtractRhs
                ? Exponent(numerator: -re.numerator, denominator: re.denominator)
                : re
            out.append((rp, adjusted))
            j += 1
        } else {
            let combined = subtractRhs
                ? (lhs[i].exponent - rhs[j].exponent)
                : (lhs[i].exponent + rhs[j].exponent)
            if let canon = canonicalizeRadicalExponent(combined) {
                out.append((lp, canon))
            }
            i += 1
            j += 1
        }
    }
    while i < lhs.count {
        out.append(lhs[i])
        i += 1
    }
    while j < rhs.count {
        let re = rhs[j].exponent
        let adjusted = subtractRhs
            ? Exponent(numerator: -re.numerator, denominator: re.denominator)
            : re
        out.append((rhs[j].prime, adjusted))
        j += 1
    }
    return out
}
