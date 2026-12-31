//
//  RealElement+SpecialRandom.swift
//  MUSE
//
//  Vectorized real special functions (erf, erfc, tgamma, lgamma, cylindrical Bessel J_n / Y_n / I_0)
//  and deterministic SplitMix64 + vForce Box–Muller PRNG block generators.
//

import Darwin
import MKL
import vFORCE
import simd

// MARK: - Deterministic SplitMix64 Core & Exact Scalar I_0(x)

@inlinable @inline(__always)
package func _altVecSplitMix64(_ state: inout UInt64) -> UInt64 {
    state &+= 0x9E3779B97F4A7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
    z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
    return z ^ (z >> 31)
}

@inlinable
package func _besselI0Scalar64(_ x: Float64) -> Float64 {
    if x.isNaN { return .nan }
    let ax = abs(x)
    if ax == 0.0 { return 1.0 }
    if ax.isInfinite { return .infinity }

    if ax <= 24.0 {
        // Strictly positive convergent power series: sum_{k>=0} (x^2 / 4)^k / (k!)^2
        let t = 0.25 * ax * ax
        var sum = 1.0
        var term = 1.0
        var k = 1.0
        while true {
            term *= t / (k * k)
            let next = sum + term
            if next == sum { break }
            sum = next
            k += 1.0
        }
        return sum
    } else {
        // Asymptotic Hankel expansion (DLMF 10.40.1) for |x| > 24 (e^{-2|x|} < 1.4e-21 << eps64)
        let inv8x = 0.125 / ax
        var sum = 1.0
        var term = 1.0
        for k in 1...32 {
            let odd = Float64(2 * k - 1)
            let nextTerm = term * (odd * odd * inv8x / Float64(k))
            if nextTerm > term { break }
            term = nextTerm
            let nextSum = sum + term
            if nextSum == sum { break }
            sum = nextSum
        }
        let scale = 1.0 / (2.0 * Float64.pi * ax).squareRoot()
        if ax <= 700.0 {
            return Darwin.exp(ax) * (scale * sum)
        } else {
            let halfExp = Darwin.exp(0.5 * ax)
            return (halfExp * (scale * sum)) * halfExp
        }
    }
}

// MARK: - Float32 Special Functions & PRNG

extension Float32 {
    @inlinable @inline(__always) @_transparent
    package static func _unarySpecial32(
        _ A: UnsafePointer<Float32>, _ IA: Int,
        _ B: UnsafeMutablePointer<Float32>, _ IB: Int,
        _ N: Int,
        _ fn: (Float32) -> Float32
    ) {
        guard N > 0 else { return }
        if IA == 1 && IB == 1 {
            for i in 0..<N { B[i] = fn(A[i]) }
        } else {
            for i in 0..<N { B[i * IB] = fn(A[i * IA]) }
        }
    }

    @inlinable
    public static func erf(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        _unarySpecial32(A, IA, B, IB, N, Darwin.erff)
    }

    @inlinable
    public static func erfc(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        _unarySpecial32(A, IA, B, IB, N, Darwin.erfcf)
    }

    @inlinable
    public static func tgamma(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        _unarySpecial32(A, IA, B, IB, N, Darwin.tgammaf)
    }

    @inlinable
    public static func lgamma(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        _unarySpecial32(A, IA, B, IB, N, Darwin.lgammaf)
    }

    @inlinable
    public static func j0(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        _unarySpecial32(A, IA, B, IB, N) { Float32(Darwin.j0(Float64($0))) }
    }

    @inlinable
    public static func j1(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        _unarySpecial32(A, IA, B, IB, N) { Float32(Darwin.j1(Float64($0))) }
    }

    @inlinable
    public static func jn(_ n: Int, _ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        let cn = Int32(clamping: n)
        _unarySpecial32(A, IA, B, IB, N) { Float32(Darwin.jn(cn, Float64($0))) }
    }

    @inlinable
    public static func y0(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        _unarySpecial32(A, IA, B, IB, N) { Float32(Darwin.y0(Float64($0))) }
    }

    @inlinable
    public static func y1(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        _unarySpecial32(A, IA, B, IB, N) { Float32(Darwin.y1(Float64($0))) }
    }

