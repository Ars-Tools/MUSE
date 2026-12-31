//
//  RealElement+Logic.swift
//  MUSE
//
//  SIMD8<Float32> / SIMD4<Float64> vectorized 0/1 comparison and logical mask operations.
//

import simd

// MARK: - Float32 SIMD8 Comparison & Logical Kernels

extension Float32 {
    @inlinable @inline(__always) @_transparent
    package static func _maskBinary32(
        lhs: UnsafePointer<Float32>, incL: Int,
        rhs: UnsafePointer<Float32>, incR: Int,
        out: UnsafeMutablePointer<Float32>, incO: Int,
        length: Int,
        vecPred: (SIMD8<Float32>, SIMD8<Float32>) -> SIMDMask<SIMD8<Float32>.MaskStorage>,
        scalarPred: (Float32, Float32) -> Bool
    ) {
        guard length > 0 else { return }
        var idx = 0
        if incL == 1 && incR == 1 && incO == 1 {
            let rawL = UnsafeRawPointer(lhs)
            let rawR = UnsafeRawPointer(rhs)
            let rawO = UnsafeMutableRawPointer(out)
            let one = SIMD8<Float32>(repeating: 1.0)
            while idx + 8 <= length {
                let off = idx &* MemoryLayout<Float32>.stride
                let vl = rawL.loadUnaligned(fromByteOffset: off, as: SIMD8<Float32>.self)
                let vr = rawR.loadUnaligned(fromByteOffset: off, as: SIMD8<Float32>.self)
                let res = SIMD8<Float32>.zero.replacing(with: one, where: vecPred(vl, vr))
                rawO.storeBytes(of: res, toByteOffset: off, as: SIMD8<Float32>.self)
                idx += 8
            }
        }
        while idx < length {
            out[idx * incO] = scalarPred(lhs[idx * incL], rhs[idx * incR]) ? 1.0 : 0.0
            idx += 1
        }
    }

    @inlinable @inline(__always) @_transparent
    package static func _maskScalar32(
        lhs: UnsafePointer<Float32>, incL: Int,
        scalar: Float32,
        out: UnsafeMutablePointer<Float32>, incO: Int,
        length: Int,
        vecPred: (SIMD8<Float32>, SIMD8<Float32>) -> SIMDMask<SIMD8<Float32>.MaskStorage>,
        scalarPred: (Float32, Float32) -> Bool
    ) {
        guard length > 0 else { return }
        var idx = 0
        if incL == 1 && incO == 1 {
            let rawL = UnsafeRawPointer(lhs)
            let rawO = UnsafeMutableRawPointer(out)
            let vr = SIMD8<Float32>(repeating: scalar)
            let one = SIMD8<Float32>(repeating: 1.0)
            while idx + 8 <= length {
                let off = idx &* MemoryLayout<Float32>.stride
                let vl = rawL.loadUnaligned(fromByteOffset: off, as: SIMD8<Float32>.self)
                let res = SIMD8<Float32>.zero.replacing(with: one, where: vecPred(vl, vr))
                rawO.storeBytes(of: res, toByteOffset: off, as: SIMD8<Float32>.self)
                idx += 8
            }
        }
        while idx < length {
            out[idx * incO] = scalarPred(lhs[idx * incL], scalar) ? 1.0 : 0.0
            idx += 1
        }
    }

    @inlinable
    public static func CompareEQ(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        _maskBinary32(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length, vecPred: { $0 .== $1 }, scalarPred: { $0 == $1 })
    }

    @inlinable
    public static func CompareNE(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        _maskBinary32(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length, vecPred: { .!($0 .== $1) }, scalarPred: { $0 != $1 })
    }

    @inlinable
    public static func CompareLT(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        _maskBinary32(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length, vecPred: { $0 .< $1 }, scalarPred: { $0 < $1 })
    }

    @inlinable
    public static func CompareLE(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        _maskBinary32(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length, vecPred: { $0 .<= $1 }, scalarPred: { $0 <= $1 })
    }

    @inlinable
    public static func CompareGT(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        _maskBinary32(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length, vecPred: { $0 .> $1 }, scalarPred: { $0 > $1 })
    }

