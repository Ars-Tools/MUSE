//
//  Simplex+Dunavant+Keast.swift
//  MUSE — Symmetric Simplex Cubature on 2D/3D Triangles (`Dunavant`) and 3D Tetrahedra (`Keast`)
//
import Geometry
import Numerics
import simd

// MARK: - 2D Triangle Symmetric Cubature (`Dunavant`)

/// Symmetric quadrature rule on the 2-simplex (triangle) exact up to polynomial `degree`.
///
/// - `barycentric[q] = SIMD3(λ0, λ1, λ2)` with `λ0 + λ1 + λ2 = 1`
/// - `uv[q] = SIMD2(λ1, λ2)` on the reference triangle `{ (u, v) : u >= 0, v >= 0, u + v <= 1 }`
/// - `weights[q]` are normalized so `∑_q weights[q] = 1` (`∫_T f dA = Area(T) * ∑_q weights[q] * f(x_q)`).
///   For raw reference-triangle integrals `∬_{T_ref} f(u, v) du dv` (where `Area(T_ref) = 1/2`), use `referenceWeights`.
public struct Dunavant: Sendable, Equatable {
    public let degree: Int
    public let barycentric: Array<SIMD3<Float64>>
    public let uv: Array<SIMD2<Float64>>
    public let weights: Array<Float64>

    @inlinable public var count: Int { weights.count }
    @inlinable public var referenceWeights: Array<Float64> { weights.map { 0.5 * $0 } }

    /// Constructs the minimal-point symmetric Dunavant rule of exactness >= `degree` (`degree >= 1`).
    /// Dispatches via `switch` across optimal 1, 3, 4, 6, 7, 12, and 16-point rules for `degree <= 8`,
    /// and Stroud conical `GaussJacobi(1, 0) × GaussLegendre` rules for arbitrary `degree > 8`.
    public init(degree requestedDegree: Int) {
        precondition(requestedDegree >= 1, "Dunavant degree must be >= 1")
        let built = Self.buildByDegree(requestedDegree)
        self.degree = built.degree
        self.barycentric = built.bary
        self.uv = built.bary.map { SIMD2($0.y, $0.z) }
        self.weights = built.weights
    }

    /// Constructs a canonical Dunavant rule by exact point count (`1, 3, 4, 6, 7, 12, 16`).
    public static func rule(points: Int) -> Self {
        switch points {
        case 1:  return Self(degree: 1)
        case 3:  return Self(degree: 2)
        case 4:  return Self(degree: 3)
        case 6:  return Self(degree: 4)
        case 7:  return Self(degree: 5)
        case 12: return Self(degree: 6)
        case 16: return Self(degree: 8)
        default:
            preconditionFailure("Unsupported Dunavant point count \(points); supported: 1, 3, 4, 6, 7, 12, 16")
        }
    }

    /// Exports reference `(u, v)` coordinates and unit-sum weights in `Float32` or `Float64`.
    public func referenceRule2D<Scalar: QuadratureReal>(as _: Scalar.Type = Scalar.self) -> QuadratureRule2D<Scalar> {
        QuadratureRule2D(
            points: uv.map { SIMD2<Scalar>(Scalar($0.x), Scalar($0.y)) },
            weights: referenceWeights.map { Scalar($0) }
        )
    }

    // MARK: - Integration Helpers (`Reference`, `2D`, `Geometry3D.Triangle`, `Face`, `Mesh`, `Triangulation`)

    /// Integrates `∬_{T_ref} f(u, v) du dv` over the reference triangle (`u >= 0, v >= 0, u + v <= 1`, area `1/2`).
    @inlinable
    public func integrateReference(_ integrand: (SIMD2<Float64>) -> Float64) -> Float64 {
        var sum = 0.0
        for q in 0..<weights.count {
            sum = fma(weights[q], integrand(uv[q]), sum)
        }
        return 0.5 * sum
    }

