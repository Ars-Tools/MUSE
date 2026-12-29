//
//  Radical.swift
//  MUSE
//
import Darwin

/// Exact signed/zero prime-rational-power number: `0` or `± ∏_i p_i^{q_i}`
/// where `p_i` are strictly ascending primes (`2 < 3 < 5 < ...`) and `q_i` are
/// non-zero canonically reduced rational exponents (`denominator > 0`, `gcd(|numerator|, denominator) == 1`).
public protocol RadicalNumber<Base, Exponent>: Comparable, Hashable, CustomStringConvertible, ExpressibleByIntegerLiteral, Sendable, Copyable {
    associatedtype Base: UnsignedInteger & FixedWidthInteger & Sendable & Copyable
    associatedtype Exponent: RationalNumber where Exponent.IntegerLiteralType: SignedInteger
    /// `-1` for negative values, `0` for zero, `+1` for positive values.
    var signum: Int8 { get }
    /// Canonical strictly-ascending prime factors with non-zero reduced exponents (empty for `0`, `1`, `-1`).
    var factors: Array<(prime: Base, exponent: Exponent)> { get }
    /// Internal/validated initializer taking already-canonicalized `signum` and `factors`.
    init(canonicalSignum: Int8, canonicalFactors: Array<(prime: Base, exponent: Exponent)>)
    /// Exact factorization initializer from any binary integer.
    init(_ integer: some BinaryInteger)
}

// MARK: - Canonical Exponent Helper

@usableFromInline
func canonicalizeRadicalExponent<E: RationalNumber>(_ q: E) -> E? where E.IntegerLiteralType: SignedInteger {
    precondition(q.isFinite, "Radical exponent must be finite (denominator != 0)")
    if q.numerator == .zero {
        return nil
    }
    let neg = (q.numerator < .zero) != (q.denominator < .zero)
    let nMag = q.numerator.magnitude
    let dMag = q.denominator.magnitude
    let g = gcd(nMag, dMag)
    let redNMag = nMag / g
    let redDMag = dMag / g
    guard let den = E.IntegerLiteralType(exactly: redDMag) else {
        preconditionFailure("Reduced radical exponent denominator exceeds signed integer range")
    }
    let num: E.IntegerLiteralType
    if neg {
        if let pos = E.IntegerLiteralType(exactly: redNMag) {
            num = -pos
        } else if let u128 = UInt128(exactly: redNMag),
                  u128 == (UInt128(1) << 127),
                  let minVal = E.IntegerLiteralType(exactly: Int128.min) {
            num = minVal
        } else if let u128 = UInt128(exactly: redNMag),
                  u128 <= UInt128(Int128.max),
                  let negVal = E.IntegerLiteralType(exactly: -Int128(u128)) {
            num = negVal
        } else {
            preconditionFailure("Reduced radical exponent numerator exceeds signed integer range")
        }
    } else {
        guard let pos = E.IntegerLiteralType(exactly: redNMag) else {
            preconditionFailure("Reduced radical exponent numerator exceeds signed integer range")
        }
        num = pos
    }
    return E(numerator: num, denominator: den)
}

// MARK: - Foundations & Exact Queries

extension RadicalNumber {
    @inlinable
    public static var zero: Self {
        Self(canonicalSignum: 0, canonicalFactors: [])
    }

    @inlinable
    public static var one: Self {
        Self(canonicalSignum: 1, canonicalFactors: [])
    }

    @inlinable
    public init(integerLiteral value: Int) {
        self.init(value)
    }

    @inlinable
    public var isZero: Bool {
        signum == 0
    }

    @inlinable
    public var isOne: Bool {
        signum == 1 && factors.isEmpty
    }

    /// `true` iff `self` represents an exact rational number (`0` or all prime exponents are integers).
    @inlinable
    public var isRational: Bool {
        signum == 0 || factors.allSatisfy { $0.exponent.denominator == 1 }
    }

    @inlinable
    public var magnitude: Self {
        signum == 0 ? .zero : Self(canonicalSignum: 1, canonicalFactors: factors)
    }

    @inlinable
    public var inverse: Self {
        precondition(signum != 0, "Zero Radical has no multiplicative inverse")
        if factors.isEmpty {
            return self
        }
        let inverted = factors.map { (prime: $0.prime, exponent: Exponent(numerator: -$0.exponent.numerator, denominator: $0.exponent.denominator)) }
        return Self(canonicalSignum: signum, canonicalFactors: inverted)
    }

