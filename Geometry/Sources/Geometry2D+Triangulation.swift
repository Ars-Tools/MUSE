//
//  Geometry2D+Triangulation.swift
//  MUSE — 2D Volumetric Triangular Mesh (pure geometry for FEM/FVM/Quadrature)
//
import Foundation
import simd

extension Geometry2D {
    /// Tagged boundary edge referencing vertex indices `(i0, i1)` oriented CCW (outward normal to the right).
    public struct BoundaryEdge: Sendable, Hashable {
        public let i0: UInt32
        public let i1: UInt32
        public let tag: Int

        @inlinable
        public init(i0: UInt32, i1: UInt32, tag: Int = 0) {
            self.i0 = i0
            self.i1 = i1
            self.tag = tag
        }
    }

    /// 2D volumetric triangular mesh with vertices, CCW triangle indices, and tagged boundary edges.
    public struct Triangulation: Sendable, Hashable {
        public var vertices: Array<SIMD2<Float64>>
        public var triangles: Array<SIMD3<UInt32>>
        public var boundaryEdges: Array<BoundaryEdge>

        public init(vertices: Array<SIMD2<Float64>>,
                    triangles: Array<SIMD3<UInt32>>,
                    boundaryEdges: Array<BoundaryEdge>? = nil) {
            self.vertices = vertices
            self.triangles = triangles
            switch boundaryEdges {
            case .some(let edges):
                self.boundaryEdges = edges
            case .none:
                self.boundaryEdges = Self.extractBoundaryEdges(triangles: triangles)
            }
        }

        @inlinable
        public var vertexCount: Int { vertices.count }

        @inlinable
        public var elementCount: Int { triangles.count }

        public var totalArea: Float64 {
            triangles.reduce(0.0) { acc, t in
                let v0 = vertices[Int(t.x)]
                let v1 = vertices[Int(t.y)]
                let v2 = vertices[Int(t.z)]
                let e1 = v1 - v0
                let e2 = v2 - v0
                return fma(0.5, abs(fma(e1.x, e2.y, -e1.y * e2.x)), acc)
            }
        }

        /// Automatically detect boundary edges (directed edges appearing in only 1 triangle).
        public static func extractBoundaryEdges(triangles: Array<SIMD3<UInt32>>, defaultTag: Int = 0) -> Array<BoundaryEdge> {
            struct UndirectedEdge: Hashable {
                let lo: UInt32
                let hi: UInt32
                init(_ a: UInt32, _ b: UInt32) {
                    self.lo = min(a, b)
                    self.hi = max(a, b)
                }
            }
            var counts: Dictionary<UndirectedEdge, (count: Int, directed: (UInt32, UInt32))> = [:]
            counts.reserveCapacity(triangles.count * 2)
            for t in triangles {
                let edges = [(t.x, t.y), (t.y, t.z), (t.z, t.x)]
                for (a, b) in edges {
                    let key = UndirectedEdge(a, b)
                    if var entry = counts[key] {
                        entry.count += 1
                        counts[key] = entry
                    } else {
                        counts[key] = (1, (a, b))
                    }
                }
            }
            var result: Array<BoundaryEdge> = []
            for entry in counts.values where entry.count == 1 {
                result.append(BoundaryEdge(i0: entry.directed.0, i1: entry.directed.1, tag: defaultTag))
            }
            return result
        }

        /// Locate the triangle containing `point` and return `(triangleIndex, barycentricWeights)`.
        /// Falls back to nearest triangle centroid if slightly outside due to floating-point rounding.
        public func locate(_ point: SIMD2<Float64>, tolerance: Float64 = 1e-9) -> (element: Int, weights: SIMD3<Float64>)? {
            guard !triangles.isEmpty else { return nil }
            var bestIdx = -1
            var bestMinBary = -Float64.infinity
            var bestWeights = SIMD3<Float64>.zero

            for (idx, t) in triangles.enumerated() {
                let v0 = vertices[Int(t.x)]
                let v1 = vertices[Int(t.y)]
                let v2 = vertices[Int(t.z)]
                let e1 = v1 - v0
                let e2 = v2 - v0
                let det = fma(e1.x, e2.y, -e1.y * e2.x)
                guard abs(det) > 1e-18 else { continue }
                let invDet = 1.0 / det
                let d = point - v0
                let w1 = fma(d.x, e2.y, -d.y * e2.x) * invDet
                let w2 = fma(e1.x, d.y, -e1.y * d.x) * invDet
                let w0 = 1.0 - w1 - w2
                let minW = min(w0, min(w1, w2))
                if minW >= -tolerance {
                    return (idx, SIMD3(w0, w1, w2))
                }
                if minW > bestMinBary {
                    bestMinBary = minW
                    bestIdx = idx
                    bestWeights = SIMD3(w0, w1, w2)
                }
            }
            return bestIdx >= 0 ? (bestIdx, bestWeights) : nil
        }

