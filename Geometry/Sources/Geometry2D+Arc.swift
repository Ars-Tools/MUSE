//
//  Geometry2D+Arc.swift
//  MUSE
//
import func simd.abs
import func simd.simd_mix
import func simd.__sincospi_stret
import typealias Accelerate.vDSP

extension Geometry2D {
    public struct Arc: Sendable, Hashable {
        public let centre: SIMD2<Float32>   // 8 bytes
        public let radian: SIMD2<Float32>   // 8 bytes, turns in [0, 1)
        public let radius: Float32          // 4 bytes (<= 24-byte existential container)

        @inlinable
        public init(centre: SIMD2<Float32>, radian: SIMD2<Float32>, radius: Float32) {
            self.centre = centre
            self.radian = radian
            self.radius = radius
        }

        @inlinable
        public init(x: Float32, y: Float32, r: Float32, θ: ClosedRange<Float32>) {
            self.centre = .init(x, y)
            self.radius = r
            self.radian = .init(θ.lowerBound, θ.upperBound)
        }
    }
}

extension Geometry2D.Arc: Geometry2D.Edge {
    @inlinable@inline(__always)@_transparent
    public var length: Float64 {
        Float64(radius * abs(radian.y - radian.x)) * 2.0 * .pi
    }

    @inline(__always)
    public func refine(for count: Int) -> Array<Self> {
        let anchor = vDSP.ramp(in: ClosedRange<Float32>(uncheckedBounds: (radian.x, radian.y)), count: count + 1)
        return zip(anchor.dropLast(), anchor.dropFirst()).map {
            .init(centre: centre, radian: .init($0, $1), radius: radius)
        }
    }

    @inlinable@inline(__always)@_transparent
    public func anchors(for count: Int) -> Array<Float64> {
        vDSP.ramp(in: 0...1, count: count)
    }

    @inlinable@inline(__always)@_transparent
    public func sample(at τ: Float64) -> Geometry2D.Sample {
        let e = __sincospi_stret(2.0 * simd_mix(Float64(radian.x), Float64(radian.y), τ))
        let r = SIMD2<Float64>(e.__cosval, e.__sinval) * Float64(radius)
        let ω = 2.0 * .pi * Float64(radian.y - radian.x)
        return .init(
            r + SIMD2<Float64>(centre),
            SIMD2<Float64>(-r.y,  r.x) * ω,
            SIMD2<Float64>(-r.x, -r.y) * (ω * ω)
        )
    }

    @inlinable@inline(__always)
    public var revered: Self {
        .init(centre: centre, radian: .init(radian.y, radian.x), radius: radius)
    }
}
