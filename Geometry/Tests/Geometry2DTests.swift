//
//  Geometry2DTests.swift
//  MUSE
//
import Foundation
import Testing
import simd
@_exported import Geometry

// Verify downstream `protocol Space: Geometry` inheritance compiles cleanly without module/protocol shadowing ambiguity
private protocol TestSpace2D: Geometry where Vector == SIMD2<Float64> {}
extension Geometry2D: TestSpace2D {}

@Suite("MUSE.Geometry 2D Tests")
struct Geometry2DTestCases {

    @Test("Inline existential container footprint (<= 24 bytes) for Line and Arc")
    func inlineExistentialContainerSize() {
        #expect(MemoryLayout<Geometry2D.Line>.size <= 24)
        #expect(MemoryLayout<Geometry2D.Arc>.size <= 24)

        let line = Geometry2D.Line(pₛ: SIMD2(0, 0), pₜ: SIMD2(3, 4))
        #expect(abs(line.length - 5.0) < 1e-6)
        let mid = line.sample(at: 0.5)
        #expect(simd.distance(mid.position, SIMD2(1.5, 2.0)) < 1e-6)
        #expect(simd.distance(mid.normal, SIMD2(0.8, -0.6)) < 1e-6)

        // Quarter circle of radius 2 (θ in turns: 0...0.25 -> length = π)
        let arc = Geometry2D.Arc(x: 1, y: -1, r: 2, θ: 0...0.25)
        #expect(abs(arc.length - .pi) < 1e-6)
        let sArc = arc.sample(at: 0.5)
        #expect(abs(sArc.curvature + 0.5) < 1e-6 || abs(abs(sArc.curvature) - 0.5) < 1e-6)
    }

    @Test("2D Segment transforms, contours, grids, and polygonization")
    func segmentAndContourBuilders() {
        let seg = Geometry2D.Segment(p0: SIMD2(0, 0), p1: SIMD2(2, 0))
        #expect(abs(seg.length - 2.0) < 1e-12)
        #expect(simd.distance(seg.normal, SIMD2(0, -1)) < 1e-12)

        let rot = seg.rotated(by: .pi / 2).translated(by: SIMD2(1, 3))
        #expect(simd.distance(rot.p0, SIMD2(1, 3)) < 1e-12)
        #expect(simd.distance(rot.p1, SIMD2(1, 5)) < 1e-12)

        let circle = Geometry2D.Mesh.circle(radius: 1.5, segments: 64)
        let perim = circle.reduce(0.0) { $0 + $1.length }
        #expect(abs(perim - 3.0 * .pi) / (3.0 * .pi) < 2e-3)

        let ellipse = Geometry2D.Mesh.ellipse(radii: SIMD2(2.0, 1.0), maxEdgeLength: 0.2)
        let ellipsePerim = ellipse.reduce(0.0) { $0 + $1.length }
        let hEll = ((2.0 - 1.0) * (2.0 - 1.0)) / ((2.0 + 1.0) * (2.0 + 1.0))
        let ramanujan = .pi * 3.0 * (1.0 + (3.0 * hEll) / (10.0 + sqrt(4.0 - 3.0 * hEll)))
        #expect(abs(ellipsePerim - ramanujan) / ramanujan < 5e-3)
        #expect(ellipse.allSatisfy { $0.length <= 0.30 })

        let taggedRect = Geometry2D.Mesh.taggedRectangle(size: SIMD2(2, 1), maxEdgeLength: 0.5)
        #expect(Set(taggedRect.map(\.tag)) == [0, 1, 2, 3])

        let pts32 = Geometry2D.Mesh.Point(x: -1...1, nx: 4, y: 0...2, ny: 3)
        #expect(pts32.count == 5 * 4)

        let grid64 = Geometry2D.Mesh.grid(x: -1...1, nx: 5, y: -2...2, ny: 4)
        #expect(grid64.count == 20)
    }

