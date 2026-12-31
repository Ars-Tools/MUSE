//
//  Singular+BEM.swift
//  MUSE — Johnston-Elliott `sinh` Near-Singular Quadrature and Duffy / Polar Singular Quadrature
//
import AltVec
import Darwin
import Geometry
import Numerics
import simd

// MARK: - Polar Right-Triangle Span Helper (Shared by `JohnstonSinh` and `Duffy`)

private struct PolarAngularSpan3D {
    let apex: SIMD3<Float64>
    let uPerp: SIMD3<Float64>
    let uPara: SIMD3<Float64>
    let perpDist: Float64
    let phiLo: Float64
    let phiHi: Float64
}

private func buildPolarSpans3D(
    apex: SIMD3<Float64>,
    b: SIMD3<Float64>,
    c: SIMD3<Float64>,
    into spans: inout Array<PolarAngularSpan3D>
) {
    let bc = c - b
    let bcLenSq = simd.length_squared(bc)
    guard bcLenSq > 1e-28 else { return }
    let tProj = simd.dot(apex - b, bc) / bcLenSq
    let foot = b + bc * tProj
    let dPerp = foot - apex
    let h = simd.length(dPerp)
    guard h > 1e-14 else { return }
    let uPerp = dPerp / h
    let bcLen = bcLenSq.squareRoot()
    let eBC = bc / bcLen

    let sB = -tProj * bcLen
    let sC = (1.0 - tProj) * bcLen
    let phiB = Darwin.atan2(sB, h)
    let phiC = Darwin.atan2(sC, h)
    let lo = min(phiB, phiC)
    let hi = max(phiB, phiC)
    if hi - lo > 1e-15 {
        spans.append(PolarAngularSpan3D(apex: apex, uPerp: uPerp, uPara: eBC, perpDist: h, phiLo: lo, phiHi: hi))
    }
}

// MARK: - Johnston & Elliott (2005) Hyperbolic-Sine Near-Singular Quadrature

/// Johnston & Elliott (2005) `sinh` coordinate transformation for near-singular boundary-element integrals
/// (`1 / R`, `1 / R^2`, `1 / R^3`, and oscillatory Helmholtz layer potentials `e^{ikR} / R^p`).
///
/// Maps canonical Gauss–Legendre nodes `t ∈ [-1, 1]` onto `[lower, upper]` clustered exponentially around
/// the target projection `projection` at normal standoff distance `standoff > 0`:
/// `u(t) = projection + b * sinh(μ t + m)`, `du/dt = b * μ * cosh(μ t + m)`.
public enum JohnstonSinh {

    /// Zero-allocation C-pointer friendly 1D `sinh` mapping from canonical `[-1, 1]` GL `(glNodes, glWeights)`
    /// onto `[lower, upper]`, writing `count` transformed nodes and Jacobian-scaled weights into `(outNodes, outWeights)`.
    public static func map1DInto(
        glNodes: UnsafePointer<Float64>,
        glWeights: UnsafePointer<Float64>,
        count: Int,
        lower: Float64,
        upper: Float64,
        projection u0: Float64,
        standoff rawStandoff: Float64,
        minStandoff: Float64 = 1e-12,
        outNodes: UnsafeMutablePointer<Float64>,
        outWeights: UnsafeMutablePointer<Float64>
    ) {
        guard count > 0 else { return }
        let b = max(minStandoff, abs(rawStandoff))
        let etaLo = Darwin.asinh((lower - u0) / b)
        let etaHi = Darwin.asinh((upper - u0) / b)
        let mu = 0.5 * (etaHi - etaLo)
        let mid = 0.5 * (etaHi + etaLo)

        let scratch = UnsafeMutablePointer<Float64>.allocate(capacity: 3 * count)
        defer { scratch.deallocate() }
        let tau = scratch
        let sh = scratch.advanced(by: count)
        let ch = scratch.advanced(by: 2 * count)

        Float64.FMA(x: glNodes, inc: 1, scalarY: mu, scalarZ: mid, w: tau, inc: 1, length: count)
        Float64.sinh(tau, 1, sh, 1, count)
        Float64.cosh(tau, 1, ch, 1, count)

        Float64.FMA(x: sh, inc: 1, scalarY: b, scalarZ: u0, w: outNodes, inc: 1, length: count)
        Float64.Mul(x: glWeights, inc: 1, y: ch, inc: 1, z: outWeights, inc: 1, length: count)
        Float64.Scale(x: outWeights, inc: 1, y: b * mu, z: outWeights, inc: 1, length: count)
    }

