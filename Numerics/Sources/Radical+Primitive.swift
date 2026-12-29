//
//  Radical+Primitive.swift
//  MUSE
//

/// Canonical exact prime-rational-power number `± ∏_i p_i^{q_i}`.
@frozen public struct Radical<
    Base: UnsignedInteger & FixedWidthInteger & Sendable & Copyable,
    Exponent: RationalNumber
>: RadicalNumber where Exponent.IntegerLiteralType: SignedInteger {
    public let signum: Int8
    public let factors: Array<(prime: Base, exponent: Exponent)>

    @inlinable
    public init(canonicalSignum: Int8, canonicalFactors: Array<(prime: Base, exponent: Exponent)>) {
        self.signum = canonicalSignum
        self.factors = canonicalSignum == 0 ? [] : canonicalFactors
    }

    /// Factorizes `integer` into exact prime powers (`0`, `1`, and `-1` allocate zero heap memory).
    public init(_ integer: some BinaryInteger) {
        if integer == .zero {
            self.signum = 0
            self.factors = []
            return
        }
        let sign: Int8 = integer < .zero ? -1 : 1
        let mag = integer.magnitude
        if mag == 1 {
            self.signum = sign
            self.factors = []
            return
        }
        guard let typedMag = Base(exactly: mag) else {
            preconditionFailure("Integer magnitude \(mag) exceeds Radical.Base (\(Base.self)) capacity")
        }
        let raw = factorizeRadicalUnsigned(typedMag)
        self.signum = sign
        self.factors = raw.map { (prime: $0.prime, exponent: Exponent(numerator: .init($0.power), denominator: 1)) }
    }

    /// Factorizes a finite `RationalNumber` into canonical prime powers (`numerator` positive, `denominator` negative).
    public init(_ rational: some RationalNumber) {
        precondition(rational.isFinite, "Radical requires a finite rational number (denominator != 0)")
        if rational.numerator == .zero {
            self.signum = 0
            self.factors = []
            return
        }
        let sign: Int8 = (rational.numerator < .zero) == (rational.denominator < .zero) ? 1 : -1
        let nMag = rational.numerator.magnitude
        let dMag = rational.denominator.magnitude
        let g = gcd(nMag, dMag)
        let redN = nMag / g
        let redD = dMag / g
        if redN == 1 && redD == 1 {
            self.signum = sign
            self.factors = []
            return
        }
        guard let baseN = Base(exactly: redN), let baseD = Base(exactly: redD) else {
            preconditionFailure("Reduced rational (\(redN)/\(redD)) exceeds Radical.Base (\(Base.self)) capacity")
        }
        let numFactors = factorizeRadicalUnsigned(baseN)
        let denFactors = factorizeRadicalUnsigned(baseD)

        // Since gcd(redN, redD) == 1, numFactors and denFactors have strictly disjoint prime sets!
        var merged = Array<(prime: Base, exponent: Exponent)>()
        merged.reserveCapacity(numFactors.count + denFactors.count)
        var i = 0
        var j = 0
        while i < numFactors.count && j < denFactors.count {
            if numFactors[i].prime < denFactors[j].prime {
                merged.append((numFactors[i].prime, Exponent(numerator: .init(numFactors[i].power), denominator: 1)))
                i += 1
            } else {
                merged.append((denFactors[j].prime, Exponent(numerator: -.init(denFactors[j].power), denominator: 1)))
                j += 1
            }
        }
        while i < numFactors.count {
            merged.append((numFactors[i].prime, Exponent(numerator: .init(numFactors[i].power), denominator: 1)))
            i += 1
        }
        while j < denFactors.count {
            merged.append((denFactors[j].prime, Exponent(numerator: -.init(denFactors[j].power), denominator: 1)))
            j += 1
        }
        self.signum = sign
        self.factors = merged
    }

    /// Exact rational power `base^{exponent}` (`q^r` for `q, r ∈ Q`).
    /// Supports `base == 0` for `exponent > 0`, and `base < 0` when reduced `exponent.denominator` is odd.
    public init(base: some RationalNumber, exponent: Exponent) {
        precondition(base.isFinite && exponent.isFinite, "Radical(base:exponent:) requires finite base and exponent")
        guard let canonExp = canonicalizeRadicalExponent(exponent) else {
            // exponent == 0: b^0 == 1
            self.signum = 1
            self.factors = []
            return
        }
        if base.numerator == .zero {
            precondition(canonExp.numerator > .zero, "Zero cannot be raised to a negative exponent")
            self.signum = 0
            self.factors = []
            return
        }
        let baseIsNeg = (base.numerator < .zero) != (base.denominator < .zero)
        let outSign: Int8
        if baseIsNeg {
            precondition(canonExp.denominator % 2 != .zero,
                         "Negative base requires an exponent with odd reduced denominator in real Radical")
            outSign = (canonExp.numerator % 2 != .zero) ? -1 : 1
        } else {
            outSign = 1
        }
        let absRadical = Self(base).magnitude
        if absRadical.factors.isEmpty {
            self.signum = outSign
            self.factors = []
            return
        }
        var outFactors = Array<(prime: Base, exponent: Exponent)>()
        outFactors.reserveCapacity(absRadical.factors.count)
        for (prime, intExp) in absRadical.factors {
            if let scaled = canonicalizeRadicalExponent(intExp * canonExp) {
                outFactors.append((prime, scaled))
            }
        }
        self.signum = outSign
        self.factors = outFactors
    }

    /// Exact `n!` computed in $O(n / \log n)$ via Sieve of Eratosthenes + Legendre's formula
    /// $v_p(n!) = \sum_{k \ge 1} \lfloor n / p^k \rfloor$ with zero integer overflow!
    public static func factorial(_ n: Int) -> Self {
        precondition(n >= 0, "Radical.factorial requires n >= 0")
        if n <= 1 {
            return .one
        }
        var isComposite = Array<Bool>(repeating: false, count: n + 1)
        var out = Array<(prime: Base, exponent: Exponent)>()
        for p in 2...n where !isComposite[p] {
            if p <= n / p {
                var multiple = p * p
                while multiple <= n {
                    isComposite[multiple] = true
                    multiple += p
                }
            }
            var v = 0
            var m = n / p
            while m > 0 {
                v += m
                m /= p
            }
            guard let pTyped = Base(exactly: p) else {
                preconditionFailure("Prime \(p) in \(n)! exceeds Radical.Base (\(Base.self)) capacity")
            }
            out.append((pTyped, Exponent(numerator: .init(v), denominator: 1)))
        }
        return Self(canonicalSignum: 1, canonicalFactors: out)
    }

    /// Exact principal square root `√rational` (`rational >= 0`).
    @inlinable
    public static func squareRoot(_ rational: some RationalNumber) -> Self {
        precondition(rational >= .zero, "Radical.squareRoot requires a non-negative rational")
        return Self(base: rational, exponent: Exponent(numerator: 1, denominator: 2))
    }

    /// Exact `degree`-th real root `rational^{1 / degree}`.
    @inlinable
    public static func root(_ rational: some RationalNumber, degree: Int) -> Self {
        precondition(degree != 0, "Radical.root requires non-zero degree")
        return Self(base: rational, exponent: Exponent(numerator: 1, denominator: .init(degree)))
    }
}

