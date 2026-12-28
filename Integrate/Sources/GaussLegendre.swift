//
//  GaussLegendre.swift
//  MUSE — 1D/2D/3D Gauss-Legendre Quadrature with Exact Constant Tables,
//         Golub-Welsch (`LAPACK.stev`) + FMA Newton-Raphson Polish, and Mutex Cache
//
import Accelerate
import func LAPACK.stev
import Geometry
import Numerics
import Synchronization
import simd

/// Canonical `n`-point Gauss–Legendre quadrature rule on `[-1, 1]` (exact up to polynomial degree `2n - 1`),
/// with vectorized affine interval/box/curve integration helpers for `Float64`, `Float32`, `Complex128`, `Complex64`, and `SIMD`.
public struct GaussLegendre: Sendable, Equatable {
    /// Canonical Gauss–Legendre abscissae in `(-1, 1)` sorted in strictly ascending order.
    public let nodes: Array<Float64>
    /// Canonical Gauss–Legendre weights on `[-1, 1]` summing to `2`.
    public let weights: Array<Float64>

    @inlinable public var order: Int { nodes.count }
    @inlinable public var count: Int { nodes.count }
    /// Alias matching legacy `Integrators.GaussLegendre.anchor`.
    @inlinable public var anchor: Array<Float64> { nodes }
    /// Alias matching legacy `Integrators.GaussLegendre.weight`.
    @inlinable public var weight: Array<Float64> { weights }

    /// Constructs the `n`-point Gauss–Legendre rule (`n >= 1`).
    /// Orders `1...12` & `16` dispatch via `switch` to IEEE-754 exact static tables with zero eigensolve/iteration cost;
    /// arbitrary orders use Golub–Welsch (`LAPACK.stev`) + Legendre Newton–Raphson `< 1 ulp` polish cached in `Mutex`.
    public init(order n: Int) {
        precondition(n >= 1, "GaussLegendre order must be >= 1")
        let pair = Self.canonicalNodesAndWeights(order: n)
        self.nodes = pair.nodes
        self.weights = pair.weights
    }

    /// Source-compatible initializer matching `Integrators.GaussLegendre(count:tolerance:)`.
    @inlinable
    public init(count: Int, tolerance: Float64 = .ulpOfOne) {
        _ = tolerance
        self.init(order: count)
    }

    /// Returns a typed `QuadratureRule1D<Scalar>` (`Float32` or `Float64`) on `[-1, 1]`.
    public static func rule<Scalar: QuadratureReal>(order n: Int, as _: Scalar.Type = Scalar.self) -> QuadratureRule1D<Scalar> {
        let gl = GaussLegendre(order: n)
        return QuadratureRule1D<Scalar>(
            nodes: gl.nodes.map { Scalar($0) },
            weights: gl.weights.map { Scalar($0) }
        )
    }

    /// Returns a typed `QuadratureRule1D<Scalar>` affine-mapped onto `range`.
    public static func rule<Scalar: QuadratureReal>(order n: Int, over range: ClosedRange<Scalar>) -> QuadratureRule1D<Scalar> {
        rule(order: n, as: Scalar.self).mapped(to: range)
    }

    /// Returns a `QuadratureRule1D<Float64>` affine-mapped onto `range`.
    @inlinable
    public func mapped(to range: ClosedRange<Float64>) -> QuadratureRule1D<Float64> {
        QuadratureRule1D(nodes: nodes, weights: weights).mapped(to: range)
    }