    /// Exact base-2 logarithm of `|self|` (`∑_i Float64(q_i) * log2(Float64(p_i))`, or `-infinity` for `0`).
    @inlinable
    public var log2Magnitude: Float64 {
        if signum == 0 {
            return -.infinity
        }
        var acc = 0.0
        for (prime, exponent) in factors {
            let q = Float64(exponent)
            let lp = prime == 2 ? 1.0 : Darwin.log2(Float64(prime))
            acc = Darwin.fma(q, lp, acc)
        }
        return acc
    }

    /// Converts `self` to an exact `R: RationalNumber` using checked overflow arithmetic,
    /// returning `nil` if `self` is irrational or its reduced numerator/denominator overflows `R.IntegerLiteralType`.
    public func exactRational<R: RationalNumber>(as _: R.Type) -> R? {
        if signum == 0 {
            return R(numerator: .zero, denominator: 1)
        }
        var num: UInt128 = 1
        var den: UInt128 = 1
        for (prime, exp) in factors {
            guard exp.denominator == 1,
                  let p128 = UInt128(exactly: prime),
                  let eMag = UInt128(exactly: exp.numerator.magnitude) else {
                return nil
            }
            guard let pPow = checkedPowUInt128(p128, eMag) else {
                return nil
            }
            if exp.numerator > .zero {
                let (prod, over) = num.multipliedReportingOverflow(by: pPow)
                if over { return nil }
                num = prod
            } else {
                let (prod, over) = den.multipliedReportingOverflow(by: pPow)
                if over { return nil }
                den = prod
            }
        }
        guard let dTyped = R.IntegerLiteralType(exactly: den) else {
            return nil
        }
        if signum > 0 {
            guard let nTyped = R.IntegerLiteralType(exactly: num) else { return nil }
            return R(numerator: nTyped, denominator: dTyped)
        } else {
            if num == (UInt128(1) << 127), let minTyped = R.IntegerLiteralType(exactly: Int128.min) {
                return R(numerator: minTyped, denominator: dTyped)
            } else if num <= UInt128(Int128.max), let negTyped = R.IntegerLiteralType(exactly: -Int128(num)) {
                return R(numerator: negTyped, denominator: dTyped)
            }
            return nil
        }
    }

    /// Convenience overload returning `Exponent?` when `self` is rational and fits `Exponent`.
    @inlinable
    public func exactRational() -> Exponent? {
        exactRational(as: Exponent.self)
    }
}

@usableFromInline
func checkedPowUInt128(_ base: UInt128, _ exponent: UInt128) -> UInt128? {
    if exponent == 0 { return 1 }
    if base <= 1 { return base }
    var result: UInt128 = 1
    var cur = base
    var e = exponent
    while e > 0 {
        if (e & 1) == 1 {
            let (prod, over) = result.multipliedReportingOverflow(by: cur)
            if over { return nil }
            result = prod
        }
        e >>= 1
        if e > 0 {
            let (sq, over) = cur.multipliedReportingOverflow(by: cur)
            if over { return nil }
            cur = sq
        }
    }
    return result
}

// MARK: - Equatable, Hashable, Comparable & CustomStringConvertible

extension RadicalNumber {
    @inlinable
    public static func == (lhs: Self, rhs: Self) -> Bool {
        guard lhs.signum == rhs.signum && lhs.factors.count == rhs.factors.count else {
            return false
        }
        for i in 0..<lhs.factors.count {
            let lf = lhs.factors[i]
            let rf = rhs.factors[i]
            if lf.prime != rf.prime
                || lf.exponent.numerator != rf.exponent.numerator
                || lf.exponent.denominator != rf.exponent.denominator {
                return false
            }
        }
        return true
    }

    @inlinable
    public func hash(into hasher: inout Hasher) {
        hasher.combine(signum)
        hasher.combine(factors.count)
        for (prime, exponent) in factors {
            hasher.combine(prime)
            hasher.combine(exponent.numerator)
            hasher.combine(exponent.denominator)
        }
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        if lhs.signum != rhs.signum {
            return lhs.signum < rhs.signum
        }
        if lhs.signum == 0 || lhs == rhs {
            return false
        }
        if lhs.signum < 0 {
            return rhs.magnitude < lhs.magnitude
        }
        // Both positive and distinct: form exact cancelled ratio `q = lhs / rhs != 1` and check `q < 1`
        let q = lhs / rhs
        let log2Q = q.log2Magnitude
        if abs(log2Q) >= 1e-11 {
            return log2Q < 0.0
        }
        return isPositiveRadicalRatioStrictlyLessThanOne(q)
    }

