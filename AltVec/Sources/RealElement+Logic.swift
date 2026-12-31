//
//  RealElement+Logic.swift
//  MUSE
//
//  Zero-overhead Swift wrappers forwarding 0/1 comparison and logical mask operations
//  to AMX C11 <simd/simd.h> kernels (simd+logic.h).
//

import MKL

// MARK: - Float32 C11 Forwarders

extension Float32 {
    @inlinable @inline(__always) @_transparent
    public static func CompareEQ(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_cmp_eq(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareNE(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_cmp_ne(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareLT(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_cmp_lt(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareLE(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_cmp_le(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareGT(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_cmp_gt(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareGE(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_cmp_ge(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareEQ(lhs: UnsafePointer<Float32>, inc incL: Int, scalar: Float32, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_cmp_eq(lhs, incL, scalar, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareNE(lhs: UnsafePointer<Float32>, inc incL: Int, scalar: Float32, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_cmp_ne(lhs, incL, scalar, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareLT(lhs: UnsafePointer<Float32>, inc incL: Int, scalar: Float32, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_cmp_lt(lhs, incL, scalar, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareLE(lhs: UnsafePointer<Float32>, inc incL: Int, scalar: Float32, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_cmp_le(lhs, incL, scalar, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareGT(lhs: UnsafePointer<Float32>, inc incL: Int, scalar: Float32, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_cmp_gt(lhs, incL, scalar, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareGE(lhs: UnsafePointer<Float32>, inc incL: Int, scalar: Float32, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_cmp_ge(lhs, incL, scalar, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func LogicalAnd(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_and(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func LogicalOr(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_or(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func LogicalXor(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_xor(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func LogicalNot(x: UnsafePointer<Float32>, inc incX: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        vSIMD_not(x, incX, out, incO, length)
    }
}

// MARK: - Float64 C11 Forwarders

extension Float64 {
    @inlinable @inline(__always) @_transparent
    public static func CompareEQ(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_cmp_eq(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareNE(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_cmp_ne(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareLT(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_cmp_lt(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareLE(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_cmp_le(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareGT(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_cmp_gt(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareGE(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_cmp_ge(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareEQ(lhs: UnsafePointer<Float64>, inc incL: Int, scalar: Float64, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_cmp_eq(lhs, incL, scalar, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareNE(lhs: UnsafePointer<Float64>, inc incL: Int, scalar: Float64, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_cmp_ne(lhs, incL, scalar, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareLT(lhs: UnsafePointer<Float64>, inc incL: Int, scalar: Float64, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_cmp_lt(lhs, incL, scalar, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareLE(lhs: UnsafePointer<Float64>, inc incL: Int, scalar: Float64, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_cmp_le(lhs, incL, scalar, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareGT(lhs: UnsafePointer<Float64>, inc incL: Int, scalar: Float64, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_cmp_gt(lhs, incL, scalar, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func CompareGE(lhs: UnsafePointer<Float64>, inc incL: Int, scalar: Float64, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_cmp_ge(lhs, incL, scalar, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func LogicalAnd(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_and(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func LogicalOr(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_or(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func LogicalXor(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_xor(lhs, incL, rhs, incR, out, incO, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func LogicalNot(x: UnsafePointer<Float64>, inc incX: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        vSIMD_not(x, incX, out, incO, length)
    }
}