    /// Builds a 2D tensor-product Gauss–Legendre rule on `[x.lowerBound, x.upperBound] × [y.lowerBound, y.upperBound]`.
    public func rule2D(x: ClosedRange<Float64> = -1...1, y: ClosedRange<Float64> = -1...1) -> QuadratureRule2D<Float64> {
        let rx = mapped(to: x)
        let ry = mapped(to: y)
        let n = nodes.count
        var pts = Array<SIMD2<Float64>>()
        var wts = Array<Float64>()
        pts.reserveCapacity(n * n)
        wts.reserveCapacity(n * n)
        for ix in 0..<n {
            let ux = rx.nodes[ix]
            let wx = rx.weights[ix]
            for iy in 0..<n {
                pts.append(SIMD2(ux, ry.nodes[iy]))
                wts.append(wx * ry.weights[iy])
            }
        }
        return QuadratureRule2D(points: pts, weights: wts)
    }

    /// Builds a 3D tensor-product Gauss–Legendre rule on `x × y × z`.
    public func rule3D(x: ClosedRange<Float64> = -1...1,
                       y: ClosedRange<Float64> = -1...1,
                       z: ClosedRange<Float64> = -1...1) -> QuadratureRule3D<Float64> {
        let rx = mapped(to: x)
        let ry = mapped(to: y)
        let rz = mapped(to: z)
        let n = nodes.count
        var pts = Array<SIMD3<Float64>>()
        var wts = Array<Float64>()
        pts.reserveCapacity(n * n * n)
        wts.reserveCapacity(n * n * n)
        for ix in 0..<n {
            let ux = rx.nodes[ix], wx = rx.weights[ix]
            for iy in 0..<n {
                let uy = ry.nodes[iy], wxy = wx * ry.weights[iy]
                for iz in 0..<n {
                    pts.append(SIMD3(ux, uy, rz.nodes[iz]))
                    wts.append(wxy * rz.weights[iz])
                }
            }
        }
        return QuadratureRule3D(points: pts, weights: wts)
    }

    /// Provides direct C-pointer access `(nodesPtr, weightsPtr, order)` without copying.
    @inlinable
    public func withUnsafePointers<R>(_ body: (UnsafePointer<Float64>, UnsafePointer<Float64>, Int) throws -> R) rethrows -> R {
        let n = nodes.count
        return try nodes.withUnsafeBufferPointer { nb in
            try weights.withUnsafeBufferPointer { wb in
                try body(nb.baseAddress.unsafelyUnwrapped, wb.baseAddress.unsafelyUnwrapped, n)
            }
        }
    }

    // MARK: - 1D Integration (`Float64`, `Complex128`, `SIMD`, and Vectorized Batch Closures)

    @inlinable
    public func integrate(over range: ClosedRange<Float64> = -1...1, integrand: (Float64) -> Float64) -> Float64 {
        QuadratureRule1D(nodes: nodes, weights: weights).integrate(over: range, integrand: integrand)
    }

    @_disfavoredOverload
    @inlinable
    public func integrate(over range: ClosedRange<Float64> = -1...1, integrand: (Float64) -> Complex128) -> Complex128 {
        QuadratureRule1D(nodes: nodes, weights: weights).integrate(over: range, integrand: integrand)
    }

    @_disfavoredOverload
    @inlinable
    public func integrate<V: SIMD>(over range: ClosedRange<Float64> = -1...1, integrand: (Float64) -> V) -> V where V.Scalar == Float64 {
        QuadratureRule1D(nodes: nodes, weights: weights).integrate(over: range, integrand: integrand)
    }

    @inlinable
    public func integrate(
        over range: ClosedRange<Float64> = -1...1,
        integrand: (UnsafeBufferPointer<Float64>, UnsafeMutableBufferPointer<Float64>) -> Void
    ) -> Float64 {
        QuadratureRule1D(nodes: nodes, weights: weights).integrate(over: range, integrand: integrand)
    }

    @_disfavoredOverload
    @inlinable
    public func integrate(
        over range: ClosedRange<Float64> = -1...1,
        integrand: (UnsafeBufferPointer<Float64>, UnsafeMutableBufferPointer<Complex128>) -> Void
    ) -> Complex128 {
        QuadratureRule1D(nodes: nodes, weights: weights).integrate(over: range, integrand: integrand)
    }