    @inlinable
    public static func yn(_ n: Int, _ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        let cn = Int32(clamping: n)
        _unarySpecial32(A, IA, B, IB, N) { Float32(Darwin.yn(cn, Float64($0))) }
    }

    @inlinable @inline(__always)
    public static func besselI0(_ x: Float32) -> Float32 {
        Float32(_besselI0Scalar64(Float64(x)))
    }

    @inlinable
    public static func besselI0(_ A: UnsafePointer<Float32>, _ IA: Int, _ B: UnsafeMutablePointer<Float32>, _ IB: Int, _ N: Int) {
        guard N > 0 else { return }
        var idx = 0
        if IA == 1 && IB == 1 {
            let rawA = UnsafeRawPointer(A)
            let rawB = UnsafeMutableRawPointer(B)
            let quarter = SIMD8<Float32>(repeating: 0.25)
            let bound = SIMD8<Float32>(repeating: 16.0)
            while idx + 8 <= N {
                let off = idx &* MemoryLayout<Float32>.stride
                let vx = rawA.loadUnaligned(fromByteOffset: off, as: SIMD8<Float32>.self)
                let avx = simd_abs(vx)
                if all(avx .<= bound) {
                    let t = vx * vx * quarter
                    var sum = SIMD8<Float32>(repeating: 1.0)
                    var term = SIMD8<Float32>(repeating: 1.0)
                    for k in 1...23 {
                        let invK2 = SIMD8<Float32>(repeating: 1.0 / Float32(k * k))
                        term = term * t * invK2
                        sum += term
                    }
                    rawB.storeBytes(of: sum, toByteOffset: off, as: SIMD8<Float32>.self)
                } else {
                    var outVec = SIMD8<Float32>.zero
                    for lane in 0..<8 {
                        outVec[lane] = Float32(_besselI0Scalar64(Float64(vx[lane])))
                    }
                    rawB.storeBytes(of: outVec, toByteOffset: off, as: SIMD8<Float32>.self)
                }
                idx += 8
            }
        }
        while idx < N {
            B[idx * IB] = Float32(_besselI0Scalar64(Float64(A[idx * IA])))
            idx += 1
        }
    }

    @inlinable
    public static func FillUniform01(state: inout UInt64, result: UnsafeMutablePointer<Float32>, inc: Int, length: Int) {
        guard length > 0 else { return }
        let scale: Float32 = 0x1.0p-24
        if inc == 1 {
            for i in 0..<length {
                let bits = _altVecSplitMix64(&state)
                result[i] = Float32(UInt32(truncatingIfNeeded: bits >> 40)) * scale
            }
        } else {
            for i in 0..<length {
                let bits = _altVecSplitMix64(&state)
                result[i * inc] = Float32(UInt32(truncatingIfNeeded: bits >> 40)) * scale
            }
        }
    }

    @inlinable
    public static func FillStandardNormal(state: inout UInt64, result: UnsafeMutablePointer<Float32>, inc: Int, length: Int) {
        guard length > 0 else { return }
        let maxPairs = 256
        let uScale: Float32 = 0x1.0p-24
        let thetaScale: Float32 = (2.0 * Float32.pi) * 0x1.0p-24

        withUnsafeTemporaryAllocation(of: Float32.self, capacity: 4 * maxPairs) { scratch in
            let rPtr = scratch.baseAddress.unsafelyUnwrapped
            let thPtr = rPtr.advanced(by: maxPairs)
            let sinPtr = rPtr.advanced(by: 2 * maxPairs)
            let cosPtr = rPtr.advanced(by: 3 * maxPairs)

            var written = 0
            while written < length {
                let rem = length - written
                let chunkSamples = min(rem, 2 * maxPairs)
                let pairCount = (chunkSamples + 1) >> 1

                for p in 0..<pairCount {
                    let b1 = _altVecSplitMix64(&state)
                    let b2 = _altVecSplitMix64(&state)
                    rPtr[p] = (Float32(UInt32(truncatingIfNeeded: b1 >> 40)) + 0.5) * uScale
                    thPtr[p] = Float32(UInt32(truncatingIfNeeded: b2 >> 40)) * thetaScale
                }

                vvlog(rPtr, rPtr, pairCount)
                vDSP_mul(rPtr, 1, Float32(-2.0), rPtr, 1, pairCount)
                vvsqrt(rPtr, rPtr, pairCount)
                vvsincos(thPtr, sinPtr, cosPtr, pairCount)

                let fullPairs = chunkSamples >> 1
                if inc == 1 {
                    let dst = result.advanced(by: written)
                    for p in 0..<fullPairs {
                        let rad = rPtr[p]
                        dst[2 * p] = rad * cosPtr[p]
                        dst[2 * p + 1] = rad * sinPtr[p]
                    }
                    if (chunkSamples & 1) != 0 {
                        let last = pairCount - 1
                        dst[chunkSamples - 1] = rPtr[last] * cosPtr[last]
                    }
                } else {
                    for p in 0..<fullPairs {
                        let rad = rPtr[p]
                        result[(written + 2 * p) * inc] = rad * cosPtr[p]
                        result[(written + 2 * p + 1) * inc] = rad * sinPtr[p]
                    }
                    if (chunkSamples & 1) != 0 {
                        let last = pairCount - 1
                        result[(written + chunkSamples - 1) * inc] = rPtr[last] * cosPtr[last]
                    }
                }

                written += chunkSamples
            }
        }
    }
}