    /// Generates a 1D `sinh`-transformed `QuadratureRule1D<Float64>` on `[lower, upper]` from an existing `GaussLegendre` rule.
    public static func rule1D(
        base gl: GaussLegendre,
        lower: Float64,
        upper: Float64,
        projection u0: Float64,
        standoff: Float64,
        minStandoff: Float64 = 1e-12
    ) -> QuadratureRule1D<Float64> {
        let n = gl.count
        var mutNodes = Array<Float64>(repeating: 0.0, count: n)
        var mutWeights = Array<Float64>(repeating: 0.0, count: n)
        gl.withUnsafePointers { glT, glW, cnt in
            map1DInto(glNodes: glT, glWeights: glW, count: cnt,
                      lower: lower, upper: upper,
                      projection: u0, standoff: standoff, minStandoff: minStandoff,
                      outNodes: &mutNodes, outWeights: &mutWeights)
        }
        return QuadratureRule1D(nodes: mutNodes, weights: mutWeights)
    }

    /// Generates a 1D `sinh`-transformed `QuadratureRule1D<Float64>` of `order` points on `[lower, upper]`.
    @inlinable
    public static func rule1D(
        order: Int,
        lower: Float64 = -1.0,
        upper: Float64 = 1.0,
        projection u0: Float64,
        standoff: Float64,
        minStandoff: Float64 = 1e-12
    ) -> QuadratureRule1D<Float64> {
        rule1D(base: GaussLegendre(order: order),
               lower: lower, upper: upper,
               projection: u0, standoff: standoff,
               minStandoff: minStandoff)
    }

    /// Generates a separable 2D tensor-product `sinh`-transformed `QuadratureRule2D<Float64>` on `[lower.x, upper.x] × [lower.y, upper.y]`.
    public static func rule2D(
        base gl: GaussLegendre,
        lower: SIMD2<Float64> = SIMD2(-1.0, -1.0),
        upper: SIMD2<Float64> = SIMD2( 1.0,  1.0),
        projection: SIMD2<Float64>,
        standoff: Float64,
        minStandoff: Float64 = 1e-12
    ) -> QuadratureRule2D<Float64> {
        let ru = rule1D(base: gl, lower: lower.x, upper: upper.x,
                        projection: projection.x, standoff: standoff, minStandoff: minStandoff)
        let rv = rule1D(base: gl, lower: lower.y, upper: upper.y,
                        projection: projection.y, standoff: standoff, minStandoff: minStandoff)
        let n = gl.count
        var pts = Array<SIMD2<Float64>>()
        var wts = Array<Float64>()
        pts.reserveCapacity(n * n)
        wts.reserveCapacity(n * n)
        for ix in 0..<n {
            let ux = ru.nodes[ix]
            let wu = ru.weights[ix]
            for iy in 0..<n {
                pts.append(SIMD2(ux, rv.nodes[iy]))
                wts.append(wu * rv.weights[iy])
            }
        }
        return QuadratureRule2D(points: pts, weights: wts)
    }

    @inlinable
    public static func rule2D(
        order: Int,
        lower: SIMD2<Float64> = SIMD2(-1.0, -1.0),
        upper: SIMD2<Float64> = SIMD2( 1.0,  1.0),
        projection: SIMD2<Float64>,
        standoff: Float64,
        minStandoff: Float64 = 1e-12
    ) -> QuadratureRule2D<Float64> {
        rule2D(base: GaussLegendre(order: order),
               lower: lower, upper: upper,
               projection: projection, standoff: standoff,
               minStandoff: minStandoff)
    }

    // MARK: - Direct 1D / 2D Panel & Triangle Near-Singular Integration

    @inlinable
    public static func integrate1D(
        order: Int,
        over range: ClosedRange<Float64> = -1...1,
        projection u0: Float64,
        standoff: Float64,
        minStandoff: Float64 = 1e-12,
        integrand: (Float64) -> Float64
    ) -> Float64 {
        rule1D(order: order, lower: range.lowerBound, upper: range.upperBound,
               projection: u0, standoff: standoff, minStandoff: minStandoff).evaluate(integrand)
    }