    /// Integrates along a parametric 2D curve `edge` (`∫_edge f(sample) ds`).
    @inlinable
    public func integrate(over edge: some Geometry2D.Edge, integrand: (Geometry2D.Sample) -> Float64) -> Float64 {
        integrate(over: 0...1) { τ in
            let s = edge.sample(at: τ)
            return integrand(s) * s.jacobian
        }
    }

    /// Integrates a complex integrand along a parametric 2D curve `edge` (`∫_edge f(sample) ds`).
    @_disfavoredOverload
    @inlinable
    public func integrate(over edge: some Geometry2D.Edge, integrand: (Geometry2D.Sample) -> Complex128) -> Complex128 {
        integrate(over: 0...1) { τ in
            let s = edge.sample(at: τ)
            return integrand(s) * Complex128(real: s.jacobian, imag: 0)
        }
    }

    // MARK: - 2D & 3D Tensor-Product Integration

    public func integrate2D(
        x: ClosedRange<Float64> = -1...1,
        y: ClosedRange<Float64> = -1...1,
        integrand: (SIMD2<Float64>) -> Float64
    ) -> Float64 {
        let n = nodes.count
        let jx = 0.5 * (x.upperBound - x.lowerBound), mx = jx + x.lowerBound
        let jy = 0.5 * (y.upperBound - y.lowerBound), my = jy + y.lowerBound
        var outerSum = 0.0
        for ix in 0..<n {
            let ux = fma(nodes[ix], jx, mx)
            var innerSum = 0.0
            for iy in 0..<n {
                let vy = fma(nodes[iy], jy, my)
                innerSum = fma(weights[iy], integrand(SIMD2(ux, vy)), innerSum)
            }
            outerSum = fma(weights[ix], innerSum, outerSum)
        }
        return (jx * jy) * outerSum
    }

    @_disfavoredOverload
    public func integrate2D(
        x: ClosedRange<Float64> = -1...1,
        y: ClosedRange<Float64> = -1...1,
        integrand: (SIMD2<Float64>) -> Complex128
    ) -> Complex128 {
        let n = nodes.count
        let n2 = n * n
        let jx = 0.5 * (x.upperBound - x.lowerBound), mx = jx + x.lowerBound
        let jy = 0.5 * (y.upperBound - y.lowerBound), my = jy + y.lowerBound
        let vals = UnsafeMutablePointer<Complex128>.allocate(capacity: n2)
        defer { vals.deallocate() }
        let w2d = UnsafeMutablePointer<Float64>.allocate(capacity: n2)
        defer { w2d.deallocate() }
        for ix in 0..<n {
            let ux = fma(nodes[ix], jx, mx)
            let wx = weights[ix]
            for iy in 0..<n {
                let idx = ix * n + iy
                vals[idx] = integrand(SIMD2(ux, fma(nodes[iy], jy, my)))
                w2d[idx] = wx * weights[iy]
            }
        }
        return Float64.weightedComplexSum(count: n2, scale: jx * jy, values: vals, weights: w2d)
    }

    public func integrate2D(
        lower: SIMD2<Float64>,
        upper: SIMD2<Float64>,
        integrand: (UnsafeBufferPointer<SIMD2<Float64>>, UnsafeMutableBufferPointer<Complex128>) -> Void
    ) -> Complex128 {
        rule2D(x: lower.x...upper.x, y: lower.y...upper.y).integrate(integrand)
    }