// MARK: - Float64 Special Functions & PRNG

extension Float64 {
    @inlinable @inline(__always) @_transparent
    package static func _unarySpecial64(
        _ A: UnsafePointer<Float64>, _ IA: Int,
        _ B: UnsafeMutablePointer<Float64>, _ IB: Int,
        _ N: Int,
        _ fn: (Float64) -> Float64
    ) {
        guard N > 0 else { return }
        if IA == 1 && IB == 1 {
            for i in 0..<N { B[i] = fn(A[i]) }
        } else {
            for i in 0..<N { B[i * IB] = fn(A[i * IA]) }
        }
    }

    @inlinable
    public static func erf(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        _unarySpecial64(A, IA, B, IB, N, Darwin.erf)
    }

    @inlinable
    public static func erfc(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        _unarySpecial64(A, IA, B, IB, N, Darwin.erfc)
    }

    @inlinable
    public static func tgamma(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        _unarySpecial64(A, IA, B, IB, N, Darwin.tgamma)
    }

    @inlinable
    public static func lgamma(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        _unarySpecial64(A, IA, B, IB, N, Darwin.lgamma)
    }

    @inlinable
    public static func j0(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        _unarySpecial64(A, IA, B, IB, N, Darwin.j0)
    }

    @inlinable
    public static func j1(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        _unarySpecial64(A, IA, B, IB, N, Darwin.j1)
    }

    @inlinable
    public static func jn(_ n: Int, _ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        let cn = Int32(clamping: n)
        _unarySpecial64(A, IA, B, IB, N) { Darwin.jn(cn, $0) }
    }

    @inlinable
    public static func y0(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        _unarySpecial64(A, IA, B, IB, N, Darwin.y0)
    }

    @inlinable
    public static func y1(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        _unarySpecial64(A, IA, B, IB, N, Darwin.y1)
    }

    @inlinable
    public static func yn(_ n: Int, _ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        let cn = Int32(clamping: n)
        _unarySpecial64(A, IA, B, IB, N) { Darwin.yn(cn, $0) }
    }

    @inlinable @inline(__always)
    public static func besselI0(_ x: Float64) -> Float64 {
        _besselI0Scalar64(x)
    }