    /// Cancellation-free 1D `sinh` integration supplying both `(u, u - projection)` so `b -> 0` kernels avoid `u - u0` rounding loss.
    @inlinable
    public static func integrate1D(
        order: Int,
        over range: ClosedRange<Float64> = -1...1,
        projection u0: Float64,
        standoff rawStandoff: Float64,
        minStandoff: Float64 = 1e-15,
        integrand: (_ u: Float64, _ offsetFromProjection: Float64) -> Float64
    ) -> Float64 {
        let gl = GaussLegendre(order: order)
        let b = max(minStandoff, abs(rawStandoff))
        let etaLo = Darwin.asinh((range.lowerBound - u0) / b)
        let etaHi = Darwin.asinh((range.upperBound - u0) / b)
        let mu = 0.5 * (etaHi - etaLo)
        let mid = 0.5 * (etaHi + etaLo)
        var sum = 0.0
        for i in 0..<gl.count {
            let tau = fma(gl.nodes[i], mu, mid)
            let du = b * Darwin.sinh(tau)
            let w = gl.weights[i] * (b * mu * Darwin.cosh(tau))
            sum = fma(w, integrand(u0 + du, du), sum)
        }
        return sum
    }

    @_disfavoredOverload
    @inlinable
    public static func integrate1D(
        order: Int,
        over range: ClosedRange<Float64> = -1...1,
        projection u0: Float64,
        standoff: Float64,
        minStandoff: Float64 = 1e-12,
        integrand: (Float64) -> Complex128
    ) -> Complex128 {
        rule1D(order: order, lower: range.lowerBound, upper: range.upperBound,
               projection: u0, standoff: standoff, minStandoff: minStandoff).evaluate(integrand)
    }

    @inlinable
    public static func integrate2D(
        order: Int,
        lower: SIMD2<Float64> = SIMD2(-1.0, -1.0),
        upper: SIMD2<Float64> = SIMD2( 1.0,  1.0),
        projection: SIMD2<Float64>,
        standoff: Float64,
        minStandoff: Float64 = 1e-12,
        integrand: (SIMD2<Float64>) -> Float64
    ) -> Float64 {
        rule2D(order: order, lower: lower, upper: upper,
               projection: projection, standoff: standoff, minStandoff: minStandoff).integrate(integrand)
    }

    @_disfavoredOverload
    @inlinable
    public static func integrate2D(
        order: Int,
        lower: SIMD2<Float64> = SIMD2(-1.0, -1.0),
        upper: SIMD2<Float64> = SIMD2( 1.0,  1.0),
        projection: SIMD2<Float64>,
        standoff: Float64,
        minStandoff: Float64 = 1e-12,
        integrand: (SIMD2<Float64>) -> Complex128
    ) -> Complex128 {
        rule2D(order: order, lower: lower, upper: upper,
               projection: projection, standoff: standoff, minStandoff: minStandoff).integrate(integrand)
    }

    @inlinable
    public static func integrate2D(
        base gl: GaussLegendre,
        lower: SIMD2<Float64>,
        upper: SIMD2<Float64>,
        projection: SIMD2<Float64>,
        standoff: Float64,
        minStandoff: Float64 = 1e-12,
        integrand: (UnsafeBufferPointer<SIMD2<Float64>>, UnsafeMutableBufferPointer<Complex128>) -> Void
    ) -> Complex128 {
        rule2D(base: gl, lower: lower, upper: upper,
               projection: projection, standoff: standoff, minStandoff: minStandoff).integrate(integrand)
    }