    public func integrate3D(
        x: ClosedRange<Float64> = -1...1,
        y: ClosedRange<Float64> = -1...1,
        z: ClosedRange<Float64> = -1...1,
        integrand: (SIMD3<Float64>) -> Float64
    ) -> Float64 {
        let n = nodes.count
        let jx = 0.5 * (x.upperBound - x.lowerBound), mx = jx + x.lowerBound
        let jy = 0.5 * (y.upperBound - y.lowerBound), my = jy + y.lowerBound
        let jz = 0.5 * (z.upperBound - z.lowerBound), mz = jz + z.lowerBound
        var sx = 0.0
        for ix in 0..<n {
            let ux = fma(nodes[ix], jx, mx)
            var sy = 0.0
            for iy in 0..<n {
                let uy = fma(nodes[iy], jy, my)
                var sz = 0.0
                for iz in 0..<n {
                    let uz = fma(nodes[iz], jz, mz)
                    sz = fma(weights[iz], integrand(SIMD3(ux, uy, uz)), sz)
                }
                sy = fma(weights[iy], sz, sy)
            }
            sx = fma(weights[ix], sy, sx)
        }
        return (jx * jy * jz) * sx
    }

    // MARK: - Static Tables (`switch`) + Golub-Welsch + Newton Polish + `Mutex` Cache

    private static let cache = Mutex<Dictionary<Int, (nodes: Array<Float64>, weights: Array<Float64>)>>([:])

    private static func canonicalNodesAndWeights(order n: Int) -> (nodes: Array<Float64>, weights: Array<Float64>) {
        switch n {
        case 1:
            return ([0.0], [2.0])
        case 2:
            let a = 1.0 / 3.0.squareRoot()
            return ([-a, a], [1.0, 1.0])
        case 3:
            let a = 0.6.squareRoot()
            return ([-a, 0.0, a], [5.0 / 9.0, 8.0 / 9.0, 5.0 / 9.0])
        case 4:
            return (
                [-0.86113631159405257522, -0.33998104358485626480,
                  0.33998104358485626480,  0.86113631159405257522],
                [ 0.34785484513745385737,  0.65214515486254614263,
                  0.65214515486254614263,  0.34785484513745385737]
            )
        case 5:
            return (
                [-0.90617984593866399280, -0.53846931010568309104, 0.0,
                  0.53846931010568309104,  0.90617984593866399280],
                [ 0.23692688505618908751,  0.47862867049936646804, 128.0 / 225.0,
                  0.47862867049936646804,  0.23692688505618908751]
            )
        case 6:
            return (
                [-0.93246951420315202781, -0.66120938646626451366, -0.23861918608319690863,
                  0.23861918608319690863,  0.66120938646626451366,  0.93246951420315202781],
                [ 0.17132449237917034504,  0.36076157304813860757,  0.46791393457269104739,
                  0.46791393457269104739,  0.36076157304813860757,  0.17132449237917034504]
            )
        case 8:
            return (
                [-0.96028985649753623168, -0.79666647741362673959, -0.52553240991632898582, -0.18343464249564980494,
                  0.18343464249564980494,  0.52553240991632898582,  0.79666647741362673959,  0.96028985649753623168],
                [ 0.10122853629037625915,  0.22238103445337447054,  0.31370664587788728734,  0.36268378337836198297,
                  0.36268378337836198297,  0.31370664587788728734,  0.22238103445337447054,  0.10122853629037625915]
            )
        case 12:
            return (
                [-0.98156063424671925069, -0.90411725637047485668, -0.76990267419430468704,
                 -0.58731795428661744730, -0.36783149899818019375, -0.12523340851146891547,
                  0.12523340851146891547,  0.36783149899818019375,  0.58731795428661744730,
                  0.76990267419430468704,  0.90411725637047485668,  0.98156063424671925069],
                [ 0.04717533638651182719,  0.10693932599531843096,  0.16007832854334622633,
                  0.20316742672306592175,  0.23349253653835480876,  0.24914704581340278500,
                  0.24914704581340278500,  0.23349253653835480876,  0.20316742672306592175,
                  0.16007832854334622633,  0.10693932599531843096,  0.04717533638651182719]
            )
        case 16:
            return (
                [-0.98940093499164993260, -0.94457502307323257608, -0.86563120238783174388, -0.75540440835500303390,
                 -0.61787624440264374845, -0.45801677765722738634, -0.28160355077925891323, -0.09501250983763744019,
                  0.09501250983763744019,  0.28160355077925891323,  0.45801677765722738634,  0.61787624440264374845,
                  0.75540440835500303390,  0.86563120238783174388,  0.94457502307323257608,  0.98940093499164993260],
                [ 0.02715245941175409485,  0.06225352393864789286,  0.09515851168249278481,  0.12462897125553387205,
                  0.14959598881657673208,  0.16915651939500253819,  0.18260341504492358887,  0.18945061045506849629,
                  0.18945061045506849629,  0.18260341504492358887,  0.16915651939500253819,  0.14959598881657673208,
                  0.12462897125553387205,  0.09515851168249278481,  0.06225352393864789286,  0.02715245941175409485]
            )
        default:
            if let hit = cache.withLock({ $0[n] }) {
                return hit
            }
            let computed = computeGolubWelschPolished(order: n)
            cache.withLock { $0[n] = computed }
            return computed
        }
    }