    @Test("2D Triangulation: rectangle, disk, ring, L-shaped room, holed polygon CDT, and point location")
    func triangulationAndCDT() {
        // 1) Structured rectangle
        let rect = Geometry2D.Triangulation.rectangle(size: SIMD2(2.0, 1.5), maxEdgeLength: 0.25)
        #expect(abs(rect.totalArea - 3.0) < 1e-12)
        #expect(Set(rect.boundaryEdges.map(\.tag)) == [0, 1, 2, 3])
        if let loc = rect.locate(SIMD2(0.73, 0.41)) {
            let t = rect.triangles[loc.element]
            let recon = rect.vertices[Int(t.x)] * loc.weights.x
                      + rect.vertices[Int(t.y)] * loc.weights.y
                      + rect.vertices[Int(t.z)] * loc.weights.z
            #expect(simd.distance(recon, SIMD2(0.73, 0.41)) < 1e-12)
        } else {
            Issue.record("Expected point inside rectangle to be located")
        }

        // 2) Smooth analytical square-to-disk mesh (strictly positive CCW Jacobians)
        let disk = Geometry2D.Triangulation.disk(radius: 1.0, maxEdgeLength: 0.15)
        #expect(abs(disk.totalArea - .pi) / .pi < 5e-3)
        for t in disk.triangles {
            let v0 = disk.vertices[Int(t.x)]
            let v1 = disk.vertices[Int(t.y)]
            let v2 = disk.vertices[Int(t.z)]
            let det = (v1.x - v0.x) * (v2.y - v0.y) - (v1.y - v0.y) * (v2.x - v0.x)
            #expect(det > 0)
        }

        // 3) Annular ring
        let ring = Geometry2D.Triangulation.ring(innerRadius: 0.4, outerRadius: 1.0, maxEdgeLength: 0.1)
        let exactRing = .pi * (1.0 - 0.16)
        #expect(abs(ring.totalArea - exactRing) / exactRing < 1e-2)
        #expect(Set(ring.boundaryEdges.map(\.tag)) == [0, 1])

        // 4) L-shaped non-convex polygon
        let lRoom = Geometry2D.Triangulation.lShapedRoom(width: 2.0, depth: 1.6,
                                                         cutoutWidth: 0.8, cutoutDepth: 0.7,
                                                         maxEdgeLength: 0.15)
        #expect(abs(lRoom.totalArea - (2.0 * 1.6 - 0.8 * 0.7)) < 1e-9)
        #expect(Set(lRoom.boundaryEdges.map(\.tag)) == [0, 1, 2, 3, 4, 5])

        // 5) Polygon with interior hole
        let outer = [SIMD2<Float64>(0, 0), SIMD2(2, 0), SIMD2(2, 2), SIMD2(0, 2)]
        let hole  = [SIMD2<Float64>(0.8, 0.8), SIMD2(1.2, 0.8), SIMD2(1.2, 1.2), SIMD2(0.8, 1.2)]
        let holed = Geometry2D.Triangulation.polygon(outer, holes: [hole], maxEdgeLength: 0.15)
        #expect(abs(holed.totalArea - (4.0 - 0.16)) < 1e-9)
        #expect(Set(holed.boundaryEdges.map(\.tag)) == [0, 1, 2, 3, 4])

        // 6) Mixed Line + Arc D-shaped contour
        let dContour: Array<any Geometry2D.Edge> = [
            Geometry2D.Line(pₛ: SIMD2<Float32>(0, 1), pₜ: SIMD2<Float32>(0, -1)),
            Geometry2D.Arc(x: 0, y: 0, r: 1, θ: -0.25...0.25),
        ]
        let dMesh = Geometry2D.Triangulation.fromContour(dContour, maxEdgeLength: 0.12)
        #expect(abs(dMesh.totalArea - 0.5 * .pi) / (0.5 * .pi) < 1e-2)
        #expect(Set(dMesh.boundaryEdges.map(\.tag)) == [0, 1])

        // Reflection-safe negative scaling preserves positive orientation
        let reflected = holed.scaled(by: -1.5)
        #expect(abs(reflected.totalArea - (4.0 - 0.16) * 2.25) < 1e-9)
    }
}