    /// Builds a polar radial-`sinh` rule on 2D rectangle `[lower.x, upper.x] × [lower.y, upper.y]`
    /// around `projection` at normal distance `standoff > 0` (Johnston & Elliott 2005 / Hayami polar transformation).
    /// Analytically regularizes severe `1/R`, `1/R^2`, and `1/R^3` near-singularities to `< 1e-12` even at `standoff = 1e-6`.
    public static func polarPanelRule2D(
        order: Int,
        lower: SIMD2<Float64> = SIMD2(-1.0, -1.0),
        upper: SIMD2<Float64> = SIMD2( 1.0,  1.0),
        projection: SIMD2<Float64>,
        standoff: Float64
    ) -> QuadratureRule2D<Float64> {
        let clamped = simd_clamp(projection, lower, upper)
        let inPlaneDistSq = simd.distance_squared(projection, clamped)
        let effStandoff = max((standoff * standoff + inPlaneDistSq).squareRoot(), 1e-15)
        let gl = GaussLegendre(order: order)

        let apex3 = SIMD3<Float64>(clamped.x, clamped.y, 0.0)
        let corners3 = [
            SIMD3<Float64>(lower.x, lower.y, 0.0),
            SIMD3<Float64>(upper.x, lower.y, 0.0),
            SIMD3<Float64>(upper.x, upper.y, 0.0),
            SIMD3<Float64>(lower.x, upper.y, 0.0),
        ]
        var spans = Array<PolarAngularSpan3D>()
        spans.reserveCapacity(4)
        for e in 0..<4 {
            buildPolarSpans3D(apex: apex3, b: corners3[e], c: corners3[(e + 1) % 4], into: &spans)
        }

        var pts = Array<SIMD2<Float64>>()
        var wts = Array<Float64>()
        pts.reserveCapacity(spans.count * order * order)
        wts.reserveCapacity(spans.count * order * order)

        for sp in spans {
            // Split across φ = 0 if `lo < 0 < hi` so each angular sub-span lies strictly inside `(-π/2, 0]` or `[0, π/2)`!
            let subIntervals: Array<(Float64, Float64)> = (sp.phiLo < 0.0 && sp.phiHi > 0.0)
                ? [(sp.phiLo, 0.0), (0.0, sp.phiHi)]
                : [(sp.phiLo, sp.phiHi)]
            for (pLo, pHi) in subIntervals where pHi - pLo > 1e-15 {
                let phiRule = gl.mapped(to: pLo...pHi)
                for ip in 0..<order {
                    let phi = phiRule.nodes[ip]
                    let wPhi = phiRule.weights[ip]
                    let cPhi = Darwin.cos(phi)
                    let sPhi = Darwin.sin(phi)
                    let rMax = sp.perpDist / cPhi
                    let dir2 = SIMD2<Float64>(
                        fma(cPhi, sp.uPerp.x, sPhi * sp.uPara.x),
                        fma(cPhi, sp.uPerp.y, sPhi * sp.uPara.y)
                    )
                    let rRule = rule1D(base: gl, lower: 0.0, upper: rMax,
                                       projection: 0.0, standoff: effStandoff, minStandoff: 1e-15)
                    for ir in 0..<order {
                        let r = rRule.nodes[ir]
                        let wr = rRule.weights[ir]
                        pts.append(clamped + dir2 * r)
                        wts.append(wPhi * wr * r)
                    }
                }
            }
        }
        return QuadratureRule2D(points: pts, weights: wts)
    }

    @inlinable
    public static func integratePanelPolar2D(
        order: Int,
        lower: SIMD2<Float64> = SIMD2(-1.0, -1.0),
        upper: SIMD2<Float64> = SIMD2( 1.0,  1.0),
        projection: SIMD2<Float64>,
        standoff: Float64,
        integrand: (SIMD2<Float64>) -> Float64
    ) -> Float64 {
        polarPanelRule2D(order: order, lower: lower, upper: upper,
                         projection: projection, standoff: standoff).integrate(integrand)
    }

    @_disfavoredOverload
    @inlinable
    public static func integratePanelPolar2D(
        order: Int,
        lower: SIMD2<Float64> = SIMD2(-1.0, -1.0),
        upper: SIMD2<Float64> = SIMD2( 1.0,  1.0),
        projection: SIMD2<Float64>,
        standoff: Float64,
        integrand: (SIMD2<Float64>) -> Complex128
    ) -> Complex128 {
        polarPanelRule2D(order: order, lower: lower, upper: upper,
                         projection: projection, standoff: standoff).integrate(integrand)
    }