    /// Integrates `∫_T f(x) dA` over a 2D triangle `(v0, v1, v2)`.
    @inlinable
    public func integrate(
        v0: SIMD2<Float64>,
        v1: SIMD2<Float64>,
        v2: SIMD2<Float64>,
        integrand: (SIMD2<Float64>) -> Float64
    ) -> Float64 {
        let e1 = v1 - v0
        let e2 = v2 - v0
        let area = 0.5 * abs(fma(e1.x, e2.y, -e1.y * e2.x))
        var sum = 0.0
        for q in 0..<weights.count {
            let b = barycentric[q]
            let pt = v0 * b.x + v1 * b.y + v2 * b.z
            sum = fma(weights[q], integrand(pt), sum)
        }
        return area * sum
    }

    /// Integrates `∫_Ω f(x) dA` over all triangles of a `Geometry2D.Triangulation`.
    public func integrate(over mesh: Geometry2D.Triangulation, integrand: (SIMD2<Float64>) -> Float64) -> Float64 {
        var total = 0.0
        for t in mesh.triangles {
            total += integrate(v0: mesh.vertices[Int(t.x)],
                               v1: mesh.vertices[Int(t.y)],
                               v2: mesh.vertices[Int(t.z)],
                               integrand: integrand)
        }
        return total
    }

    /// Integrates a complex integrand over all triangles of a `Geometry2D.Triangulation`.
    @_disfavoredOverload
    public func integrate(over mesh: Geometry2D.Triangulation, integrand: (SIMD2<Float64>) -> Complex128) -> Complex128 {
        var total = Complex128.zero
        for t in mesh.triangles {
            let v0 = mesh.vertices[Int(t.x)]
            let v1 = mesh.vertices[Int(t.y)]
            let v2 = mesh.vertices[Int(t.z)]
            let e1 = v1 - v0
            let e2 = v2 - v0
            let area = 0.5 * abs(fma(e1.x, e2.y, -e1.y * e2.x))
            var local = Complex128.zero
            for q in 0..<weights.count {
                let b = barycentric[q]
                let pt = v0 * b.x + v1 * b.y + v2 * b.z
                local += integrand(pt) * Complex128(real: weights[q], imag: 0)
            }
            total += local * Complex128(real: area, imag: 0)
        }
        return total
    }

    /// Integrates `∫_T f(x) dA` over a flat 3D `Geometry3D.Triangle`.
    @inlinable
    public func integrate(over triangle: Geometry3D.Triangle, integrand: (SIMD3<Float64>) -> Float64) -> Float64 {
        var sum = 0.0
        for q in 0..<weights.count {
            let b = barycentric[q]
            let pt = triangle.v0 * b.x + triangle.v1 * b.y + triangle.v2 * b.z
            sum = fma(weights[q], integrand(pt), sum)
        }
        return triangle.area * sum
    }

    /// Integrates a complex integrand `∫_T f(x) dA` over a flat 3D `Geometry3D.Triangle`.
    @_disfavoredOverload
    @inlinable
    public func integrate(over triangle: Geometry3D.Triangle, integrand: (SIMD3<Float64>) -> Complex128) -> Complex128 {
        var sum = Complex128.zero
        for q in 0..<weights.count {
            let b = barycentric[q]
            let pt = triangle.v0 * b.x + triangle.v1 * b.y + triangle.v2 * b.z
            sum += integrand(pt) * Complex128(real: weights[q], imag: 0)
        }
        return sum * Complex128(real: triangle.area, imag: 0)
    }

    /// Integrates a vector-valued integrand `∫_T f(x) dA` over a flat 3D `Geometry3D.Triangle`.
    @_disfavoredOverload
    @inlinable
    public func integrate<V: SIMD>(over triangle: Geometry3D.Triangle, integrand: (SIMD3<Float64>) -> V) -> V where V.Scalar == Float64 {
        var sum = V.zero
        for q in 0..<weights.count {
            let b = barycentric[q]
            let pt = triangle.v0 * b.x + triangle.v1 * b.y + triangle.v2 * b.z
            sum += integrand(pt) * weights[q]
        }
        return sum * triangle.area
    }