    @inlinable
    public static func besselI0(_ A: UnsafePointer<Float64>, _ IA: Int, _ B: UnsafeMutablePointer<Float64>, _ IB: Int, _ N: Int) {
        guard N > 0 else { return }
        var idx = 0
        if IA == 1 && IB == 1 {
            let rawA = UnsafeRawPointer(A)
            let rawB = UnsafeMutableRawPointer(B)
            let quarter = SIMD4<Float64>(repeating: 0.25)
            let bound = SIMD4<Float64>(repeating: 16.0)
            while idx + 4 <= N {
                let off = idx &* MemoryLayout<Float64>.stride
                let vx = rawA.loadUnaligned(fromByteOffset: off, as: SIMD4<Float64>.self)
                let avx = simd_abs(vx)
                if all(avx .<= bound) {
                    let t = vx * vx * quarter
                    var sum = SIMD4<Float64>(repeating: 1.0)
                    var term = SIMD4<Float64>(repeating: 1.0)
                    for k in 1...35 {
                        let kk = Float64(k) * Float64(k)
                        let invK2 = SIMD4<Float64>(repeating: 1.0 / kk)
                        term = term * t * invK2
                        sum += term
                    }
                    rawB.storeBytes(of: sum, toByteOffset: off, as: SIMD4<Float64>.self)
                } else {
                    var outVec = SIMD4<Float64>.zero
                    for lane in 0..<4 {
                        outVec[lane] = _besselI0Scalar64(vx[lane])
                    }
                    rawB.storeBytes(of: outVec, toByteOffset: off, as: SIMD4<Float64>.self)
                }
                idx += 4
            }
        }
        while idx < N {
            B[idx * IB] = _besselI0Scalar64(A[idx * IA])
            idx += 1
        }
    }

    @inlinable
    public static func FillUniform01(state: inout UInt64, result: UnsafeMutablePointer<Float64>, inc: Int, length: Int) {
        guard length > 0 else { return }
        let scale: Float64 = 0x1.0p-53
        if inc == 1 {
            for i in 0..<length {
                let bits = _altVecSplitMix64(&state)
                result[i] = Float64(bits >> 11) * scale
            }
        } else {
            for i in 0..<length {
                let bits = _altVecSplitMix64(&state)
                result[i * inc] = Float64(bits >> 11) * scale
            }
        }
    }

    @inlinable
    public static func FillStandardNormal(state: inout UInt64, result: UnsafeMutablePointer<Float64>, inc: Int, length: Int) {
        guard length > 0 else { return }
        let maxPairs = 256
        let uScale: Float64 = 0x1.0p-53
        let thetaScale: Float64 = (2.0 * Float64.pi) * 0x1.0p-53

        withUnsafeTemporaryAllocation(of: Float64.self, capacity: 4 * maxPairs) { scratch in
            let rPtr = scratch.baseAddress.unsafelyUnwrapped
            let thPtr = rPtr.advanced(by: maxPairs)
            let sinPtr = rPtr.advanced(by: 2 * maxPairs)
            let cosPtr = rPtr.advanced(by: 3 * maxPairs)

            var written = 0
            while written < length {
                let rem = length - written
                let chunkSamples = min(rem, 2 * maxPairs)
                let pairCount = (chunkSamples + 1) >> 1

                for p in 0..<pairCount {
                    let b1 = _altVecSplitMix64(&state)
                    let b2 = _altVecSplitMix64(&state)
                    rPtr[p] = (Float64(b1 >> 11) + 0.5) * uScale
                    thPtr[p] = Float64(b2 >> 11) * thetaScale
                }

                vvlog(rPtr, rPtr, pairCount)
                vDSP_mul(rPtr, 1, Float64(-2.0), rPtr, 1, pairCount)
                vvsqrt(rPtr, rPtr, pairCount)
                vvsincos(thPtr, sinPtr, cosPtr, pairCount)

                let fullPairs = chunkSamples >> 1
                if inc == 1 {
                    let dst = result.advanced(by: written)
                    for p in 0..<fullPairs {
                        let rad = rPtr[p]
                        dst[2 * p] = rad * cosPtr[p]
                        dst[2 * p + 1] = rad * sinPtr[p]
                    }
                    if (chunkSamples & 1) != 0 {
                        let last = pairCount - 1
                        dst[chunkSamples - 1] = rPtr[last] * cosPtr[last]
                    }
                } else {
                    for p in 0..<fullPairs {
                        let rad = rPtr[p]
                        result[(written + 2 * p) * inc] = rad * cosPtr[p]
                        result[(written + 2 * p + 1) * inc] = rad * sinPtr[p]
                    }
                    if (chunkSamples & 1) != 0 {
                        let last = pairCount - 1
                        result[(written + chunkSamples - 1) * inc] = rPtr[last] * cosPtr[last]
                    }
                }

                written += chunkSamples
            }
        }
    }
}