// MARK: - Standard Concrete Typealiases & RationalNumber.pow Bridge

public typealias Radical64  = Radical<UInt32, Rational64>
public typealias Radical128 = Radical<UInt64, Rational128>
public typealias Radical256 = Radical<UInt64, Rational256>

extension RationalNumber {
    /// Exact fractional/rational power `self^{exponent}` returning `Radical128` (`Radical<UInt64, Rational128>`).
    @inlinable
    public func pow<E: RationalNumber>(_ exponent: E) -> Radical128 where E.IntegerLiteralType: SignedInteger {
        precondition(exponent.isFinite, "RationalNumber.pow requires finite exponent")
        let neg = (exponent.numerator < .zero) != (exponent.denominator < .zero)
        let nMag = exponent.numerator.magnitude
        let dMag = exponent.denominator.magnitude
        let g = dMag == .zero ? 1 : gcd(nMag, dMag)
        let redN = Int64(nMag / g)
        let redD = Int64(dMag / g)
        let q128 = Rational128(numerator: neg ? -redN : redN, denominator: redD)
        return Radical128(base: self, exponent: q128)
    }
}

// MARK: - Deterministic Prime Factorization Engine (Bit-Scan + Wheel-30 + 64-Bit Miller-Rabin / Brent-Pollard Rho)