    /// Integrates `∫_F f(sample) dA` over any `Geometry3D.Face` (including `Geometry3D.Tri` and curved faces via `sample.jacobian`).
    @inlinable
    public func integrate(over face: some Geometry3D.Face, integrand: (Geometry3D.Sample) -> Float64) -> Float64 {
        var sum = 0.0
        for q in 0..<weights.count {
            let sample = face.sample(at: uv[q])
            sum = fma(0.5 * weights[q] * sample.jacobian, integrand(sample), sum)
        }
        return sum
    }

    /// Integrates a complex integrand `∫_F f(sample) dA` over any `Geometry3D.Face`.
    @_disfavoredOverload
    @inlinable
    public func integrate(over face: some Geometry3D.Face, integrand: (Geometry3D.Sample) -> Complex128) -> Complex128 {
        var sum = Complex128.zero
        for q in 0..<weights.count {
            let sample = face.sample(at: uv[q])
            let scale = 0.5 * weights[q] * sample.jacobian
            sum += integrand(sample) * Complex128(real: scale, imag: 0)
        }
        return sum
    }

    /// Integrates `∫_S f(x) dA` over an entire 3D `Geometry3D.Mesh`.
    public func integrate(over mesh: Geometry3D.Mesh, integrand: (SIMD3<Float64>) -> Float64) -> Float64 {
        var total = 0.0
        for idx in mesh.indices {
            let tri = Geometry3D.Triangle(v0: mesh.vertices[Int(idx.x)],
                                          v1: mesh.vertices[Int(idx.y)],
                                          v2: mesh.vertices[Int(idx.z)])
            total += integrate(over: tri, integrand: integrand)
        }
        return total
    }

    /// Integrates a complex integrand `∫_S f(x) dA` over an entire 3D `Geometry3D.Mesh`.
    @_disfavoredOverload
    public func integrate(over mesh: Geometry3D.Mesh, integrand: (SIMD3<Float64>) -> Complex128) -> Complex128 {
        var total = Complex128.zero
        for idx in mesh.indices {
            let tri = Geometry3D.Triangle(v0: mesh.vertices[Int(idx.x)],
                                          v1: mesh.vertices[Int(idx.y)],
                                          v2: mesh.vertices[Int(idx.z)])
            total += integrate(over: tri, integrand: integrand)
        }
        return total
    }

    // MARK: - Orbit Expansion & Rule Dispatch (`switch`)

    private static func appendS3(weight: Float64, bary: inout Array<SIMD3<Float64>>, wts: inout Array<Float64>) {
        let third = 1.0 / 3.0
        bary.append(SIMD3(third, third, third))
        wts.append(weight)
    }

    private static func appendS21(a: Float64, weight: Float64, bary: inout Array<SIMD3<Float64>>, wts: inout Array<Float64>) {
        let b = 1.0 - 2.0 * a
        bary.append(SIMD3(b, a, a)); wts.append(weight)
        bary.append(SIMD3(a, b, a)); wts.append(weight)
        bary.append(SIMD3(a, a, b)); wts.append(weight)
    }

    private static func appendS111(a: Float64, b: Float64, weight: Float64, bary: inout Array<SIMD3<Float64>>, wts: inout Array<Float64>) {
        let c = 1.0 - a - b
        bary.append(SIMD3(a, b, c)); wts.append(weight)
        bary.append(SIMD3(a, c, b)); wts.append(weight)
        bary.append(SIMD3(b, a, c)); wts.append(weight)
        bary.append(SIMD3(b, c, a)); wts.append(weight)
        bary.append(SIMD3(c, a, b)); wts.append(weight)
        bary.append(SIMD3(c, b, a)); wts.append(weight)
    }

