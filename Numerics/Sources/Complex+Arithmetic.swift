//
//  Complex+Arithmetic.swift
//  MUSE
//
//  Created by Kota on 5/15/R7.
//
extension ComplexNumber {
    @_disfavoredOverload
    @inlinable@inline(__always)@_transparent
	public static func+(lhs: Self, rhs: Self) -> Self {
		let real = lhs.real + rhs.real
		let imag = lhs.imag + rhs.imag
		return.init(real: real, imag: imag)
	}
    @_disfavoredOverload
    @inlinable@inline(__always)@_transparent
	public static func-(lhs: Self, rhs: Self) -> Self {
		let real = lhs.real - rhs.real
		let imag = lhs.imag - rhs.imag
		return.init(real: real, imag: imag)
	}
    @_disfavoredOverload
    @inlinable@inline(__always)@_transparent
	public static func*(lhs: Self, rhs: Self) -> Self {
		let real = lhs.real * rhs.real - lhs.imag * rhs.imag
		let imag = lhs.imag * rhs.real + lhs.real * rhs.imag
		return.init(real: real, imag: imag)
	}
}
extension ComplexNumber {
    @_disfavoredOverload
    @inlinable@inline(__always)@_transparent
	public static func+=(lhs: inout Self, rhs: Self) {
		lhs = lhs + rhs
	}
    @_disfavoredOverload
    @inlinable@inline(__always)@_transparent
	public static func-=(lhs: inout Self, rhs: Self) {
		lhs = lhs - rhs
	}
    @_disfavoredOverload
    @inlinable@inline(__always)@_transparent
	public static func*=(lhs: inout Self, rhs: Self) {
		lhs = lhs * rhs
	}
}
extension ComplexNumber where FloatLiteralType: BinaryInteger {
    @_disfavoredOverload
    @inlinable@inline(__always)@_transparent
	public static func/(lhs: Self, rhs: Self) -> Self {
		let norm = rhs.real * rhs.real + rhs.imag * rhs.imag
		let real = lhs.real * rhs.real + lhs.imag * rhs.imag
		let imag = lhs.imag * rhs.real - lhs.real * rhs.imag
		return.init(real: real / norm, imag: imag / norm)
	}
    @_disfavoredOverload
    @inlinable@inline(__always)@_transparent
	public static func/=(lhs: inout Self, rhs: Self) {
		lhs = lhs / rhs
	}
}
extension ComplexNumber where FloatLiteralType: BinaryFloatingPoint {
    @_disfavoredOverload
    @inlinable@inline(__always)@_transparent
	public static func/(lhs: Self, rhs: Self) -> Self {
		let ar = lhs.real, ai = lhs.imag
		let br = rhs.real, bi = rhs.imag
		let absBr = br.magnitude, absBi = bi.magnitude
		if absBr >= absBi {
			if absBr == .zero {
				return .init(real: ar / .zero, imag: ai / .zero)
			}
			let r = bi / br
			let denom = br + bi * r
			return .init(real: (ar + ai * r) / denom, imag: (ai - ar * r) / denom)
		} else {
			let r = br / bi
			let denom = bi + br * r
			return .init(real: (ar * r + ai) / denom, imag: (ai * r - ar) / denom)
		}
	}
    @_disfavoredOverload
    @inlinable@inline(__always)@_transparent
	public static func/=(lhs: inout Self, rhs: Self) {
		lhs = lhs / rhs
	}
}
extension ComplexNumber {
    @_disfavoredOverload
    @inlinable@inline(__always)@_transparent
	public static prefix func-(_ χ: Self) -> Self {
		.init(real: -χ.real, imag: -χ.imag)
	}
}
extension ComplexNumber {
    @_disfavoredOverload
    @inlinable@inline(__always)@_transparent
	public static func==(lhs: Self, rhs: Self) -> Bool {
		(lhs.real, lhs.imag) == (rhs.real, rhs.imag)
	}
}