    /// Near-singular polar radial-`sinh` integration of a 3D `Geometry3D.Triangle` with respect to an off-surface
    /// (or near-boundary) target point `target` in 3D space.
    public static func integrateTriangle(
        order: Int,
        triangle: Geometry3D.Triangle,
        target: SIMD3<Float64>,
        integrand: (SIMD3<Float64>) -> Float64
    ) -> Float64 {
        let (foot, standoff) = projectOntoTriangle(triangle: triangle, point: target)
        let effStandoff = max(standoff, 1e-15)
        let gl = GaussLegendre(order: order)
        let verts = [triangle.v0, triangle.v1, triangle.v2]
        var spans = Array<PolarAngularSpan3D>()
        spans.reserveCapacity(3)
        for e in 0..<3 {
            buildPolarSpans3D(apex: foot, b: verts[e], c: verts[(e + 1) % 3], into: &spans)
        }

        var total = 0.0
        for sp in spans {
            let subIntervals: Array<(Float64, Float64)> = (sp.phiLo < 0.0 && sp.phiHi > 0.0)
                ? [(sp.phiLo, 0.0), (0.0, sp.phiHi)]
                : [(sp.phiLo, sp.phiHi)]
            for (pLo, pHi) in subIntervals where pHi - pLo > 1e-15 {
                let phiRule = gl.mapped(to: pLo...pHi)
                for ip in 0..<order {
                    let phi = phiRule.nodes[ip]
                    let wPhi = phiRule.weights[ip]
                    let cPhi = Darwin.cos(phi)
                    let sPhi = Darwin.sin(phi)
                    let rMax = sp.perpDist / cPhi
                    let dir = sp.uPerp * cPhi + sp.uPara * sPhi
                    let rRule = rule1D(base: gl, lower: 0.0, upper: rMax,
                                       projection: 0.0, standoff: effStandoff, minStandoff: 1e-15)
                    var rSum = 0.0
                    for ir in 0..<order {
                        let r = rRule.nodes[ir]
                        let wr = rRule.weights[ir]
                        rSum = fma(wr * r, integrand(sp.apex + dir * r), rSum)
                    }
                    total = fma(wPhi, rSum, total)
                }
            }
        }
        return total
    }

    /// Near-singular polar radial-`sinh` complex integration over a 3D `Geometry3D.Triangle`.
    @_disfavoredOverload
    public static func integrateTriangle(
        order: Int,
        triangle: Geometry3D.Triangle,
        target: SIMD3<Float64>,
        integrand: (SIMD3<Float64>) -> Complex128
    ) -> Complex128 {
        let (foot, standoff) = projectOntoTriangle(triangle: triangle, point: target)
        let effStandoff = max(standoff, 1e-15)
        let gl = GaussLegendre(order: order)
        let verts = [triangle.v0, triangle.v1, triangle.v2]
        var spans = Array<PolarAngularSpan3D>()
        spans.reserveCapacity(3)
        for e in 0..<3 {
            buildPolarSpans3D(apex: foot, b: verts[e], c: verts[(e + 1) % 3], into: &spans)
        }

        var total = Complex128.zero
        for sp in spans {
            let subIntervals: Array<(Float64, Float64)> = (sp.phiLo < 0.0 && sp.phiHi > 0.0)
                ? [(sp.phiLo, 0.0), (0.0, sp.phiHi)]
                : [(sp.phiLo, sp.phiHi)]
            for (pLo, pHi) in subIntervals where pHi - pLo > 1e-15 {
                let phiRule = gl.mapped(to: pLo...pHi)
                for ip in 0..<order {
                    let phi = phiRule.nodes[ip]
                    let wPhi = phiRule.weights[ip]
                    let cPhi = Darwin.cos(phi)
                    let sPhi = Darwin.sin(phi)
                    let rMax = sp.perpDist / cPhi
                    let dir = sp.uPerp * cPhi + sp.uPara * sPhi
                    let rRule = rule1D(base: gl, lower: 0.0, upper: rMax,
                                       projection: 0.0, standoff: effStandoff, minStandoff: 1e-15)
                    var rSum = Complex128.zero
                    for ir in 0..<order {
                        let r = rRule.nodes[ir]
                        let wr = rRule.weights[ir]
                        rSum += integrand(sp.apex + dir * r) * Complex128(real: wr * r, imag: 0)
                    }
                    total += rSum * Complex128(real: wPhi, imag: 0)
                }
            }
        }
        return total
    }

    /// Clamps `point` onto the closed 3D triangle `triangle`, returning `(closestPointInTriangle, distanceToPoint)`.
    public static func projectOntoTriangle(
        triangle: Geometry3D.Triangle,
        point p: SIMD3<Float64>
    ) -> (foot: SIMD3<Float64>, distance: Float64) {
        let a = triangle.v0
        let b = triangle.v1
        let c = triangle.v2
        let ab = b - a
        let ac = c - a
        let ap = p - a

        let d1 = simd.dot(ab, ap)
        let d2 = simd.dot(ac, ap)
        if d1 <= 0.0 && d2 <= 0.0 {
            return (a, simd.distance(p, a))
        }

        let bp = p - b
        let d3 = simd.dot(ab, bp)
        let d4 = simd.dot(ac, bp)
        if d3 >= 0.0 && d4 <= d3 {
            return (b, simd.distance(p, b))
        }

        let vc = d1 * d4 - d3 * d2
        if vc <= 0.0 && d1 >= 0.0 && d3 <= 0.0 {
            let v = d1 / (d1 - d3)
            let foot = a + ab * v
            return (foot, simd.distance(p, foot))
        }

        let cp = p - c
        let d5 = simd.dot(ab, cp)
        let d6 = simd.dot(ac, cp)
        if d6 >= 0.0 && d5 <= d6 {
            return (c, simd.distance(p, c))
        }

        let vb = d5 * d2 - d1 * d6
        if vb <= 0.0 && d2 >= 0.0 && d6 <= 0.0 {
            let w = d2 / (d2 - d6)
            let foot = a + ac * w
            return (foot, simd.distance(p, foot))
        }

        let va = d3 * d6 - d5 * d4
        if va <= 0.0 && (d4 - d3) >= 0.0 && (d5 - d6) >= 0.0 {
            let w = (d4 - d3) / ((d4 - d3) + (d5 - d6))
            let foot = b + (c - b) * w
            return (foot, simd.distance(p, foot))
        }

        let denom = 1.0 / (va + vb + vc)
        let v = vb * denom
        let w = vc * denom
        let foot = a + ab * v + ac * w
        return (foot, simd.distance(p, foot))
    }
}