    private static func buildByDegree(_ requested: Int) -> (degree: Int, bary: Array<SIMD3<Float64>>, weights: Array<Float64>) {
        var bary = Array<SIMD3<Float64>>()
        var wts = Array<Float64>()

        switch requested {
        case 1:
            appendS3(weight: 1.0, bary: &bary, wts: &wts)
            return (1, bary, wts)

        case 2:
            appendS21(a: 1.0 / 6.0, weight: 1.0 / 3.0, bary: &bary, wts: &wts)
            return (2, bary, wts)

        case 3:
            bary.reserveCapacity(4); wts.reserveCapacity(4)
            appendS3(weight: -9.0 / 16.0, bary: &bary, wts: &wts)
            appendS21(a: 0.2, weight: 25.0 / 48.0, bary: &bary, wts: &wts)
            return (3, bary, wts)

        case 4:
            bary.reserveCapacity(6); wts.reserveCapacity(6)
            appendS21(a: 0.44594849091596445,  weight: 0.22338158967800981, bary: &bary, wts: &wts)
            appendS21(a: 0.091576213509771881, weight: 0.10995174365532356, bary: &bary, wts: &wts)
            return (4, bary, wts)

        case 5:
            bary.reserveCapacity(7); wts.reserveCapacity(7)
            let s15 = 15.0.squareRoot()
            appendS3(weight: 9.0 / 40.0, bary: &bary, wts: &wts)
            appendS21(a: (6.0 - s15) / 21.0, weight: (155.0 - s15) / 1200.0, bary: &bary, wts: &wts)
            appendS21(a: (6.0 + s15) / 21.0, weight: (155.0 + s15) / 1200.0, bary: &bary, wts: &wts)
            return (5, bary, wts)

        case 6:
            bary.reserveCapacity(12); wts.reserveCapacity(12)
            appendS21(a: 0.24928674517178631, weight: 0.11678627572493243,  bary: &bary, wts: &wts)
            appendS21(a: 0.06308901449136016, weight: 0.050844906369994405, bary: &bary, wts: &wts)
            appendS111(a: 0.31035245103316444, b: 0.05314504984541981, weight: 0.082851075619203254, bary: &bary, wts: &wts)
            return (6, bary, wts)

        case 7, 8:
            bary.reserveCapacity(16); wts.reserveCapacity(16)
            appendS3(weight: 0.14431560767840115, bary: &bary, wts: &wts)
            appendS21(a: 0.4592925882915071,   weight: 0.09509163427018455, bary: &bary, wts: &wts)
            appendS21(a: 0.17056930774818435,  weight: 0.10321737053419264, bary: &bary, wts: &wts)
            appendS21(a: 0.050547228315737769, weight: 0.03245849762189558, bary: &bary, wts: &wts)
            appendS111(a: 0.26311282963560068, b: 0.0083947774082615053, weight: 0.027230314173796781, bary: &bary, wts: &wts)
            return (8, bary, wts)

        default:
            // Stroud conical product rule for arbitrary high degree `2m - 1 >= requested`:
            // u = (1 - t1) / 2, v = (1 + t1)(1 + t2) / 4, where t1 ~ Jacobi(1, 0), t2 ~ Legendre
            let m = (requested + 2) / 2
            let gj1 = GaussJacobi(order: m, alpha: 1.0, beta: 0.0)
            let gl0 = GaussLegendre(order: m)
            bary.reserveCapacity(m * m)
            wts.reserveCapacity(m * m)
            for i in 0..<m {
                let u = 0.5 * (1.0 + gj1.nodes[i])
                let oneMinusU = 0.5 * (1.0 - gj1.nodes[i])
                let wi = gj1.weights[i]
                for j in 0..<m {
                    let v = 0.5 * (1.0 + gl0.nodes[j]) * oneMinusU
                    let l0 = max(0.0, 1.0 - u - v)
                    bary.append(SIMD3(l0, u, v))
                    wts.append(0.25 * wi * gl0.weights[j])
                }
            }
            return (2 * m - 1, bary, wts)
        }
    }
}

// MARK: - 3D Tetrahedral Symmetric Cubature (`Keast`)