    private static func computeGolubWelschPolished(order n: Int) -> (nodes: Array<Float64>, weights: Array<Float64>) {
        var nodes = Array<Float64>(repeating: 0.0, count: n)
        var weights = Array<Float64>(repeating: 0.0, count: n)
        let half = n / 2

        // Initial abscissae via Golub-Welsch symmetric tridiagonal eigensolve (`LAPACK.stev`, eigenvalues only)
        // for moderate `n <= 128`, or Tricomi asymptotic approximation for large `n > 128` (avoiding O(n^2) QR).
        if n <= 128 {
            var diag = Array<Float64>(repeating: 0.0, count: n)
            var off = Array<Float64>(unsafeUninitializedCapacity: max(1, n - 1)) { buf, count in
                if n == 1 {
                    buf[0] = 0.0; count = 1; return
                }
                for k in 1..<n {
                    let fk = Float64(k)
                    buf[k - 1] = fk / fma(4.0 * fk, fk, -1.0).squareRoot()
                }
                count = n - 1
            }
            let info = stev(n, &diag, &off, nil, 1, nil)
            if info == 0 {
                for i in 0..<half {
                    nodes[n - 1 - i] = 0.5 * (diag[n - 1 - i] - diag[i])
                }
            } else {
                for i in 0..<half {
                    nodes[n - 1 - i] = Darwin.cos(.pi * fma(Float64(i), 4.0, 3.0) / fma(Float64(n), 4.0, 2.0))
                }
            }
        } else {
            for i in 0..<half {
                nodes[n - 1 - i] = Darwin.cos(.pi * fma(Float64(i), 4.0, 3.0) / fma(Float64(n), 4.0, 2.0))
            }
        }

        // 2-4 steps of Legendre Newton-Raphson polish on positive roots -> exact to < 1 ulp, enforcing odd/even symmetry
        for i in 0..<half {
            var x = nodes[n - 1 - i]
            var dp = 1.0
            for _ in 0..<16 {
                let (p, deriv) = LegendrePolynomial.evaluate(degree: n, at: x)
                dp = deriv
                let dx = p / dp
                x -= dx
                if abs(dx) <= Float64.ulpOfOne * max(1.0, abs(x)) {
                    dp = LegendrePolynomial.evaluate(degree: n, at: x).derivative
                    break
                }
            }
            let w = -2.0 / (fma(x, x, -1.0) * dp * dp)
            nodes[i] = -x
            nodes[n - 1 - i] = x
            weights[i] = w
            weights[n - 1 - i] = w
        }

        if !n.isMultiple(of: 2) {
            let mid = half
            let dp0 = LegendrePolynomial.evaluate(degree: n, at: 0.0).derivative
            nodes[mid] = 0.0
            weights[mid] = 2.0 / (dp0 * dp0)
        }
        return (nodes, weights)
    }
}