// MARK: - Duffy (1982) Collapsed-Coordinate & Polar Right-Sector Weakly-Singular Quadrature (`O(1 / R)`)

/// Duffy collapsed-coordinate & polar right-sector quadrature that analytically cancels `1 / R` point singularities
/// at triangle vertices, interior/edge triangle collocation points, and 2D rectangular panels.
public enum Duffy {

    /// Builds an `order × order` collapsed-coordinate Duffy rule on the reference triangle `{ u >= 0, v >= 0, u + v <= 1 }`
    /// with apex at `singularVertex` (`0`: `(0,0)`, `1`: `(1,0)`, `2`: `(0,1)`).
    /// Weights sum to `1` (`∫_T f dA = Area(T) * ∑_q weights[q] * f(x_q)`).
    public static func triangleVertexRule(
        order: Int,
        singularVertex: Int = 0
    ) -> (barycentric: Array<SIMD3<Float64>>, uv: Array<SIMD2<Float64>>, weights: Array<Float64>) {
        precondition(order >= 1, "Duffy order must be >= 1")
        let gl01 = GaussLegendre(order: order).mapped(to: 0...1)
        var bary = Array<SIMD3<Float64>>()
        var uv = Array<SIMD2<Float64>>()
        var wts = Array<Float64>()
        bary.reserveCapacity(order * order)
        uv.reserveCapacity(order * order)
        wts.reserveCapacity(order * order)

        for i in 0..<order {
            let s = gl01.nodes[i]
            let ws = gl01.weights[i]
            for j in 0..<order {
                let t = gl01.nodes[j]
                let wt = gl01.weights[j]
                let lApex = 1.0 - s
                let lB = s * (1.0 - t)
                let lC = s * t
                let b: SIMD3<Float64> = switch singularVertex {
                case 0: SIMD3(lApex, lB, lC)
                case 1: SIMD3(lC, lApex, lB)
                case 2: SIMD3(lB, lC, lApex)
                default:
                    preconditionFailure("singularVertex must be 0, 1, or 2")
                }
                bary.append(b)
                uv.append(SIMD2(b.y, b.z))
                wts.append(2.0 * s * ws * wt)
            }
        }
        return (bary, uv, wts)
    }

    /// Integrates `∫_T f(x) dA` on a 3D `Geometry3D.Triangle` with an `O(1/R)` singularity at `singularVertex` (`0, 1, 2`)
    /// using polar right-sector coordinates (`dA = r dr dφ`), achieving machine precision even at moderate orders!
    public static func integrateTriangleVertex(
        order: Int,
        triangle: Geometry3D.Triangle,
        singularVertex: Int = 0,
        integrand: (SIMD3<Float64>) -> Float64
    ) -> Float64 {
        let apex: SIMD3<Float64> = switch singularVertex {
        case 0: triangle.v0
        case 1: triangle.v1
        case 2: triangle.v2
        default: preconditionFailure("singularVertex must be 0, 1, or 2")
        }
        return integrateTriangle(order: order, triangle: triangle, singularPoint: apex, integrand: integrand)
    }