/// Symmetric quadrature rule on the 3-simplex (tetrahedron) exact up to polynomial `degree`.
///
/// - `barycentric[q] = SIMD4(λ0, λ1, λ2, λ3)` with `λ0 + λ1 + λ2 + λ3 = 1`
/// - `uvw[q] = SIMD3(λ1, λ2, λ3)` on the reference tetrahedron `{ u, v, w >= 0, u + v + w <= 1 }`
/// - `weights[q]` are normalized so `∑_q weights[q] = 1` (`∫_K f dV = Volume(K) * ∑_q weights[q] * f(x_q)`).
///   For raw reference-tetrahedron integrals `∭_{K_ref} f(u, v, w) du dv dw` (where `Volume(K_ref) = 1/6`), use `referenceWeights`.
public struct Keast: Sendable, Equatable {
    public let degree: Int
    public let barycentric: Array<SIMD4<Float64>>
    public let uvw: Array<SIMD3<Float64>>
    public let weights: Array<Float64>

    @inlinable public var count: Int { weights.count }
    @inlinable public var referenceWeights: Array<Float64> { weights.map { $0 / 6.0 } }

    /// Constructs the symmetric Keast / Stroud tetrahedral cubature rule of exactness >= `degree` (`degree >= 1`).
    /// Dispatches via `switch` across exact closed-form 1, 4, 5, 11, and 15-point rules for `degree = 1...5`,
    /// and Stroud 3D conical `GaussJacobi(2, 0) × GaussJacobi(1, 0) × GaussLegendre` for arbitrary `degree > 5`.
    public init(degree requestedDegree: Int) {
        precondition(requestedDegree >= 1, "Keast degree must be >= 1")
        let built = Self.buildByDegree(requestedDegree)
        self.degree = built.degree
        self.barycentric = built.bary
        self.uvw = built.bary.map { SIMD3($0.y, $0.z, $0.w) }
        self.weights = built.weights
    }

    /// Constructs a canonical Keast rule by exact point count (`1, 4, 5, 11, 15`).
    public static func rule(points: Int) -> Self {
        switch points {
        case 1:  return Self(degree: 1)
        case 4:  return Self(degree: 2)
        case 5:  return Self(degree: 3)
        case 11: return Self(degree: 4)
        case 15: return Self(degree: 5)
        default:
            preconditionFailure("Unsupported Keast point count \(points); supported: 1, 4, 5, 11, 15")
        }
    }

    public func referenceRule3D<Scalar: QuadratureReal>(as _: Scalar.Type = Scalar.self) -> QuadratureRule3D<Scalar> {
        QuadratureRule3D(
            points: uvw.map { SIMD3<Scalar>(Scalar($0.x), Scalar($0.y), Scalar($0.z)) },
            weights: referenceWeights.map { Scalar($0) }
        )
    }

    // MARK: - Integration Helpers (`Reference`, `Geometry3D.Tetrahedron`, `Geometry3D.TetrahedralMesh`)

    /// Integrates `∭_{K_ref} f(u, v, w) du dv dw` over the reference tetrahedron (`Volume = 1/6`).
    @inlinable
    public func integrateReference(_ integrand: (SIMD3<Float64>) -> Float64) -> Float64 {
        var sum = 0.0
        for q in 0..<weights.count {
            sum = fma(weights[q], integrand(uvw[q]), sum)
        }
        return sum / 6.0
    }

    /// Integrates `∫_K f(x) dV` over a single `Geometry3D.Tetrahedron`.
    @inlinable
    public func integrate(over tet: Geometry3D.Tetrahedron, integrand: (SIMD3<Float64>) -> Float64) -> Float64 {
        var sum = 0.0
        for q in 0..<weights.count {
            let pt = tet.point(barycentric: barycentric[q])
            sum = fma(weights[q], integrand(pt), sum)
        }
        return tet.volume * sum
    }

    /// Integrates a complex integrand `∫_K f(x) dV` over a single `Geometry3D.Tetrahedron`.
    @_disfavoredOverload
    @inlinable
    public func integrate(over tet: Geometry3D.Tetrahedron, integrand: (SIMD3<Float64>) -> Complex128) -> Complex128 {
        var sum = Complex128.zero
        for q in 0..<weights.count {
            let pt = tet.point(barycentric: barycentric[q])
            sum += integrand(pt) * Complex128(real: weights[q], imag: 0)
        }
        return sum * Complex128(real: tet.volume, imag: 0)
    }