    @inlinable
    public static func CompareGE(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        _maskBinary32(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length, vecPred: { $0 .>= $1 }, scalarPred: { $0 >= $1 })
    }

    @inlinable
    public static func CompareEQ(lhs: UnsafePointer<Float32>, inc incL: Int, scalar: Float32, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        _maskScalar32(lhs: lhs, incL: incL, scalar: scalar, out: out, incO: incO, length: length, vecPred: { $0 .== $1 }, scalarPred: { $0 == $1 })
    }

    @inlinable
    public static func CompareNE(lhs: UnsafePointer<Float32>, inc incL: Int, scalar: Float32, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        _maskScalar32(lhs: lhs, incL: incL, scalar: scalar, out: out, incO: incO, length: length, vecPred: { .!($0 .== $1) }, scalarPred: { $0 != $1 })
    }

    @inlinable
    public static func CompareLT(lhs: UnsafePointer<Float32>, inc incL: Int, scalar: Float32, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        _maskScalar32(lhs: lhs, incL: incL, scalar: scalar, out: out, incO: incO, length: length, vecPred: { $0 .< $1 }, scalarPred: { $0 < $1 })
    }

    @inlinable
    public static func CompareLE(lhs: UnsafePointer<Float32>, inc incL: Int, scalar: Float32, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        _maskScalar32(lhs: lhs, incL: incL, scalar: scalar, out: out, incO: incO, length: length, vecPred: { $0 .<= $1 }, scalarPred: { $0 <= $1 })
    }

    @inlinable
    public static func CompareGT(lhs: UnsafePointer<Float32>, inc incL: Int, scalar: Float32, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        _maskScalar32(lhs: lhs, incL: incL, scalar: scalar, out: out, incO: incO, length: length, vecPred: { $0 .> $1 }, scalarPred: { $0 > $1 })
    }

    @inlinable
    public static func CompareGE(lhs: UnsafePointer<Float32>, inc incL: Int, scalar: Float32, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        _maskScalar32(lhs: lhs, incL: incL, scalar: scalar, out: out, incO: incO, length: length, vecPred: { $0 .>= $1 }, scalarPred: { $0 >= $1 })
    }

    @inlinable
    public static func LogicalAnd(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        _maskBinary32(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length,
                      vecPred: { .!($0 .== SIMD8<Float32>.zero) .& .!($1 .== SIMD8<Float32>.zero) },
                      scalarPred: { ($0 != 0.0) && ($1 != 0.0) })
    }

    @inlinable
    public static func LogicalOr(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        _maskBinary32(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length,
                      vecPred: { .!($0 .== SIMD8<Float32>.zero) .| .!($1 .== SIMD8<Float32>.zero) },
                      scalarPred: { ($0 != 0.0) || ($1 != 0.0) })
    }

    @inlinable
    public static func LogicalXor(lhs: UnsafePointer<Float32>, inc incL: Int, rhs: UnsafePointer<Float32>, inc incR: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        _maskBinary32(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length,
                      vecPred: { .!($0 .== SIMD8<Float32>.zero) .^ .!($1 .== SIMD8<Float32>.zero) },
                      scalarPred: { ($0 != 0.0) != ($1 != 0.0) })
    }

    @inlinable
    public static func LogicalNot(x: UnsafePointer<Float32>, inc incX: Int, out: UnsafeMutablePointer<Float32>, inc incO: Int, length: Int) {
        guard length > 0 else { return }
        var idx = 0
        if incX == 1 && incO == 1 {
            let rawX = UnsafeRawPointer(x)
            let rawO = UnsafeMutableRawPointer(out)
            let one = SIMD8<Float32>(repeating: 1.0)
            let zero = SIMD8<Float32>.zero
            while idx + 8 <= length {
                let off = idx &* MemoryLayout<Float32>.stride
                let vx = rawX.loadUnaligned(fromByteOffset: off, as: SIMD8<Float32>.self)
                let res = zero.replacing(with: one, where: vx .== zero)
                rawO.storeBytes(of: res, toByteOffset: off, as: SIMD8<Float32>.self)
                idx += 8
            }
        }
        while idx < length {
            out[idx * incO] = (x[idx * incX] == 0.0) ? 1.0 : 0.0
            idx += 1
        }
    }
}

