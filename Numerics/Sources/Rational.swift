//
//  Rational.swift
//  MUSE
//
//  Created by Kota on 5/15/R7.
//
public protocol RationalNumber<IntegerLiteralType>: SignedNumeric & Comparable & CustomStringConvertible & Hashable & Sendable & Copyable where IntegerLiteralType: BinaryInteger {
	var numerator: IntegerLiteralType { get }
	var denominator: IntegerLiteralType { get }
	init(numerator: IntegerLiteralType, denominator: IntegerLiteralType)
}
// Basics
extension RationalNumber {
    @inlinable@inline(__always)@_transparent
	public init?<T>(exactly source: T) where T : BinaryInteger {
		guard let value = IntegerLiteralType(exactly: source) else { return nil }
		self.init(numerator: value, denominator: 1)
	}
    @inlinable@inline(__always)@_transparent
	public init(integerLiteral value: IntegerLiteralType) {
		self.init(numerator: value, denominator: 1)
	}
    @inlinable@inline(__always)@_transparent
	public init(_ numerator: IntegerLiteralType, _ denominator: IntegerLiteralType = 1) {
		self.init(numerator: numerator, denominator: denominator)
	}
    @inlinable@inline(__always)@_transparent
	public init(_ value: some RationalNumber<IntegerLiteralType>) {
		let (numerator, denominator) = value.factor
		self.init(numerator: numerator, denominator: denominator)
	}
}
// Foundations
extension RationalNumber {
    @inlinable@inline(__always)@_transparent
	public var inverse: Self {
		.init(numerator: denominator, denominator: numerator)
	}
}
extension RationalNumber {
    @inlinable@inline(__always)@_transparent
	var factor: (IntegerLiteralType, IntegerLiteralType) {
		denominator == .zero ?
			(numerator, denominator) :
			(numerator / abs(gcd(numerator, denominator)), denominator / abs(gcd(numerator, denominator)))
	}
    @inlinable@inline(__always)@_transparent
	static func comparison(lhs: Self, rhs: Self, comparator: (IntegerLiteralType, IntegerLiteralType) -> Bool) -> Bool {
		switch (lhs.factor, rhs.factor) {
		case ((0, 0), (0, 0)), ((0, 0), _), (_, (0, 0)): // NaN comparison
			return false
		case ((let ln, 0), (let rn, 0)): // Infinites
			return comparator(ln.signum(), rn.signum())
		case ((let ln, 0), _):
			return comparator(ln.signum(), .zero)
		case (_, (let rn, 0)):
			return comparator(.zero, rn.signum())
		case let ((ln, ld), (rn, rd)):
			let nMag = gcd(ln.magnitude, rd.magnitude)
			let dMag = gcd(rn.magnitude, ld.magnitude)
			let n = IntegerLiteralType(exactly: nMag) ?? 1
			let d = IntegerLiteralType(exactly: dMag) ?? 1
			let lhsCross = div(ln, n) * div(rd, n) * n
			let rhsCross = div(rn, d) * div(ld, d) * d
			return (ld < .zero) == (rd < .zero)
				? comparator(lhsCross, rhsCross)
				: comparator(rhsCross, lhsCross)
		}
	}
}
// Equatable & Hashable
extension RationalNumber {
    @inlinable@inline(__always)@_transparent
	public static func==(lhs: Self, rhs: Self) -> Bool {
		comparison(lhs: lhs, rhs: rhs, comparator: ==)
	}
    @inlinable
	public func hash(into hasher: inout Hasher) {
		if denominator == .zero {
			if numerator == .zero {
				hasher.combine(Int8(2))
			} else {
				hasher.combine(Int8(3))
				hasher.combine(numerator < .zero ? Int8(-1) : Int8(1))
			}
		} else if numerator == .zero {
			hasher.combine(Int8(0))
		} else {
			let sign: Int8 = (numerator < .zero) == (denominator < .zero) ? 1 : -1
			let nMag = numerator.magnitude
			let dMag = denominator.magnitude
			let g = gcd(nMag, dMag)
			hasher.combine(sign)
			hasher.combine(nMag / g)
			hasher.combine(dMag / g)
		}
	}
}
// Comparable
extension RationalNumber {
    @inlinable@inline(__always)@_transparent
	public static func<(lhs: Self, rhs: Self) -> Bool {
		comparison(lhs: lhs, rhs: rhs, comparator: <)
	}
    @inlinable@inline(__always)@_transparent
	public static func>(lhs: Self, rhs: Self) -> Bool {
		comparison(lhs: lhs, rhs: rhs, comparator: >)
	}
    @inlinable@inline(__always)@_transparent
	public static func<=(lhs: Self, rhs: Self) -> Bool {
		comparison(lhs: lhs, rhs: rhs, comparator: <=)
	}
    @inlinable@inline(__always)@_transparent
	public static func>=(lhs: Self, rhs: Self) -> Bool {
		comparison(lhs: lhs, rhs: rhs, comparator: >=)
	}
}
extension RationalNumber {
    @inlinable@inline(__always)@_transparent
	public var isInfinite: Bool {
		denominator == .zero && numerator != .zero
	}
    @inlinable@inline(__always)@_transparent
	public var isNaN: Bool {
		denominator == .zero && numerator == .zero
	}
    @inlinable@inline(__always)@_transparent
	public var isFinite: Bool {
		denominator != .zero
	}
    @inlinable@inline(__always)@_transparent
	public var isNormal: Bool {
		denominator != .zero && numerator != .zero
	}
    @inlinable@inline(__always)@_transparent
	public var isZero: Bool {
		denominator != .zero && numerator == .zero
	}
}