    /// Integrates a vector-valued integrand `∫_K f(x) dV` over a single `Geometry3D.Tetrahedron`.
    @_disfavoredOverload
    @inlinable
    public func integrate<V: SIMD>(over tet: Geometry3D.Tetrahedron, integrand: (SIMD3<Float64>) -> V) -> V where V.Scalar == Float64 {
        var sum = V.zero
        for q in 0..<weights.count {
            let pt = tet.point(barycentric: barycentric[q])
            sum += integrand(pt) * weights[q]
        }
        return sum * tet.volume
    }

    /// Integrates `∫_Ω f(x) dV` over all elements of a `Geometry3D.TetrahedralMesh`.
    public func integrate(over mesh: Geometry3D.TetrahedralMesh, integrand: (SIMD3<Float64>) -> Float64) -> Float64 {
        var total = 0.0
        for idx in mesh.tetrahedra {
            let tet = Geometry3D.Tetrahedron(v0: mesh.vertices[Int(idx.x)],
                                             v1: mesh.vertices[Int(idx.y)],
                                             v2: mesh.vertices[Int(idx.z)],
                                             v3: mesh.vertices[Int(idx.w)])
            total += integrate(over: tet, integrand: integrand)
        }
        return total
    }

    /// Integrates a complex integrand `∫_Ω f(x) dV` over all elements of a `Geometry3D.TetrahedralMesh`.
    @_disfavoredOverload
    public func integrate(over mesh: Geometry3D.TetrahedralMesh, integrand: (SIMD3<Float64>) -> Complex128) -> Complex128 {
        var total = Complex128.zero
        for idx in mesh.tetrahedra {
            let tet = Geometry3D.Tetrahedron(v0: mesh.vertices[Int(idx.x)],
                                             v1: mesh.vertices[Int(idx.y)],
                                             v2: mesh.vertices[Int(idx.z)],
                                             v3: mesh.vertices[Int(idx.w)])
            total += integrate(over: tet, integrand: integrand)
        }
        return total
    }

    /// Integrates a vector-valued integrand `∫_Ω f(x) dV` over all elements of a `Geometry3D.TetrahedralMesh`.
    @_disfavoredOverload
    public func integrate<V: SIMD>(over mesh: Geometry3D.TetrahedralMesh, integrand: (SIMD3<Float64>) -> V) -> V where V.Scalar == Float64 {
        var total = V.zero
        for idx in mesh.tetrahedra {
            let tet = Geometry3D.Tetrahedron(v0: mesh.vertices[Int(idx.x)],
                                             v1: mesh.vertices[Int(idx.y)],
                                             v2: mesh.vertices[Int(idx.z)],
                                             v3: mesh.vertices[Int(idx.w)])
            total += integrate(over: tet, integrand: integrand)
        }
        return total
    }

    // MARK: - Orbit Expansion & Rule Dispatch (`switch`)

    private static func appendS4(weight: Float64, bary: inout Array<SIMD4<Float64>>, wts: inout Array<Float64>) {
        bary.append(SIMD4(0.25, 0.25, 0.25, 0.25))
        wts.append(weight)
    }

    private static func appendS31(a: Float64, weight: Float64, bary: inout Array<SIMD4<Float64>>, wts: inout Array<Float64>) {
        let b = 1.0 - 3.0 * a
        bary.append(SIMD4(b, a, a, a)); wts.append(weight)
        bary.append(SIMD4(a, b, a, a)); wts.append(weight)
        bary.append(SIMD4(a, a, b, a)); wts.append(weight)
        bary.append(SIMD4(a, a, a, b)); wts.append(weight)
    }

    private static func appendS22(a: Float64, weight: Float64, bary: inout Array<SIMD4<Float64>>, wts: inout Array<Float64>) {
        let b = 0.5 - a
        bary.append(SIMD4(a, a, b, b)); wts.append(weight)
        bary.append(SIMD4(a, b, a, b)); wts.append(weight)
        bary.append(SIMD4(a, b, b, a)); wts.append(weight)
        bary.append(SIMD4(b, a, a, b)); wts.append(weight)
        bary.append(SIMD4(b, a, b, a)); wts.append(weight)
        bary.append(SIMD4(b, b, a, a)); wts.append(weight)
    }

