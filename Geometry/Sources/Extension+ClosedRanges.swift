//
//  Extension+ClosedRanges.swift
//  MUSE
//
import func simd.simd_mix

extension ClosedRange where Bound == Float32 {
    @inlinable
    public func sample(count: Int) -> Array<Float32> {
        guard count > 0 else { return [lowerBound] }
        let inv = Float32(1) / Float32(count)
        return (0...count).map {
            simd_mix(lowerBound, upperBound, Float32($0) * inv)
        }
    }
}

extension ClosedRange where Bound == Float64 {
    @inlinable
    public func sample(count: Int) -> Array<Float64> {
        guard count > 0 else { return [lowerBound] }
        let inv = Float64(1) / Float64(count)
        return (0...count).map {
            simd_mix(lowerBound, upperBound, Float64($0) * inv)
        }
    }
}
