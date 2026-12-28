//
//  Geometry3DTests.swift
//  MUSE
//
import Foundation
import Testing
import simd
import Geometry

private protocol TestSpace3D: Geometry where Vector == SIMD3<Float64> {}
extension Geometry3D: TestSpace3D {}

@Suite("MUSE.Geometry 3D Tests")
struct Geometry3DTestCases {

    @Test("Inline existential container footprint (<= 24 bytes) and Tri sampling")
    func triSamplingAndSize() {
        #expect(MemoryLayout<Geometry3D.Tri<Array<SIMD3<Float32>>>>.size <= 24)
        let tri = Geometry3D.Tri(x₀: .zero, x₁: SIMD3(1, 0, 0), x₂: SIMD3(0, 1, 0))
        let s = tri.sample(at: SIMD2(0.25, 0.5))
        #expect(s.position == SIMD3<Float64>(0.25, 0.5, 0.0))
        #expect(s.normal == SIMD3<Float64>(0.0, 0.0, 1.0))
        #expect(abs(tri.area - 0.5) < 1e-12)
    }

    @Test("3D Surface Mesh primitives, refinement, transforms, and Wavefront OBJ loader")
    func surfaceMeshAndOBJ() throws {
        let box = Geometry3D.Mesh.box(center: .zero, size: SIMD3(2, 3, 4), maxEdgeLength: 1.0)
        #expect(abs(box.surfaceArea - 52.0) < 1e-12)
        for tri in box.triangles {
            #expect(simd.dot(tri.centroid, tri.normal) > 0)
        }

        let sphere = Geometry3D.Mesh.sphere(radius: 1.5, maxEdgeLength: 0.5, equalArea: true)
        #expect(abs(sphere.surfaceArea - 4.0 * .pi * 2.25) < 1e-10)
        #expect(sphere.maxEdgeLength <= 0.65)

        let uvSph = Geometry3D.Mesh.uvSphere(radius: 1.0, maxEdgeLength: 0.25)
        #expect(abs(uvSph.surfaceArea - 4.0 * .pi) / (4.0 * .pi) < 2.5e-2)

        let cyl = Geometry3D.Mesh.cylinder(radius: 1.0, height: 2.0, radialSegments: 32, heightSegments: 4, capped: true)
        let exactCylArea = 2.0 * .pi * 1.0 * 2.0 + 2.0 * .pi * 1.0
        #expect(abs(cyl.surfaceArea - exactCylArea) / exactCylArea < 1e-2)

        let torus = Geometry3D.Mesh.parametric(uRange: 0...(2 * .pi), vRange: 0...(2 * .pi),
                                               nu: 24, nv: 12, wrapU: true, wrapV: true) { u, v in
            let R = 1.0, r = 0.3
            return SIMD3((R + r * cos(v)) * cos(u), (R + r * cos(v)) * sin(u), r * sin(v))
        }
        let torusAreaExact = 4.0 * .pi * .pi * 1.0 * 0.3
        #expect(abs(torus.surfaceArea - torusAreaExact) / torusAreaExact < 3.0e-2)

        let refined = Geometry3D.Mesh.box(size: SIMD3(1, 1, 1)).refined(maxEdgeLength: 0.4)
        #expect(refined.maxEdgeLength <= 0.4)
        #expect(abs(refined.surfaceArea - 6.0) < 1e-12)

        let rotated = box.rotated(angle: .pi / 2, axis: SIMD3(0, 0, 1)).translated(by: SIMD3(1, 2, 3))
        #expect(abs(rotated.surfaceArea - 52.0) < 1e-12)
        #expect(simd.length(rotated.centroid - SIMD3(1, 2, 3)) < 1e-12)

        let objText = """
        # Quad + negative-index triangle
        v 0 0 0
        v 1 0 0
        v 1 1 0
        v 0 1 0
        f 1/1/1 2/2/1 3/3/1 4/4/1
        """
        let parsed = try Geometry3D.Mesh.parseOBJ(objText)
        #expect(parsed.triangleCount == 2)
        #expect(abs(parsed.surfaceArea - 1.0) < 1e-12)
    }

    @Test("3D TetrahedralMesh: Kuhn box, smooth sphere, cylinder, L-room & sloped ceiling extrusion, conformity, and locate")
    func tetrahedralMeshesAndExtrusion() {
        // 1) Kuhn box
        let boxTet = Geometry3D.TetrahedralMesh.box(min: SIMD3(0, 0, 0), max: SIMD3(2, 1.5, 1.2), nx: 4, ny: 3, nz: 2)
        #expect(abs(boxTet.totalVolume - 3.6) < 1e-12)
        #expect(Set(boxTet.boundaryFaces.map(\.tag)) == [0, 1, 2, 3, 4, 5])
        if let hit = boxTet.locate(SIMD3(0.7, 0.8, 0.5)) {
            let tet = boxTet.element(at: hit.element)
            #expect(simd.distance(tet.point(barycentric: hit.weights), SIMD3(0.7, 0.8, 0.5)) < 1e-12)
        } else {
            Issue.record("Expected interior point in boxTet to be located")
        }

        // 2) Smooth analytical cube-to-sphere tetrahedral mesh
        let sphereTet = Geometry3D.TetrahedralMesh.sphere(radius: 1.0, divisions: 8)
        let exactSphereVol = (4.0 / 3.0) * .pi
        #expect(abs(sphereTet.totalVolume - exactSphereVol) / exactSphereVol < 2.5e-2)
        for idx in 0..<sphereTet.elementCount {
            #expect(sphereTet.element(at: idx).signedVolume > 0)
        }
        for v in sphereTet.boundaryMesh.vertices {
            #expect(abs(simd.length(v) - 1.0) < 1e-12)
        }

        // 3) Extruded L-shaped room & sloped-ceiling room: 100% conforming face diagonals
        let lRoom = Geometry3D.TetrahedralMesh.lShapedRoom(width: 1.0, depth: 0.9,
                                                           cutoutWidth: 0.45, cutoutDepth: 0.4,
                                                           height: 0.7,
                                                           maxEdgeLength: 0.2)
        let exactLVol = (1.0 * 0.9 - 0.45 * 0.4) * 0.7
        #expect(abs(lRoom.totalVolume - exactLVol) < 1e-9)
        #expect(Set(lRoom.boundaryFaces.map(\.tag)) == [0, 1, 2, 3, 4, 5, 6, 7])
        let autoL = Geometry3D.TetrahedralMesh.extractBoundaryFaces(vertices: lRoom.vertices, tetrahedra: lRoom.tetrahedra)
        #expect(autoL.count == lRoom.boundaryFaces.count)

        let floor = Geometry2D.Triangulation.rectangle(size: SIMD2(1.0, 0.8), maxEdgeLength: 0.2)
        let sloped = Geometry3D.TetrahedralMesh.extrude(
            floor,
            zBottom: { _ in 0.0 },
            zTop: { p in 0.6 + 0.3 * p.x }, // mean height = 0.75
            maxEdgeLength: 0.2
        )
        #expect(abs(sloped.totalVolume - 1.0 * 0.8 * 0.75) < 1e-9)
        let autoSloped = Geometry3D.TetrahedralMesh.extractBoundaryFaces(vertices: sloped.vertices, tetrahedra: sloped.tetrahedra)
        #expect(autoSloped.count == sloped.boundaryFaces.count)
    }
}