    private static func buildByDegree(_ requested: Int) -> (degree: Int, bary: Array<SIMD4<Float64>>, weights: Array<Float64>) {
        var bary = Array<SIMD4<Float64>>()
        var wts = Array<Float64>()

        switch requested {
        case 1:
            appendS4(weight: 1.0, bary: &bary, wts: &wts)
            return (1, bary, wts)

        case 2:
            bary.reserveCapacity(4); wts.reserveCapacity(4)
            let a = (5.0 - 5.0.squareRoot()) / 20.0
            appendS31(a: a, weight: 0.25, bary: &bary, wts: &wts)
            return (2, bary, wts)

        case 3:
            bary.reserveCapacity(5); wts.reserveCapacity(5)
            appendS4(weight: -0.8, bary: &bary, wts: &wts)
            appendS31(a: 1.0 / 6.0, weight: 0.45, bary: &bary, wts: &wts)
            return (3, bary, wts)

        case 4:
            bary.reserveCapacity(11); wts.reserveCapacity(11)
            appendS4(weight: -148.0 / 1875.0, bary: &bary, wts: &wts)
            appendS31(a: 1.0 / 14.0, weight: 343.0 / 7500.0, bary: &bary, wts: &wts)
            let d = (5.0 / 14.0).squareRoot()
            appendS22(a: 0.25 * (1.0 - d), weight: 56.0 / 375.0, bary: &bary, wts: &wts)
            return (4, bary, wts)

        case 5:
            bary.reserveCapacity(15); wts.reserveCapacity(15)
            let s15 = 15.0.squareRoot()
            appendS4(weight: 16.0 / 135.0, bary: &bary, wts: &wts)
            appendS31(a: (7.0 - s15) / 34.0, weight: (2665.0 + 14.0 * s15) / 37800.0, bary: &bary, wts: &wts)
            appendS31(a: (7.0 + s15) / 34.0, weight: (2665.0 - 14.0 * s15) / 37800.0, bary: &bary, wts: &wts)
            appendS22(a: (5.0 - s15) / 20.0, weight: 10.0 / 189.0, bary: &bary, wts: &wts)
            return (5, bary, wts)

        default:
            // Stroud 3D conical product rule for arbitrary degree `2m - 1 >= requested`:
            // t1 ~ Jacobi(2, 0) (∫(1-t1)^2 = 8/3), t2 ~ Jacobi(1, 0) (∫(1-t2) = 2), t3 ~ Legendre (∫1 = 2)
            // Product of zeroth moments = (8/3) * 2 * 2 = 32/3 => scale by 3/32 for unit sum!
            let m = (requested + 2) / 2
            let gj2 = GaussJacobi(order: m, alpha: 2.0, beta: 0.0)
            let gj1 = GaussJacobi(order: m, alpha: 1.0, beta: 0.0)
            let gl0 = GaussLegendre(order: m)
            bary.reserveCapacity(m * m * m)
            wts.reserveCapacity(m * m * m)
            let normScale = 3.0 / 32.0
            for i in 0..<m {
                let u = 0.5 * (1.0 + gj2.nodes[i])
                let rem1 = 0.5 * (1.0 - gj2.nodes[i])
                let wi = gj2.weights[i]
                for j in 0..<m {
                    let v = 0.5 * (1.0 + gj1.nodes[j]) * rem1
                    let rem2 = 0.5 * (1.0 - gj1.nodes[j]) * rem1
                    let wij = wi * gj1.weights[j]
                    for k in 0..<m {
                        let w = 0.5 * (1.0 + gl0.nodes[k]) * rem2
                        let l0 = max(0.0, 1.0 - u - v - w)
                        bary.append(SIMD4(l0, u, v, w))
                        wts.append(normScale * wij * gl0.weights[k])
                    }
                }
            }
            return (2 * m - 1, bary, wts)
        }
    }
}
