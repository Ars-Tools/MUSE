//
//  ClenshawCurtis+TanhSinh.swift
//  MUSE — Nested Clenshaw-Curtis Spectral Quadrature and Double-Exponential Tanh-Sinh Endpoint-Singular Quadrature
//
import Darwin
import Numerics
import Synchronization
import simd

// MARK: - Clenshaw-Curtis Quadrature on `[-1, 1]`

/// `n`-point Clenshaw–Curtis quadrature at Chebyshev extrema `x_k = -cos(k π / (n - 1))` on `[-1, 1]`,
/// exact for polynomials up to degree `n - 1` with strictly positive weights and nested node reuse.
public struct ClenshawCurtis: Sendable, Equatable {
    public let nodes: Array<Float64>
    public let weights: Array<Float64>

    @inlinable public var order: Int { nodes.count }
    @inlinable public var count: Int { nodes.count }

    public init(order n: Int) {
        precondition(n >= 1, "ClenshawCurtis order must be >= 1")
        let pair = Self.canonicalNodesAndWeights(order: n)
        self.nodes = pair.nodes
        self.weights = pair.weights
    }

    public static func rule<Scalar: QuadratureReal>(order n: Int, as _: Scalar.Type = Scalar.self) -> QuadratureRule1D<Scalar> {
        let cc = ClenshawCurtis(order: n)
        return QuadratureRule1D(nodes: cc.nodes.map { Scalar($0) }, weights: cc.weights.map { Scalar($0) })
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

    private static let cache = Mutex<Dictionary<Int, (nodes: Array<Float64>, weights: Array<Float64>)>>([:])

    private static func canonicalNodesAndWeights(order n: Int) -> (nodes: Array<Float64>, weights: Array<Float64>) {
        switch n {
        case 1:
            return ([0.0], [2.0])
        case 2:
            return ([-1.0, 1.0], [1.0, 1.0])
        case 3:
            return ([-1.0, 0.0, 1.0], [1.0 / 3.0, 4.0 / 3.0, 1.0 / 3.0])
        default:
            if let hit = cache.withLock({ $0[n] }) {
                return hit
            }
            let m = n - 1
            let fm = Float64(m)
            var nodes = Array<Float64>(repeating: 0.0, count: n)
            var weights = Array<Float64>(repeating: 0.0, count: n)
            nodes[0] = -1.0
            nodes[m] = 1.0
            for k in 1..<m {
                nodes[k] = -Darwin.cos(Float64(k) * .pi / fm)
            }
            let halfM = m / 2
            for k in 0...(m / 2) {
                let ck = (k == 0 || k == m) ? 1.0 : 2.0
                var sum = 1.0
                if halfM >= 1 {
                    for j in 1...halfM {
                        let bj = (2 * j == m) ? 1.0 : 2.0
                        let denom = Float64(4 * j * j - 1)
                        let angle = Float64(2 * j * k) * .pi / fm
                        sum -= (bj / denom) * Darwin.cos(angle)
                    }
                }
                let wk = (ck / fm) * sum
                weights[k] = wk
                weights[m - k] = wk
            }
            let result = (nodes, weights)
            cache.withLock { $0[n] = result }
            return result
        }
    }
}

// MARK: - Double-Exponential Tanh-Sinh Quadrature (Endpoint Singularities)

/// Takahashi–Mori double-exponential `tanh((π/2) sinh t)` quadrature on `(-1, 1)`.
/// Achieves exponential convergence on integrands with algebraic or logarithmic endpoint singularities
/// (such as `1 / sqrt(1 - x^2)`, `x^{-s}`, `log(x)`), while keeping all abscissae strictly inside `(-1, 1)`.
public struct TanhSinh: Sendable, Equatable {
    /// Abscissae strictly inside `(-1, 1)` in ascending order.
    public let nodes: Array<Float64>
    /// Exact cancellation-free distance `1 + nodes[i]` from the lower endpoint `-1`.
    public let lowerOffsets: Array<Float64>
    /// Exact cancellation-free distance `1 - nodes[i]` from the upper endpoint `+1`.
    public let upperOffsets: Array<Float64>
    /// Quadrature weights on `[-1, 1]`.
    public let weights: Array<Float64>

    @inlinable public var count: Int { nodes.count }

    /// Constructs a Tanh–Sinh rule with step `h = maxAbscissa / 2^level` over `[-maxAbscissa, +maxAbscissa]`.
    public init(level: Int = 7, maxAbscissa tMax: Float64 = 5.2) {
        let clampedLevel = max(1, min(level, 14))
        let halfPts = 1 << clampedLevel
        let h = tMax / Float64(halfPts)
        self.init(halfPoints: halfPts, step: h)
    }