    public var description: String {
        switch signum {
        case 0:
            return "0"
        case let s where factors.isEmpty:
            return s < 0 ? "-1" : "1"
        case let s:
            let body = factors.map { (prime, exp) -> String in
                if exp.denominator == 1 {
                    return exp.numerator == 1 ? "\(prime)" : "\(prime)^\(exp.numerator)"
                }
                return "\(prime)^(\(exp.numerator)/\(exp.denominator))"
            }.joined(separator: " * ")
            if s < 0 {
                return factors.count == 1 && factors[0].exponent.denominator == 1 && factors[0].exponent.numerator == 1
                    ? "-\(body)"
                    : "-(\(body))"
            }
            return body
        }
    }
}

// MARK: - Exact Arbitrary-Precision Integer Comparison Fallback for Near-Unity Commas

private func limbsFromUnsigned<U: UnsignedInteger>(_ value: U) -> Array<UInt32> {
    if value == 0 { return [] }
    var v = value
    var out = Array<UInt32>()
    while v > 0 {
        out.append(UInt32(truncatingIfNeeded: v))
        v >>= 32
    }
    return out
}

private func mulLimbs(_ a: Array<UInt32>, _ b: Array<UInt32>) -> Array<UInt32> {
    if a.isEmpty || b.isEmpty { return [] }
    var out = Array<UInt32>(repeating: 0, count: a.count + b.count)
    for i in 0..<a.count {
        var carry: UInt64 = 0
        let ai = UInt64(a[i])
        for j in 0..<b.count {
            let prod = ai * UInt64(b[j]) + UInt64(out[i + j]) + carry
            out[i + j] = UInt32(truncatingIfNeeded: prod)
            carry = prod >> 32
        }
        out[i + b.count] = UInt32(truncatingIfNeeded: carry)
    }
    while out.last == 0 {
        out.removeLast()
    }
    return out
}

private func powLimbs(_ base: Array<UInt32>, _ exp: UInt128) -> Array<UInt32> {
    if exp == 0 { return [1] }
    var result: Array<UInt32> = [1]
    var cur = base
    var e = exp
    while e > 0 {
        if (e & 1) == 1 {
            result = mulLimbs(result, cur)
        }
        e >>= 1
        if e > 0 {
            cur = mulLimbs(cur, cur)
        }
    }
    return result
}

private func compareLimbs(_ a: Array<UInt32>, _ b: Array<UInt32>) -> Int {
    if a.count != b.count {
        return a.count < b.count ? -1 : 1
    }
    for idx in stride(from: a.count - 1, through: 0, by: -1) {
        if a[idx] != b[idx] {
            return a[idx] < b[idx] ? -1 : 1
        }
    }
    return 0
}

private func isPositiveRadicalRatioStrictlyLessThanOne<R: RadicalNumber>(_ q: R) -> Bool {
    // Compute common denominator L = lcm_i(d_i) in UInt128
    var commonDen: UInt128 = 1
    for (_, exp) in q.factors {
        guard let d = UInt128(exactly: exp.denominator.magnitude), d > 0 else {
            return q.log2Magnitude < 0.0
        }
        let g = gcd(commonDen, d)
        let (nextLcm, over) = (commonDen / g).multipliedReportingOverflow(by: d)
        if over {
            return q.log2Magnitude < 0.0
        }
        commonDen = nextLcm
    }

    var numLimbs: Array<UInt32> = [1]
    var denLimbs: Array<UInt32> = [1]
    for (prime, exp) in q.factors {
        guard let nMag = UInt128(exactly: exp.numerator.magnitude),
              let dMag = UInt128(exactly: exp.denominator.magnitude) else {
            return q.log2Magnitude < 0.0
        }
        let scale = commonDen / dMag
        let (intPower, over) = nMag.multipliedReportingOverflow(by: scale)
        if over {
            return q.log2Magnitude < 0.0
        }
        let pTerm = powLimbs(limbsFromUnsigned(prime), intPower)
        if exp.numerator > .zero {
            numLimbs = mulLimbs(numLimbs, pTerm)
        } else {
            denLimbs = mulLimbs(denLimbs, pTerm)
        }
    }
    return compareLimbs(numLimbs, denLimbs) < 0
}