    /// Integrates a complex integrand on a 3D `Geometry3D.Triangle` with an `O(1/R)` singularity at `singularVertex` (`0, 1, 2`).
    @_disfavoredOverload
    public static func integrateTriangleVertex(
        order: Int,
        triangle: Geometry3D.Triangle,
        singularVertex: Int = 0,
        integrand: (SIMD3<Float64>) -> Complex128
    ) -> Complex128 {
        let apex: SIMD3<Float64> = switch singularVertex {
        case 0: triangle.v0
        case 1: triangle.v1
        case 2: triangle.v2
        default: preconditionFailure("singularVertex must be 0, 1, or 2")
        }
        return integrateTriangle(order: order, triangle: triangle, singularPoint: apex, integrand: integrand)
    }

    /// Integrates `∫_T f(x) dA` over a 3D `Geometry3D.Triangle` with an `O(1/R)` singularity at `singularPoint`
    /// (interior, edge, or vertex) via exact polar right-triangle decomposition (`dA = r dr dφ`).
    public static func integrateTriangle(
        order: Int,
        triangle: Geometry3D.Triangle,
        singularPoint: SIMD3<Float64>,
        integrand: (SIMD3<Float64>) -> Float64
    ) -> Float64 {
        let (apex, _) = JohnstonSinh.projectOntoTriangle(triangle: triangle, point: singularPoint)
        let gl = GaussLegendre(order: order)
        let r01 = gl.mapped(to: 0...1)
        let verts = [triangle.v0, triangle.v1, triangle.v2]
        var spans = Array<PolarAngularSpan3D>()
        spans.reserveCapacity(3)
        for e in 0..<3 {
            buildPolarSpans3D(apex: apex, b: verts[e], c: verts[(e + 1) % 3], into: &spans)
        }

        var total = 0.0
        for sp in spans {
            let subIntervals: Array<(Float64, Float64)> = (sp.phiLo < 0.0 && sp.phiHi > 0.0)
                ? [(sp.phiLo, 0.0), (0.0, sp.phiHi)]
                : [(sp.phiLo, sp.phiHi)]
            for (pLo, pHi) in subIntervals where pHi - pLo > 1e-15 {
                let phiRule = gl.mapped(to: pLo...pHi)
                for ip in 0..<order {
                    let phi = phiRule.nodes[ip]
                    let wPhi = phiRule.weights[ip]
                    let cPhi = Darwin.cos(phi)
                    let sPhi = Darwin.sin(phi)
                    let rMax = sp.perpDist / cPhi
                    let rMaxSq = rMax * rMax
                    let dir = sp.uPerp * cPhi + sp.uPara * sPhi
                    var rSum = 0.0
                    for ir in 0..<order {
                        let s = r01.nodes[ir]
                        let ws = r01.weights[ir]
                        let r = rMax * s
                        rSum = fma(ws * s, integrand(sp.apex + dir * r), rSum)
                    }
                    total = fma(wPhi * rMaxSq, rSum, total)
                }
            }
        }
        return total
    }

    /// Integrates a complex `O(1/R)` singular integrand (e.g. `e^{ik|x - x0|} / (4π |x - x0|)`) over a 3D `Geometry3D.Triangle`.
    @_disfavoredOverload
    public static func integrateTriangle(
        order: Int,
        triangle: Geometry3D.Triangle,
        singularPoint: SIMD3<Float64>,
        integrand: (SIMD3<Float64>) -> Complex128
    ) -> Complex128 {
        let (apex, _) = JohnstonSinh.projectOntoTriangle(triangle: triangle, point: singularPoint)
        let gl = GaussLegendre(order: order)
        let r01 = gl.mapped(to: 0...1)
        let verts = [triangle.v0, triangle.v1, triangle.v2]
        var spans = Array<PolarAngularSpan3D>()
        spans.reserveCapacity(3)
        for e in 0..<3 {
            buildPolarSpans3D(apex: apex, b: verts[e], c: verts[(e + 1) % 3], into: &spans)
        }

        var total = Complex128.zero
        for sp in spans {
            let subIntervals: Array<(Float64, Float64)> = (sp.phiLo < 0.0 && sp.phiHi > 0.0)
                ? [(sp.phiLo, 0.0), (0.0, sp.phiHi)]
                : [(sp.phiLo, sp.phiHi)]
            for (pLo, pHi) in subIntervals where pHi - pLo > 1e-15 {
                let phiRule = gl.mapped(to: pLo...pHi)
                for ip in 0..<order {
                    let phi = phiRule.nodes[ip]
                    let wPhi = phiRule.weights[ip]
                    let cPhi = Darwin.cos(phi)
                    let sPhi = Darwin.sin(phi)
                    let rMax = sp.perpDist / cPhi
                    let rMaxSq = rMax * rMax
                    let dir = sp.uPerp * cPhi + sp.uPara * sPhi
                    var rSum = Complex128.zero
                    for ir in 0..<order {
                        let s = r01.nodes[ir]
                        let ws = r01.weights[ir]
                        let r = rMax * s
                        rSum += integrand(sp.apex + dir * r) * Complex128(real: ws * s, imag: 0)
                    }
                    total += rSum * Complex128(real: wPhi * rMaxSq, imag: 0)
                }
            }
        }
        return total
    }