    /// Constructs a Tanh–Sinh rule from explicit half-width point count and step size `h > 0`.
    public init(halfPoints: Int, step h: Float64) {
        precondition(halfPoints >= 1 && h > 0 && h.isFinite, "TanhSinh requires halfPoints >= 1 and finite step > 0")
        let halfPi = 0.5 * Float64.pi

        var posOffsets = Array<Float64>()
        var posNodes = Array<Float64>()
        var posWeights = Array<Float64>()
        posOffsets.reserveCapacity(halfPoints)
        posNodes.reserveCapacity(halfPoints)
        posWeights.reserveCapacity(halfPoints)

        for k in 1...halfPoints {
            let t = Float64(k) * h
            let sh = Darwin.sinh(t)
            let ch = Darwin.cosh(t)
            let u = halfPi * sh
            // Guard against cosh(u) overflow while retaining all numerically active weights > 1e-300
            if u > 340.0 { break }
            let chU = Darwin.cosh(u)
            let w = (h * halfPi * ch) / (chU * chU)
            if w <= Float64.leastNormalMagnitude { break }
            // Cancellation-free distance from +1: 1 - tanh(u) = exp(-u) / cosh(u) (accurate down to ~1e-300!)
            let delta = Darwin.exp(-u) / chU
            if delta <= Float64.leastNormalMagnitude { break }
            let rawX = 1.0 - delta
            let x = rawX < 1.0 ? rawX : Float64(1.0).nextDown
            posNodes.append(x)
            posOffsets.append(delta)
            posWeights.append(w)
        }

        let m = posNodes.count
        let total = 2 * m + 1
        var allNodes = Array<Float64>(repeating: 0.0, count: total)
        var allLo = Array<Float64>(repeating: 1.0, count: total)
        var allHi = Array<Float64>(repeating: 1.0, count: total)
        var allWeights = Array<Float64>(repeating: 0.0, count: total)

        for idx in 0..<m {
            let rev = m - 1 - idx
            let xPos = posNodes[rev]
            let dSmall = posOffsets[rev]
            let dLarge = 1.0 + xPos
            let w = posWeights[rev]

            allNodes[idx] = -xPos
            allLo[idx] = dSmall
            allHi[idx] = dLarge
            allWeights[idx] = w

            let right = m + 1 + idx
            allNodes[right] = xPos
            allLo[right] = dLarge
            allHi[right] = dSmall
            allWeights[right] = w
        }

        allNodes[m] = 0.0
        allLo[m] = 1.0
        allHi[m] = 1.0
        allWeights[m] = h * halfPi

        self.nodes = allNodes
        self.lowerOffsets = allLo
        self.upperOffsets = allHi
        self.weights = allWeights
    }

    @inlinable
    public var rule1D: QuadratureRule1D<Float64> {
        QuadratureRule1D(nodes: nodes, weights: weights)
    }

    @inlinable
    public func integrate(over range: ClosedRange<Float64> = -1...1, integrand: (Float64) -> Float64) -> Float64 {
        let halfSpan = 0.5 * (range.upperBound - range.lowerBound)
        var sum = 0.0
        for i in 0..<nodes.count {
            let x = nodes[i] < 0.0
                ? fma(halfSpan, lowerOffsets[i], range.lowerBound)
                : fma(-halfSpan, upperOffsets[i], range.upperBound)
            sum = fma(weights[i], integrand(x), sum)
        }
        return halfSpan * sum
    }

    @_disfavoredOverload
    @inlinable
    public func integrate(over range: ClosedRange<Float64> = -1...1, integrand: (Float64) -> Complex128) -> Complex128 {
        let halfSpan = 0.5 * (range.upperBound - range.lowerBound)
        var sum = Complex128.zero
        for i in 0..<nodes.count {
            let x = nodes[i] < 0.0
                ? fma(halfSpan, lowerOffsets[i], range.lowerBound)
                : fma(-halfSpan, upperOffsets[i], range.upperBound)
            sum += integrand(x) * Complex128(real: weights[i], imag: 0)
        }
        return sum * Complex128(real: halfSpan, imag: 0)
    }

    /// Integrates an endpoint-singular function over `[a, b]` supplying `(x, x - a, b - x)` free of catastrophic cancellation.
    @inlinable
    public func integrateEndpointSingular(
        over range: ClosedRange<Float64> = -1...1,
        integrand: (_ x: Float64, _ distLower: Float64, _ distUpper: Float64) -> Float64
    ) -> Float64 {
        let halfSpan = 0.5 * (range.upperBound - range.lowerBound)
        let mid = halfSpan + range.lowerBound
        var sum = 0.0
        for i in 0..<nodes.count {
            let x = fma(nodes[i], halfSpan, mid)
            let dLo = halfSpan * lowerOffsets[i]
            let dHi = halfSpan * upperOffsets[i]
            sum = fma(weights[i], integrand(x, dLo, dHi), sum)
        }
        return halfSpan * sum
    }

    /// Adaptive multi-level double-exponential integration halving step `h` until relative/absolute error <= `tolerance`.
    public static func integrateAdaptive(
        over range: ClosedRange<Float64> = -1...1,
        tolerance: Float64 = 1e-12,
        maxLevel: Int = 9,
        maxAbscissa: Float64 = 5.2,
        integrand: (Float64) -> Float64
    ) -> Float64 {
        let clampedMax = max(4, min(maxLevel, 12))
        var prev = TanhSinh(level: 4, maxAbscissa: maxAbscissa).integrate(over: range, integrand: integrand)
        for lv in 5...clampedMax {
            let curr = TanhSinh(level: lv, maxAbscissa: maxAbscissa).integrate(over: range, integrand: integrand)
            let err = abs(curr - prev)
            if err <= tolerance * max(1.0, abs(curr)) {
                return curr
            }
            prev = curr
        }
        return prev
    }

    /// Adaptive multi-level double-exponential complex integration over `range`.
    @_disfavoredOverload
    public static func integrateAdaptive(
        over range: ClosedRange<Float64> = -1...1,
        tolerance: Float64 = 1e-12,
        maxLevel: Int = 9,
        maxAbscissa: Float64 = 5.2,
        integrand: (Float64) -> Complex128
    ) -> Complex128 {
        let clampedMax = max(4, min(maxLevel, 12))
        var prev = TanhSinh(level: 4, maxAbscissa: maxAbscissa).integrate(over: range, integrand: integrand)
        for lv in 5...clampedMax {
            let curr = TanhSinh(level: lv, maxAbscissa: maxAbscissa).integrate(over: range, integrand: integrand)
            let err = (curr - prev).magnitude
            if err <= tolerance * max(1.0, curr.magnitude) {
                return curr
            }
            prev = curr
        }
        return prev
    }
}
