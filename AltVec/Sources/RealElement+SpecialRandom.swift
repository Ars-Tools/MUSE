//
//  RealElement+SpecialRandom.swift
//  MUSE
//
//  Zero-overhead Swift wrappers forwarding real special functions and SplitMix64 / Box–Muller
//  PRNG block generators to AMX C11 kernels (vforce+special.h).
//

import vFORCE

// MARK: - Float32 C11 Forwarders

extension Float32 {
    @inlinable @inline(__always) @_transparent
    public static func erf(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        vverf(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func erfc(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        vverfc(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func tgamma(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        vvtgamma(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func lgamma(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        vvlgamma(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func j0(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        vvj0(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func j1(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        vvj1(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func jn(_ n: Int, _ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        vvjn(n, A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func y0(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        vvy0(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func y1(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        vvy1(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func yn(_ n: Int, _ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        vvyn(n, A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func besselI0(_ x: Float32) -> Float32 {
        bessel_i0(x)
    }

    @inlinable @inline(__always) @_transparent
    public static func besselI0(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        vvbessel_i0(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func FillUniform01(state: inout UInt64, result: UnsafeMutablePointer<Float32>, inc: Int, length: Int) {
        vPRNG_uniform01(&state, result, inc, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func FillStandardNormal(state: inout UInt64, result: UnsafeMutablePointer<Float32>, inc: Int, length: Int) {
        vPRNG_normal01(&state, result, inc, length)
    }
}

// MARK: - Float64 C11 Forwarders

extension Float64 {
    @inlinable @inline(__always) @_transparent
    public static func erf(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        vverf(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func erfc(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        vverfc(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func tgamma(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        vvtgamma(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func lgamma(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        vvlgamma(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func j0(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        vvj0(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func j1(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        vvj1(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func jn(_ n: Int, _ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        vvjn(n, A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func y0(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        vvy0(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func y1(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        vvy1(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func yn(_ n: Int, _ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        vvyn(n, A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func besselI0(_ x: Float64) -> Float64 {
        bessel_i0(x)
    }

    @inlinable @inline(__always) @_transparent
    public static func besselI0(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        vvbessel_i0(A, IA, B, IB, N)
    }

    @inlinable @inline(__always) @_transparent
    public static func FillUniform01(state: inout UInt64, result: UnsafeMutablePointer<Float64>, inc: Int, length: Int) {
        vPRNG_uniform01(&state, result, inc, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func FillStandardNormal(state: inout UInt64, result: UnsafeMutablePointer<Float64>, inc: Int, length: Int) {
        vPRNG_normal01(&state, result, inc, length)
    }
}