    /// Builds a 2D `QuadratureRule2D<Float64>` on rectangle `[lower.x, upper.x] × [lower.y, upper.y]`
    /// regularized around `singularPoint` via polar right-sector decomposition (`dA = r dr dφ`).
    public static func panelRule2D(
        order: Int,
        lower: SIMD2<Float64> = SIMD2(-1.0, -1.0),
        upper: SIMD2<Float64> = SIMD2( 1.0,  1.0),
        singularPoint: SIMD2<Float64> = .zero
    ) -> QuadratureRule2D<Float64> {
        let clamped = simd_clamp(singularPoint, lower, upper)
        let gl = GaussLegendre(order: order)
        let r01 = gl.mapped(to: 0...1)
        let apex3 = SIMD3<Float64>(clamped.x, clamped.y, 0.0)
        let corners3 = [
            SIMD3<Float64>(lower.x, lower.y, 0.0),
            SIMD3<Float64>(upper.x, lower.y, 0.0),
            SIMD3<Float64>(upper.x, upper.y, 0.0),
            SIMD3<Float64>(lower.x, upper.y, 0.0),
        ]
        var spans = Array<PolarAngularSpan3D>()
        spans.reserveCapacity(4)
        for e in 0..<4 {
            buildPolarSpans3D(apex: apex3, b: corners3[e], c: corners3[(e + 1) % 4], into: &spans)
        }

        var pts = Array<SIMD2<Float64>>()
        var wts = Array<Float64>()
        pts.reserveCapacity(8 * order * order)
        wts.reserveCapacity(8 * order * order)

        for sp in spans {
            let subIntervals: Array<(Float64, Float64)> = (sp.phiLo < 0.0 && sp.phiHi > 0.0)
                ? [(sp.phiLo, 0.0), (0.0, sp.phiHi)]
                : [(sp.phiLo, sp.phiHi)]
            for (pLo, pHi) in subIntervals where pHi - pLo > 1e-15 {
                let phiRule = gl.mapped(to: pLo...pHi)
                for ip in 0..<order {
                    let phi = phiRule.nodes[ip]
                    let wPhi = phiRule.weights[ip]
                    let cPhi = Darwin.cos(phi)
                    let sPhi = Darwin.sin(phi)
                    let rMax = sp.perpDist / cPhi
                    let rMaxSq = rMax * rMax
                    let dir2 = SIMD2<Float64>(
                        fma(cPhi, sp.uPerp.x, sPhi * sp.uPara.x),
                        fma(cPhi, sp.uPerp.y, sPhi * sp.uPara.y)
                    )
                    for ir in 0..<order {
                        let s = r01.nodes[ir]
                        let ws = r01.weights[ir]
                        let r = rMax * s
                        pts.append(clamped + dir2 * r)
                        wts.append(wPhi * rMaxSq * ws * s)
                    }
                }
            }
        }
        return QuadratureRule2D(points: pts, weights: wts)
    }

    @inlinable
    public static func integratePanel2D(
        order: Int,
        lower: SIMD2<Float64> = SIMD2(-1.0, -1.0),
        upper: SIMD2<Float64> = SIMD2( 1.0,  1.0),
        singularPoint: SIMD2<Float64> = .zero,
        integrand: (SIMD2<Float64>) -> Float64
    ) -> Float64 {
        panelRule2D(order: order, lower: lower, upper: upper, singularPoint: singularPoint).integrate(integrand)
    }

    @_disfavoredOverload
    @inlinable
    public static func integratePanel2D(
        order: Int,
        lower: SIMD2<Float64> = SIMD2(-1.0, -1.0),
        upper: SIMD2<Float64> = SIMD2( 1.0,  1.0),
        singularPoint: SIMD2<Float64> = .zero,
        integrand: (SIMD2<Float64>) -> Complex128
    ) -> Complex128 {
        panelRule2D(order: order, lower: lower, upper: upper, singularPoint: singularPoint).integrate(integrand)
    }
}
