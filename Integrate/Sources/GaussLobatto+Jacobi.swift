//
//  GaussLobatto+Jacobi.swift
//  MUSE — Gauss-Legendre-Lobatto (SEM/Nodal FEM) and General Gauss-Jacobi / Gauss-Chebyshev Quadrature
//
import Darwin
import func LAPACK.stev
import Numerics
import Synchronization
import simd

// MARK: - Gauss-Legendre-Lobatto Quadrature (`[-1, 1]` including endpoints `±1`, exact up to degree `2n - 3`)

public struct GaussLobatto: Sendable, Equatable {
    /// Lobatto abscissae in `[-1, 1]` (`nodes.first == -1`, `nodes.last == +1`).
    public let nodes: Array<Float64>
    /// Quadrature weights on `[-1, 1]` summing to `2`.
    public let weights: Array<Float64>

    @inlinable public var order: Int { nodes.count }
    @inlinable public var count: Int { nodes.count }

    public init(order n: Int) {
        precondition(n >= 2, "GaussLobatto order must be >= 2")
        let pair = Self.canonicalNodesAndWeights(order: n)
        self.nodes = pair.nodes
        self.weights = pair.weights
    }

    public static func rule<Scalar: QuadratureReal>(order n: Int, as _: Scalar.Type = Scalar.self) -> QuadratureRule1D<Scalar> {
        let gll = GaussLobatto(order: n)
        return QuadratureRule1D(nodes: gll.nodes.map { Scalar($0) }, weights: gll.weights.map { Scalar($0) })
    }

    @inlinable
    public func mapped(to range: ClosedRange<Float64>) -> QuadratureRule1D<Float64> {
        QuadratureRule1D(nodes: nodes, weights: weights).mapped(to: range)
    }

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

    private static let cache = Mutex<Dictionary<Int, (nodes: Array<Float64>, weights: Array<Float64>)>>([:])

    private static func canonicalNodesAndWeights(order n: Int) -> (nodes: Array<Float64>, weights: Array<Float64>) {
        switch n {
        case 2:
            return ([-1.0, 1.0], [1.0, 1.0])
        case 3:
            return ([-1.0, 0.0, 1.0], [1.0 / 3.0, 4.0 / 3.0, 1.0 / 3.0])
        case 4:
            let a = 1.0 / 5.0.squareRoot()
            return ([-1.0, -a, a, 1.0], [1.0 / 6.0, 5.0 / 6.0, 5.0 / 6.0, 1.0 / 6.0])
        case 5:
            let a = (3.0 / 7.0).squareRoot()
            return ([-1.0, -a, 0.0, a, 1.0], [0.1, 49.0 / 90.0, 32.0 / 45.0, 49.0 / 90.0, 0.1])
        default:
            if let hit = cache.withLock({ $0[n] }) {
                return hit
            }
            let computed = computePolished(order: n)
            cache.withLock { $0[n] = computed }
            return computed
        }
    }

    private static func computePolished(order n: Int) -> (nodes: Array<Float64>, weights: Array<Float64>) {
        var nodes = Array<Float64>(repeating: 0.0, count: n)
        var weights = Array<Float64>(repeating: 0.0, count: n)
        let m = n - 1
        let nm = Float64(n * m)
        let endWeight = 2.0 / nm
        nodes[0] = -1.0
        nodes[n - 1] = 1.0
        weights[0] = endWeight
        weights[n - 1] = endWeight

        // Interior nodes are roots of P'_m(x) = (n/2) P_{n-2}^{(1, 1)}(x)
        let seed = GaussJacobi(order: n - 2, alpha: 1.0, beta: 1.0).nodes
        let halfInterior = (n - 2) / 2
        for k in 0..<halfInterior {
            let posIdx = (n - 2) - 1 - k
            var x = 0.5 * (seed[posIdx] - seed[k])
            var pm = 0.0
            for _ in 0..<16 {
                let eval = LegendrePolynomial.evaluate(degree: m, at: x)
                pm = eval.value
                let dpm = eval.derivative
                // (1 - x^2) P''_m(x) = 2 x P'_m(x) - m(m+1) P_m(x)
                let oneMinusX2 = fma(-x, x, 1.0)
                let d2pm = fma(2.0 * x, dpm, -nm * pm) / oneMinusX2
                let dx = dpm / d2pm
                x -= dx
                if abs(dx) <= Float64.ulpOfOne * max(1.0, abs(x)) {
                    pm = LegendrePolynomial.evaluate(degree: m, at: x).value
                    break
                }
            }
            let w = 2.0 / (nm * pm * pm)
            nodes[1 + k] = -x
            nodes[n - 2 - k] = x
            weights[1 + k] = w
            weights[n - 2 - k] = w
        }

        if !n.isMultiple(of: 2) {
            let mid = n / 2
            let pm0 = LegendrePolynomial.evaluate(degree: m, at: 0.0).value
            nodes[mid] = 0.0
            weights[mid] = 2.0 / (nm * pm0 * pm0)
        }
        return (nodes, weights)
    }
}

// MARK: - General Gauss-Jacobi & Gauss-Chebyshev Quadrature

/// `n`-point Gauss–Jacobi quadrature on `[-1, 1]` with weight `(1 - x)^alpha * (1 + x)^beta` (`alpha > -1, beta > -1`),
/// exact for algebraic polynomials `f(x)` up to degree `2n - 1`:
/// `∫_{-1}^{1} (1 - x)^alpha (1 + x)^beta f(x) dx ≈ ∑_{i=0}^{n-1} weights[i] * f(nodes[i])`.
public struct GaussJacobi: Sendable, Equatable {
    public let alpha: Float64
    public let beta: Float64
    public let nodes: Array<Float64>
    public let weights: Array<Float64>

