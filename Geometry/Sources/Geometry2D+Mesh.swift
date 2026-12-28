//
//  Geometry2D+Mesh.swift
//  MUSE
//
import func Layout.product

extension Geometry2D {
    public enum Mesh {}
}

extension Geometry2D.Mesh {
    public static func Point(x: ClosedRange<Float32>, nx: Int,
                             y: ClosedRange<Float32>, ny: Int) -> Array<SIMD2<Float32>> {
        product(x.sample(count: nx), y.sample(count: ny)).map(SIMD2<Float32>.init(x:y:))
    }
}