        /// Structured triangular mesh on axis-aligned rectangle `[min, max]`.
        /// Boundary tags: `0: -X (left), 1: +X (right), 2: -Y (bottom), 3: +Y (top)`.
        public static func rectangle(min lo: SIMD2<Float64>,
                                     max hi: SIMD2<Float64>,
                                     nx: Int,
                                     ny: Int) -> Self {
            let sx = max(1, nx)
            let sy = max(1, ny)
            var verts: Array<SIMD2<Float64>> = []
            verts.reserveCapacity((sx + 1) * (sy + 1))
            let span = hi - lo
            for iy in 0...sy {
                let ty = Float64(iy) / Float64(sy)
                let y = fma(span.y, ty, lo.y)
                for ix in 0...sx {
                    let tx = Float64(ix) / Float64(sx)
                    let x = fma(span.x, tx, lo.x)
                    verts.append(SIMD2(x, y))
                }
            }

            let rowStride = UInt32(sx + 1)
            var tris: Array<SIMD3<UInt32>> = []
            tris.reserveCapacity(sx * sy * 2)
            for iy in 0..<sy {
                for ix in 0..<sx {
                    let p00 = UInt32(iy) * rowStride + UInt32(ix)
                    let p10 = p00 + 1
                    let p01 = p00 + rowStride
                    let p11 = p01 + 1
                    switch (ix + iy) & 1 {
                    case 0:
                        tris.append(SIMD3(p00, p10, p11))
                        tris.append(SIMD3(p00, p11, p01))
                    default:
                        tris.append(SIMD3(p00, p10, p01))
                        tris.append(SIMD3(p10, p11, p01))
                    }
                }
            }

            var bEdges: Array<BoundaryEdge> = []
            bEdges.reserveCapacity(2 * (sx + sy))
            for ix in 0..<sx {
                let a = UInt32(ix)
                bEdges.append(BoundaryEdge(i0: a, i1: a + 1, tag: 2))
            }
            for iy in 0..<sy {
                let a = UInt32(iy) * rowStride + UInt32(sx)
                bEdges.append(BoundaryEdge(i0: a, i1: a + rowStride, tag: 1))
            }
            for ix in stride(from: sx, to: 0, by: -1) {
                let a = UInt32(sy) * rowStride + UInt32(ix)
                bEdges.append(BoundaryEdge(i0: a, i1: a - 1, tag: 3))
            }
            for iy in stride(from: sy, to: 0, by: -1) {
                let a = UInt32(iy) * rowStride
                bEdges.append(BoundaryEdge(i0: a, i1: a - rowStride, tag: 0))
            }
            return Self(vertices: verts, triangles: tris, boundaryEdges: bEdges)
        }

        /// Structured triangular mesh on rectangle `[min, max]` with edge length <= `maxEdgeLength`.
        public static func rectangle(min lo: SIMD2<Float64>,
                                     max hi: SIMD2<Float64>,
                                     maxEdgeLength: Float64) -> Self {
            let size = hi - lo
            let nx = max(1, Int(ceil(size.x / max(maxEdgeLength, 1e-9))))
            let ny = max(1, Int(ceil(size.y / max(maxEdgeLength, 1e-9))))
            return rectangle(min: lo, max: hi, nx: nx, ny: ny)
        }

        /// Structured triangular mesh on a circular disk of radius `radius` centered at `center`.
        /// Outer boundary edges carry tag `0`.
        public static func disk(center: SIMD2<Float64> = .zero,
                                radius: Float64,
                                radialRings: Int = 8,
                                angularSegments: Int = 32) -> Self {
            let nr = max(1, radialRings)
            let na = max(6, angularSegments)
            var verts: Array<SIMD2<Float64>> = [center]
            verts.reserveCapacity(1 + nr * na)

            for ir in 1...nr {
                let r = radius * Float64(ir) / Float64(nr)
                for ia in 0..<na {
                    let th = 2.0 * .pi * Float64(ia) / Float64(na)
                    verts.append(fma(SIMD2(cos(th), sin(th)), SIMD2(repeating: r), center))
                }
            }

            var tris: Array<SIMD3<UInt32>> = []
            tris.reserveCapacity(na + (nr - 1) * na * 2)
            for ia in 0..<na {
                let a = UInt32(1 + ia)
                let b = UInt32(1 + (ia + 1) % na)
                tris.append(SIMD3(0, a, b))
            }
            for ir in 1..<nr {
                let inner = UInt32(1 + (ir - 1) * na)
                let outer = UInt32(1 + ir * na)
                for ia in 0..<na {
                    let next = UInt32((ia + 1) % na)
                    let c = UInt32(ia)
                    tris.append(SIMD3(inner + c, outer + c, outer + next))
                    tris.append(SIMD3(inner + c, outer + next, inner + next))
                }
            }

            let outerBase = UInt32(1 + (nr - 1) * na)
            let bEdges = (0..<na).map { ia in
                BoundaryEdge(i0: outerBase + UInt32(ia),
                             i1: outerBase + UInt32((ia + 1) % na),
                             tag: 0)
            }
            return Self(vertices: verts, triangles: tris, boundaryEdges: bEdges)
        }
    }
}