@usableFromInline
func factorizeRadicalUnsigned<Base: UnsignedInteger & FixedWidthInteger>(_ input: Base) -> Array<(prime: Base, power: Int)> {
    if input <= 1 { return [] }
    var m = input
    var out = Array<(prime: Base, power: Int)>()

    // 1. Hardware CTZ fast-path for prime 2
    let tz = m.trailingZeroBitCount
    if tz > 0 {
        out.append((2, tz))
        m >>= tz
        if m == 1 { return out }
    }

    // 2. Small musical/quadrature primes 3, 5, 7
    for small: Base in [3, 5, 7] {
        if m % small == 0 {
            var count = 0
            repeat {
                m /= small
                count += 1
            } while m % small == 0
            out.append((small, count))
            if m == 1 { return out }
        }
    }

    // 3. Wheel-30 (spokes coprime to 2, 3, 5: +4, +2, +4, +2, +4, +6, +2, +6 from d = 11)
    let wheel: Array<Base> = [4, 2, 4, 2, 4, 6, 2, 6]
    var d: Base = 11
    var wIdx = 0
    let trialCap: Base = Base(exactly: 10_000) ?? Base.max

    while d <= m / d && d <= trialCap {
        if m % d == 0 {
            var count = 0
            repeat {
                m /= d
                count += 1
            } while m % d == 0
            out.append((d, count))
        }
        d += wheel[wIdx]
        wIdx = (wIdx + 1) & 7
    }

    if m == 1 {
        return out
    }
    if d > m / d {
        out.append((m, 1))
        return out
    }

    // 4. Residual m > 10^8: deterministic 64-bit Miller-Rabin + Brent-Pollard Rho if fits UInt64
    if let rem64 = UInt64(exactly: m) {
        var primes64 = Array<UInt64>()
        factor64Recursive(rem64, into: &primes64)
        primes64.sort()
        var idx = 0
        while idx < primes64.count {
            let p = primes64[idx]
            var cnt = 1
            while idx + cnt < primes64.count && primes64[idx + cnt] == p {
                cnt += 1
            }
            out.append((Base(p), cnt))
            idx += cnt
        }
        return out
    }

    // Fallback wheel-30 for >64-bit unsigned integers (e.g. UInt128 > UInt64.max)
    while d <= m / d {
        if m % d == 0 {
            var count = 0
            repeat {
                m /= d
                count += 1
            } while m % d == 0
            out.append((d, count))
        }
        let next = d.addingReportingOverflow(wheel[wIdx])
        if next.overflow { break }
        d = next.partialValue
        wIdx = (wIdx + 1) & 7
    }
    if m > 1 {
        out.append((m, 1))
    }
    return out
}

@inline(__always)
private func mulMod64(_ a: UInt64, _ b: UInt64, _ m: UInt64) -> UInt64 {
    let full = a.multipliedFullWidth(by: b)
    return m.dividingFullWidth(full).remainder
}

private func powMod64(_ base: UInt64, _ exp: UInt64, _ mod: UInt64) -> UInt64 {
    var result: UInt64 = 1
    var cur = base % mod
    var e = exp
    while e > 0 {
        if (e & 1) == 1 {
            result = mulMod64(result, cur, mod)
        }
        cur = mulMod64(cur, cur, mod)
        e >>= 1
    }
    return result
}

/// Deterministic Miller–Rabin primality test exact for all 64-bit `UInt64` (Sinclair 7-base set).
private func isPrime64(_ n: UInt64) -> Bool {
    if n < 2 { return false }
    if n == 2 || n == 3 { return true }
    if (n & 1) == 0 { return false }
    let s = (n - 1).trailingZeroBitCount
    let d = (n - 1) >> s
    let witnesses: Array<UInt64> = [2, 325, 9375, 28178, 450775, 9780504, 1795265022]
    for a in witnesses {
        let aMod = a % n
        if aMod == 0 { continue }
        var x = powMod64(aMod, d, n)
        if x == 1 || x == n - 1 { continue }
        var composite = true
        if s > 1 {
            for _ in 1..<s {
                x = mulMod64(x, x, n)
                if x == n - 1 {
                    composite = false
                    break
                }
            }
        }
        if composite { return false }
    }
    return true
}

private func brentPollardDivisor64(_ n: UInt64) -> UInt64 {
    if (n & 1) == 0 { return 2 }
    var c: UInt64 = 1
    while true {
        var y: UInt64 = 2
        var r: UInt64 = 1
        var q: UInt64 = 1
        var g: UInt64 = 1
        var x: UInt64 = 2
        var ys: UInt64 = 2
        let m: UInt64 = 128

        while g == 1 {
            x = y
            for _ in 0..<r {
                y = (mulMod64(y, y, n) &+ c) % n
            }
            var k: UInt64 = 0
            while k < r && g == 1 {
                ys = y
                let lim = min(m, r - k)
                for _ in 0..<lim {
                    y = (mulMod64(y, y, n) &+ c) % n
                    let diff = x > y ? x - y : y - x
                    q = mulMod64(q, diff, n)
                }
                g = gcd(q, n)
                k += m
            }
            r <<= 1
        }
        if g == n {
            repeat {
                ys = (mulMod64(ys, ys, n) &+ c) % n
                let diff = x > ys ? x - ys : ys - x
                g = gcd(diff, n)
            } while g == 1
        }
        if g != n {
            return g
        }
        c &+= 1
    }
}

private func factor64Recursive(_ n: UInt64, into primes: inout Array<UInt64>) {
    if n <= 1 { return }
    if isPrime64(n) {
        primes.append(n)
        return
    }
    let d = brentPollardDivisor64(n)
    factor64Recursive(d, into: &primes)
    factor64Recursive(n / d, into: &primes)
}
