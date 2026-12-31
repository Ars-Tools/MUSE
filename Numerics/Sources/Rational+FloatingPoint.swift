//
//  Rational+FloatingPoint.swift
//  MUSE
//
//  Created by Kota on 5/16/R7.
//
import func Darwin.modf
extension BinaryFloatingPoint {
    @inlinable@inline(__always)@_transparent
	public init(_ value: some RationalNumber) {
		self = Self(value.numerator) / Self(value.denominator)
	}
}
extension RationalNumber {
    @inlinable@inline(__always)@_transparent
	public init<Real: BinaryFloatingPoint>(
		_ χ: Real,
		error ε: Real = Real.ulpOfOne.squareRoot(),
		limit N: IntegerLiteralType = (1 as IntegerLiteralType) << Swift.min(Real.significandBitCount / 2, Swift.max(0, (0 as IntegerLiteralType).bitWidth - 3))
	) {
		if χ.isNaN {
			self.init(numerator: .zero, denominator: .zero)
			return
		}
		if χ.isInfinite {
			self.init(numerator: χ.sign == .minus ? (.zero - 1) : 1, denominator: .zero)
			return
		}
		if χ == .zero {
			self.init(numerator: .zero, denominator: 1)
			return
		}
		let (i, f) = switch modf(χ) {
		case ((let i, let f)) where f.isLess(than: .zero):
			(i - 1, f + 1)
		case let χ:
			χ
		}
		guard let intPart = IntegerLiteralType(exactly: i) else {
			self.init(numerator: χ.sign == .minus ? (.zero - 1) : 1, denominator: .zero)
			return
		}
		let maxSafeBits = Swift.max(1, (0 as IntegerLiteralType).bitWidth - 2)
		let usedIntBits = i == .zero ? 0 : Swift.max(0, Int(i.exponent) + 1)
		let availDenomBits = Swift.max(0, maxSafeBits - usedIntBits)
		let safeCap: IntegerLiteralType = availDenomBits > 0 ? ((1 as IntegerLiteralType) << availDenomBits) : 1
		let effN = Swift.max(1 as IntegerLiteralType, Swift.min(N, safeCap))

		var p0: IntegerLiteralType = 1
		var q0: IntegerLiteralType = 0
		var p1: IntegerLiteralType = 0
		var q1: IntegerLiteralType = 1
		var rem = f
		while (f * Real(q1) - Real(p1)).magnitude >= ε && rem > .zero {
			let inv = 1 / rem
			let maxStep = (effN - q0) / q1
			if maxStep <= .zero { break }
			let aFloor = inv.rounded(.down)
			if aFloor >= Real(maxStep) {
				let pSemi = maxStep * p1 + p0
				let qSemi = maxStep * q1 + q0
				if (f - Real(pSemi) / Real(qSemi)).magnitude < (f - Real(p1) / Real(q1)).magnitude {
					p1 = pSemi
					q1 = qSemi
				}
				break
			}
			guard let a = IntegerLiteralType(exactly: aFloor), a > .zero else { break }
			let p2 = a * p1 + p0
			let q2 = a * q1 + q0
			p0 = p1
			q0 = q1
			p1 = p2
			q1 = q2
			rem = inv - aFloor
		}
		self.init(numerator: p1 + intPart * q1, denominator: q1)
	}
}
extension RationalNumber where IntegerLiteralType: SignedInteger {
	/*
	 NOTE: IEEE754 numbers are finite-termed continued fractions.
	 Safely guards zero, NaN, infinity, and exponents exceeding IntegerLiteralType's bit-width.
	 */
    @inlinable@inline(__always)@_transparent
	public init(floatLiteral value: FloatLiteralType) {
		if value.isNaN {
			self = Self(numerator: .zero, denominator: .zero)
			return
		}
		if value.isInfinite {
			self = Self(numerator: value.sign == .minus ? -1 : 1, denominator: .zero)
			return
		}
		if value == .zero {
			self = Self(numerator: .zero, denominator: 1)
			return
		}
		let maxShift = (MemoryLayout<IntegerLiteralType>.size * 8) - 2
		let exp = value.exponent
		if exp >= 0 && exp <= maxShift {
			let scale = IntegerLiteralType(1) << exp
			let cf = Self(continuedFraction: value.significand.continuedFractionSequence())
			self = Self(numerator: value.sign == .minus ? -scale : scale, denominator: 1) * cf
		} else if exp < 0 && -exp <= maxShift {
			let scale = IntegerLiteralType(1) << (-exp)
			let cf = Self(continuedFraction: value.significand.continuedFractionSequence())
			self = Self(numerator: value.sign == .minus ? -1 : 1, denominator: scale) * cf
		} else {
			self = Self(value)
		}
	}
}