    @inlinable public var order: Int { nodes.count }
    @inlinable public var count: Int { nodes.count }

    public init(order n: Int, alpha: Float64, beta: Float64) {
        precondition(n >= 1, "GaussJacobi order must be >= 1")
        precondition(alpha > -1.0 && beta > -1.0 && alpha.isFinite && beta.isFinite,
                     "GaussJacobi requires finite alpha > -1 and beta > -1")
        self.alpha = alpha
        self.beta = beta
        let pair = Self.buildNodesAndWeights(order: n, alpha: alpha, beta: beta)
        self.nodes = pair.nodes
        self.weights = pair.weights
    }

    /// Gauss–Chebyshev of the first kind (`alpha = beta = -1/2`, weight `1 / sqrt(1 - x^2)`).
    @inlinable
    public static func chebyshevFirstKind(order n: Int) -> Self {
        Self(order: n, alpha: -0.5, beta: -0.5)
    }

    /// Gauss–Chebyshev of the second kind (`alpha = beta = +1/2`, weight `sqrt(1 - x^2)`).
    @inlinable
    public static func chebyshevSecondKind(order n: Int) -> Self {
        Self(order: n, alpha: 0.5, beta: 0.5)
    }

    public static func rule<Scalar: QuadratureReal>(
        order n: Int,
        alpha: Float64,
        beta: Float64,
        as _: Scalar.Type = Scalar.self
    ) -> QuadratureRule1D<Scalar> {
        let gj = GaussJacobi(order: n, alpha: alpha, beta: beta)
        return QuadratureRule1D(nodes: gj.nodes.map { Scalar($0) }, weights: gj.weights.map { Scalar($0) })
    }

    /// Evaluates `∑_i weights[i] * integrand(nodes[i])` approximating `∫_{-1}^{1} (1 - x)^α (1 + x)^β integrand(x) dx`.
    @inlinable
    public func integrate(_ integrand: (Float64) -> Float64) -> Float64 {
        QuadratureRule1D(nodes: nodes, weights: weights).evaluate(integrand)
    }

    /// Evaluates `∑_i weights[i] * integrand(nodes[i])` for a complex-valued `integrand`.
    @_disfavoredOverload
    @inlinable
    public func integrate(_ integrand: (Float64) -> Complex128) -> Complex128 {
        QuadratureRule1D(nodes: nodes, weights: weights).evaluate(integrand)
    }

    private static func buildNodesAndWeights(order n: Int, alpha: Float64, beta: Float64) -> (nodes: Array<Float64>, weights: Array<Float64>) {
        switch (alpha, beta) {
        case (0.0, 0.0):
            let gl = GaussLegendre(order: n)
            return (gl.nodes, gl.weights)

        case (-0.5, -0.5):
            let fn = Float64(n)
            let w = Float64.pi / fn
            let nodes = (0..<n).map { i in
                -Darwin.cos(Float64(2 * i + 1) * .pi / (2.0 * fn))
            }
            return (nodes, Array(repeating: w, count: n))

        case (0.5, 0.5):
            let denom = Float64(n + 1)
            var nodes = Array<Float64>(repeating: 0.0, count: n)
            var weights = Array<Float64>(repeating: 0.0, count: n)
            for i in 0..<n {
                let th = Float64(i + 1) * .pi / denom
                let s = Darwin.sin(th)
                nodes[i] = -Darwin.cos(th)
                weights[i] = (.pi / denom) * (s * s)
            }
            return (nodes, weights)

        default:
            let ab = alpha + beta
            let logMu0 = (ab + 1.0) * Darwin.log(2.0)
                + Darwin.lgamma(alpha + 1.0).0
                + Darwin.lgamma(beta + 1.0).0
                - Darwin.lgamma(ab + 2.0).0
            let mu0 = Darwin.exp(logMu0)

            if n == 1 {
                return ([(beta - alpha) / (ab + 2.0)], [mu0])
            }

            var diag = Array<Float64>(repeating: 0.0, count: n)
            var off = Array<Float64>(repeating: 0.0, count: n - 1)
            let b2MinusA2 = beta * beta - alpha * alpha

            for k in 0..<n {
                let nab = 2.0 * Float64(k) + ab
                if k == 0 && abs(ab) < 1e-14 {
                    diag[0] = (beta - alpha) / (ab + 2.0)
                } else if abs(b2MinusA2) > 0.0 {
                    diag[k] = b2MinusA2 / (nab * (nab + 2.0))
                }
            }

            // At k = 1, (k + alpha + beta) and (2k + alpha + beta - 1) both equal (1 + ab) and cancel analytically!
            let e1Sq = 4.0 * (1.0 + alpha) * (1.0 + beta) / ((2.0 + ab) * (2.0 + ab) * (3.0 + ab))
            off[0] = max(0.0, e1Sq).squareRoot()

            if n >= 3 {
                for k in 2..<n {
                    let fk = Float64(k)
                    let nab = 2.0 * fk + ab
                    let num = 4.0 * fk * (fk + alpha) * (fk + beta) * (fk + ab)
                    let den = nab * nab * (nab - 1.0) * (nab + 1.0)
                    off[k - 1] = max(0.0, num / den).squareRoot()
                }
            }

            var zMat = Array<Float64>(repeating: 0.0, count: n * n)
            var work = Array<Float64>(repeating: 0.0, count: max(1, 2 * n - 2))
            let info = stev(n, &diag, &off, &zMat, n, &work)
            precondition(info == 0, "GaussJacobi Golub-Welsch stev failed with info=\(info)")

            var weights = Array<Float64>(repeating: 0.0, count: n)
            for i in 0..<n {
                let z0 = zMat[i * n]
                weights[i] = mu0 * (z0 * z0)
            }
            return (diag, weights)
        }
    }
}