// MARK: - Float64 SIMD4 Comparison & Logical Kernels

extension Float64 {
    @inlinable @inline(__always) @_transparent
    package static func _maskBinary64(
        lhs: UnsafePointer<Float64>, incL: Int,
        rhs: UnsafePointer<Float64>, incR: Int,
        out: UnsafeMutablePointer<Float64>, incO: Int,
        length: Int,
        vecPred: (SIMD4<Float64>, SIMD4<Float64>) -> SIMDMask<SIMD4<Float64>.MaskStorage>,
        scalarPred: (Float64, Float64) -> Bool
    ) {
        guard length > 0 else { return }
        var idx = 0
        if incL == 1 && incR == 1 && incO == 1 {
            let rawL = UnsafeRawPointer(lhs)
            let rawR = UnsafeRawPointer(rhs)
            let rawO = UnsafeMutableRawPointer(out)
            let one = SIMD4<Float64>(repeating: 1.0)
            while idx + 4 <= length {
                let off = idx &* MemoryLayout<Float64>.stride
                let vl = rawL.loadUnaligned(fromByteOffset: off, as: SIMD4<Float64>.self)
                let vr = rawR.loadUnaligned(fromByteOffset: off, as: SIMD4<Float64>.self)
                let res = SIMD4<Float64>.zero.replacing(with: one, where: vecPred(vl, vr))
                rawO.storeBytes(of: res, toByteOffset: off, as: SIMD4<Float64>.self)
                idx += 4
            }
        }
        while idx < length {
            out[idx * incO] = scalarPred(lhs[idx * incL], rhs[idx * incR]) ? 1.0 : 0.0
            idx += 1
        }
    }

    @inlinable @inline(__always) @_transparent
    package static func _maskScalar64(
        lhs: UnsafePointer<Float64>, incL: Int,
        scalar: Float64,
        out: UnsafeMutablePointer<Float64>, incO: Int,
        length: Int,
        vecPred: (SIMD4<Float64>, SIMD4<Float64>) -> SIMDMask<SIMD4<Float64>.MaskStorage>,
        scalarPred: (Float64, Float64) -> Bool
    ) {
        guard length > 0 else { return }
        var idx = 0
        if incL == 1 && incO == 1 {
            let rawL = UnsafeRawPointer(lhs)
            let rawO = UnsafeMutableRawPointer(out)
            let vr = SIMD4<Float64>(repeating: scalar)
            let one = SIMD4<Float64>(repeating: 1.0)
            while idx + 4 <= length {
                let off = idx &* MemoryLayout<Float64>.stride
                let vl = rawL.loadUnaligned(fromByteOffset: off, as: SIMD4<Float64>.self)
                let res = SIMD4<Float64>.zero.replacing(with: one, where: vecPred(vl, vr))
                rawO.storeBytes(of: res, toByteOffset: off, as: SIMD4<Float64>.self)
                idx += 4
            }
        }
        while idx < length {
            out[idx * incO] = scalarPred(lhs[idx * incL], scalar) ? 1.0 : 0.0
            idx += 1
        }
    }

    @inlinable
    public static func CompareEQ(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        _maskBinary64(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length, vecPred: { $0 .== $1 }, scalarPred: { $0 == $1 })
    }

    @inlinable
    public static func CompareNE(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        _maskBinary64(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length, vecPred: { .!($0 .== $1) }, scalarPred: { $0 != $1 })
    }

    @inlinable
    public static func CompareLT(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        _maskBinary64(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length, vecPred: { $0 .< $1 }, scalarPred: { $0 < $1 })
    }

    @inlinable
    public static func CompareLE(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        _maskBinary64(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length, vecPred: { $0 .<= $1 }, scalarPred: { $0 <= $1 })
    }

    @inlinable
    public static func CompareGT(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        _maskBinary64(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length, vecPred: { $0 .> $1 }, scalarPred: { $0 > $1 })
    }

    @inlinable
    public static func CompareGE(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        _maskBinary64(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length, vecPred: { $0 .>= $1 }, scalarPred: { $0 >= $1 })
    }

    @inlinable
    public static func CompareEQ(lhs: UnsafePointer<Float64>, inc incL: Int, scalar: Float64, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        _maskScalar64(lhs: lhs, incL: incL, scalar: scalar, out: out, incO: incO, length: length, vecPred: { $0 .== $1 }, scalarPred: { $0 == $1 })
    }

    @inlinable
    public static func CompareNE(lhs: UnsafePointer<Float64>, inc incL: Int, scalar: Float64, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        _maskScalar64(lhs: lhs, incL: incL, scalar: scalar, out: out, incO: incO, length: length, vecPred: { .!($0 .== $1) }, scalarPred: { $0 != $1 })
    }

    @inlinable
    public static func CompareLT(lhs: UnsafePointer<Float64>, inc incL: Int, scalar: Float64, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        _maskScalar64(lhs: lhs, incL: incL, scalar: scalar, out: out, incO: incO, length: length, vecPred: { $0 .< $1 }, scalarPred: { $0 < $1 })
    }

    @inlinable
    public static func CompareLE(lhs: UnsafePointer<Float64>, inc incL: Int, scalar: Float64, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        _maskScalar64(lhs: lhs, incL: incL, scalar: scalar, out: out, incO: incO, length: length, vecPred: { $0 .<= $1 }, scalarPred: { $0 <= $1 })
    }

    @inlinable
    public static func CompareGT(lhs: UnsafePointer<Float64>, inc incL: Int, scalar: Float64, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        _maskScalar64(lhs: lhs, incL: incL, scalar: scalar, out: out, incO: incO, length: length, vecPred: { $0 .> $1 }, scalarPred: { $0 > $1 })
    }

    @inlinable
    public static func CompareGE(lhs: UnsafePointer<Float64>, inc incL: Int, scalar: Float64, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        _maskScalar64(lhs: lhs, incL: incL, scalar: scalar, out: out, incO: incO, length: length, vecPred: { $0 .>= $1 }, scalarPred: { $0 >= $1 })
    }

    @inlinable
    public static func LogicalAnd(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        _maskBinary64(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length,
                      vecPred: { .!($0 .== SIMD4<Float64>.zero) .& .!($1 .== SIMD4<Float64>.zero) },
                      scalarPred: { ($0 != 0.0) && ($1 != 0.0) })
    }

    @inlinable
    public static func LogicalOr(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        _maskBinary64(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length,
                      vecPred: { .!($0 .== SIMD4<Float64>.zero) .| .!($1 .== SIMD4<Float64>.zero) },
                      scalarPred: { ($0 != 0.0) || ($1 != 0.0) })
    }

    @inlinable
    public static func LogicalXor(lhs: UnsafePointer<Float64>, inc incL: Int, rhs: UnsafePointer<Float64>, inc incR: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        _maskBinary64(lhs: lhs, incL: incL, rhs: rhs, incR: incR, out: out, incO: incO, length: length,
                      vecPred: { .!($0 .== SIMD4<Float64>.zero) .^ .!($1 .== SIMD4<Float64>.zero) },
                      scalarPred: { ($0 != 0.0) != ($1 != 0.0) })
    }

    @inlinable
    public static func LogicalNot(x: UnsafePointer<Float64>, inc incX: Int, out: UnsafeMutablePointer<Float64>, inc incO: Int, length: Int) {
        guard length > 0 else { return }
        var idx = 0
        if incX == 1 && incO == 1 {
            let rawX = UnsafeRawPointer(x)
            let rawO = UnsafeMutableRawPointer(out)
            let one = SIMD4<Float64>(repeating: 1.0)
            let zero = SIMD4<Float64>.zero
            while idx + 4 <= length {
                let off = idx &* MemoryLayout<Float64>.stride
                let vx = rawX.loadUnaligned(fromByteOffset: off, as: SIMD4<Float64>.self)
                let res = zero.replacing(with: one, where: vx .== zero)
                rawO.storeBytes(of: res, toByteOffset: off, as: SIMD4<Float64>.self)
                idx += 4
            }
        }
        while idx < length {
            out[idx * incO] = (x[idx * incX] == 0.0) ? 1.0 : 0.0
            idx += 1
        }
    }
}
