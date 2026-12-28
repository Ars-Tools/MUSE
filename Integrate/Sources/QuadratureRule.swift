//
//  QuadratureRule.swift
//  MUSE — Core 1D/2D/3D Quadrature Rule Containers, BLAS/SIMD Reductions, and Legendre Polynomials
//
import Accelerate
import func BLAS.dot
import func BLAS.gemv
import Numerics
import simd

/// Floating-point scalar supporting hardware-accelerated quadrature (`Float32` and `Float64`).
public protocol QuadratureReal: BinaryFloatingPoint, SIMDScalar, BitwiseCopyable, Codable, Sendable
where RawSignificand: FixedWidthInteger,
      SIMD2Storage: Sendable,
      SIMD4Storage: Sendable {
    associatedtype ComplexScalar: AdditiveArithmetic & BitwiseCopyable & Sendable

    @inlinable static func affineMap(nodes: Array<Self>, halfSpan: Self, midpoint: Self, into out: inout Array<Self>)
    @inlinable static func affineMapBuffer(nodes: UnsafePointer<Self>, count: Int, halfSpan: Self, midpoint: Self, into out: UnsafeMutablePointer<Self>)
    @inlinable static func weightedSum(count: Int, values: UnsafePointer<Self>, weights: UnsafePointer<Self>) -> Self
    @inlinable static func weightedComplexSum(count: Int, scale: Self, values: UnsafePointer<ComplexScalar>, weights: UnsafePointer<Self>) -> ComplexScalar
}

extension Float32: QuadratureReal {
    public typealias ComplexScalar = Complex64

    @inlinable
    public static func affineMap(nodes: Array<Float32>, halfSpan: Float32, midpoint: Float32, into out: inout Array<Float32>) {
        let n = nodes.count
        if out.count != n { out = Array<Float32>(repeating: 0, count: n) }
        guard n > 0 else { return }
        var hs = halfSpan
        var mid = midpoint
        vDSP_vsmsa(nodes, 1, &hs, &mid, &out, 1, vDSP_Length(n))
    }

    @inlinable
    public static func affineMapBuffer(nodes: UnsafePointer<Float32>, count: Int, halfSpan: Float32, midpoint: Float32, into out: UnsafeMutablePointer<Float32>) {
        guard count > 0 else { return }
        var hs = halfSpan
        var mid = midpoint
        vDSP_vsmsa(nodes, 1, &hs, &mid, out, 1, vDSP_Length(count))
    }

    @inlinable
    public static func weightedSum(count: Int, values: UnsafePointer<Float32>, weights: UnsafePointer<Float32>) -> Float32 {
        guard count > 0 else { return 0 }
        return dot(count, values, 1, weights, 1)
    }

    @inlinable
    public static func weightedComplexSum(count: Int, scale: Float32, values: UnsafePointer<Complex64>, weights: UnsafePointer<Float32>) -> Complex64 {
        guard count > 0 else { return .zero }
        var outReIm: SIMD2<Float32> = .zero
        let valFloats = UnsafeRawPointer(values).assumingMemoryBound(to: Float32.self)
        withUnsafeMutablePointer(to: &outReIm) { ptr in
            let outFloats = UnsafeMutableRawPointer(ptr).assumingMemoryBound(to: Float32.self)
            gemv(2, count, scale, valFloats, 2, .N, weights, 1, 0, outFloats, 1)
        }
        return Complex64(real: outReIm.x, imag: outReIm.y)
    }
}

extension Float64: QuadratureReal {
    public typealias ComplexScalar = Complex128

    @inlinable
    public static func affineMap(nodes: Array<Float64>, halfSpan: Float64, midpoint: Float64, into out: inout Array<Float64>) {
        let n = nodes.count
        if out.count != n { out = Array<Float64>(repeating: 0, count: n) }
        guard n > 0 else { return }
        var hs = halfSpan
        var mid = midpoint
        vDSP_vsmsaD(nodes, 1, &hs, &mid, &out, 1, vDSP_Length(n))
    }

    @inlinable
    public static func affineMapBuffer(nodes: UnsafePointer<Float64>, count: Int, halfSpan: Float64, midpoint: Float64, into out: UnsafeMutablePointer<Float64>) {
        guard count > 0 else { return }
        var hs = halfSpan
        var mid = midpoint
        vDSP_vsmsaD(nodes, 1, &hs, &mid, out, 1, vDSP_Length(count))
    }

    @inlinable
    public static func weightedSum(count: Int, values: UnsafePointer<Float64>, weights: UnsafePointer<Float64>) -> Float64 {
        guard count > 0 else { return 0 }
        return dot(count, values, 1, weights, 1)
    }

    @inlinable
    public static func weightedComplexSum(count: Int, scale: Float64, values: UnsafePointer<Complex128>, weights: UnsafePointer<Float64>) -> Complex128 {
        guard count > 0 else { return .zero }
        var outReIm: SIMD2<Float64> = .zero
        let valDoubles = UnsafeRawPointer(values).assumingMemoryBound(to: Float64.self)
        withUnsafeMutablePointer(to: &outReIm) { ptr in
            let outDoubles = UnsafeMutableRawPointer(ptr).assumingMemoryBound(to: Float64.self)
            gemv(2, count, scale, valDoubles, 2, .N, weights, 1, 0, outDoubles, 1)
        }
        return Complex128(real: outReIm.x, imag: outReIm.y)
    }
}

// MARK: - 1D, 2D, and 3D Quadrature Rule Containers

/// 1D quadrature rule storing abscissae (`nodes`) and quadrature `weights`.
public struct QuadratureRule1D<Scalar: QuadratureReal>: Sendable, Equatable {
    public let nodes: Array<Scalar>
    public let weights: Array<Scalar>

    @inlinable public var order: Int { nodes.count }
    @inlinable public var count: Int { nodes.count }
    @inlinable public var anchor: Array<Scalar> { nodes }
    @inlinable public var weight: Array<Scalar> { weights }

    @inlinable
    public init(nodes: Array<Scalar>, weights: Array<Scalar>) {
        precondition(nodes.count == weights.count, "nodes.count must equal weights.count")
        self.nodes = nodes
        self.weights = weights
    }

    /// Affine-maps a canonical `[-1, 1]` rule onto `[range.lowerBound, range.upperBound]`.
    @inlinable
    public func mapped(to range: ClosedRange<Scalar>) -> Self {
        let halfSpan = Scalar(0.5) * (range.upperBound - range.lowerBound)
        let midpoint = halfSpan + range.lowerBound
        var mappedNodes = Array<Scalar>(repeating: .zero, count: nodes.count)
        Scalar.affineMap(nodes: nodes, halfSpan: halfSpan, midpoint: midpoint, into: &mappedNodes)
        let mappedWeights = weights.map { $0 * halfSpan }
        return Self(nodes: mappedNodes, weights: mappedWeights)
    }

    /// Evaluates `∑_i weights[i] * integrand(nodes[i])` directly on the rule's stored nodes/weights.
    @inlinable
    public func evaluate(_ integrand: (Scalar) -> Scalar) -> Scalar {
        let n = nodes.count
        guard n > 0 else { return .zero }
        var vals = Array<Scalar>(unsafeUninitializedCapacity: n) { buf, initialized in
            for i in 0..<n { buf[i] = integrand(nodes[i]) }
            initialized = n
        }
        return Scalar.weightedSum(count: n, values: &vals, weights: weights)
    }

    /// Evaluates `∑_i weights[i] * integrand(nodes[i])` for complex integrands.
    @_disfavoredOverload
    @inlinable
    public func evaluate(_ integrand: (Scalar) -> Scalar.ComplexScalar) -> Scalar.ComplexScalar {
        let n = nodes.count
        guard n > 0 else { return .zero }
        var vals = Array<Scalar.ComplexScalar>(unsafeUninitializedCapacity: n) { buf, initialized in
            for i in 0..<n { buf[i] = integrand(nodes[i]) }
            initialized = n
        }
        return Scalar.weightedComplexSum(count: n, scale: 1, values: &vals, weights: weights)
    }

    /// Integrates over `range` assuming `self` is defined on canonical `[-1, 1]`.
    @inlinable
    public func integrate(over range: ClosedRange<Scalar>, integrand: (Scalar) -> Scalar) -> Scalar {
        let n = nodes.count
        guard n > 0 else { return .zero }
        let halfSpan = Scalar(0.5) * (range.upperBound - range.lowerBound)
        let midpoint = halfSpan + range.lowerBound
        let buf = UnsafeMutablePointer<Scalar>.allocate(capacity: 2 * n)
        defer { buf.deallocate() }
        let xPtr = buf
        let yPtr = buf.advanced(by: n)
        Scalar.affineMapBuffer(nodes: nodes, count: n, halfSpan: halfSpan, midpoint: midpoint, into: xPtr)
        for i in 0..<n {
            yPtr[i] = integrand(xPtr[i])
        }
        return halfSpan * Scalar.weightedSum(count: n, values: yPtr, weights: weights)
    }

    /// Integrates a complex integrand over `range` assuming `self` is defined on canonical `[-1, 1]`.
    @_disfavoredOverload
    @inlinable
    public func integrate(over range: ClosedRange<Scalar>, integrand: (Scalar) -> Scalar.ComplexScalar) -> Scalar.ComplexScalar {
        let n = nodes.count
        guard n > 0 else { return .zero }
        let halfSpan = Scalar(0.5) * (range.upperBound - range.lowerBound)
        let midpoint = halfSpan + range.lowerBound
        let xPtr = UnsafeMutablePointer<Scalar>.allocate(capacity: n)
        defer { xPtr.deallocate() }
        let yPtr = UnsafeMutablePointer<Scalar.ComplexScalar>.allocate(capacity: n)
        defer { yPtr.deallocate() }
        Scalar.affineMapBuffer(nodes: nodes, count: n, halfSpan: halfSpan, midpoint: midpoint, into: xPtr)
        for i in 0..<n {
            yPtr[i] = integrand(xPtr[i])
        }
        return Scalar.weightedComplexSum(count: n, scale: halfSpan, values: yPtr, weights: weights)
    }

    /// Integrates a `SIMD` vector-valued integrand over `range` assuming `self` is defined on `[-1, 1]`.
    @_disfavoredOverload
    @inlinable
    public func integrate<V: SIMD>(over range: ClosedRange<Scalar>, integrand: (Scalar) -> V) -> V where V.Scalar == Scalar {
        let n = nodes.count
        guard n > 0 else { return .zero }
        let halfSpan = Scalar(0.5) * (range.upperBound - range.lowerBound)
        let midpoint = halfSpan + range.lowerBound
        var acc = V.zero
        for i in 0..<n {
            let x = nodes[i] * halfSpan + midpoint
            acc += integrand(x) * weights[i]
        }
        return acc * halfSpan
    }

    /// Vectorized batch-pointer 1D real integration over `range` (assuming canonical `[-1, 1]` rule).
    @inlinable
    public func integrate(
        over range: ClosedRange<Scalar>,
        integrand: (UnsafeBufferPointer<Scalar>, UnsafeMutableBufferPointer<Scalar>) -> Void
    ) -> Scalar {
        let n = nodes.count
        guard n > 0 else { return .zero }
        let halfSpan = Scalar(0.5) * (range.upperBound - range.lowerBound)
        let midpoint = halfSpan + range.lowerBound
        let buf = UnsafeMutablePointer<Scalar>.allocate(capacity: n)
        defer { buf.deallocate() }
        Scalar.affineMapBuffer(nodes: nodes, count: n, halfSpan: halfSpan, midpoint: midpoint, into: buf)
        let mutBuf = UnsafeMutableBufferPointer(start: buf, count: n)
        integrand(UnsafeBufferPointer(mutBuf), mutBuf)
        return halfSpan * Scalar.weightedSum(count: n, values: buf, weights: weights)
    }

    /// Vectorized batch-pointer 1D complex integration over `range` (assuming canonical `[-1, 1]` rule).
    @_disfavoredOverload
    @inlinable
    public func integrate(
        over range: ClosedRange<Scalar>,
        integrand: (UnsafeBufferPointer<Scalar>, UnsafeMutableBufferPointer<Scalar.ComplexScalar>) -> Void
    ) -> Scalar.ComplexScalar {
        let n = nodes.count
        guard n > 0 else { return .zero }
        let halfSpan = Scalar(0.5) * (range.upperBound - range.lowerBound)
        let midpoint = halfSpan + range.lowerBound
        let xPtr = UnsafeMutablePointer<Scalar>.allocate(capacity: n)
        defer { xPtr.deallocate() }
        let zPtr = UnsafeMutablePointer<Scalar.ComplexScalar>.allocate(capacity: n)
        defer { zPtr.deallocate() }
        Scalar.affineMapBuffer(nodes: nodes, count: n, halfSpan: halfSpan, midpoint: midpoint, into: xPtr)
        integrand(UnsafeBufferPointer(start: xPtr, count: n), UnsafeMutableBufferPointer(start: zPtr, count: n))
        return Scalar.weightedComplexSum(count: n, scale: halfSpan, values: zPtr, weights: weights)
    }
}

/// 2D quadrature rule storing 2D `points` and `weights`.
public struct QuadratureRule2D<Scalar: QuadratureReal>: Sendable, Equatable {
    public let points: Array<SIMD2<Scalar>>
    public let weights: Array<Scalar>

    @inlinable public var count: Int { points.count }

    @inlinable
    public init(points: Array<SIMD2<Scalar>>, weights: Array<Scalar>) {
        precondition(points.count == weights.count, "points.count must equal weights.count")
        self.points = points
        self.weights = weights
    }

    @inlinable
    public func integrate(_ integrand: (SIMD2<Scalar>) -> Scalar) -> Scalar {
        let n = points.count
        guard n > 0 else { return .zero }
        var vals = Array<Scalar>(unsafeUninitializedCapacity: n) { buf, initialized in
            for i in 0..<n { buf[i] = integrand(points[i]) }
            initialized = n
        }
        return Scalar.weightedSum(count: n, values: &vals, weights: weights)
    }

    @_disfavoredOverload
    @inlinable
    public func integrate(_ integrand: (SIMD2<Scalar>) -> Scalar.ComplexScalar) -> Scalar.ComplexScalar {
        let n = points.count
        guard n > 0 else { return .zero }
        var vals = Array<Scalar.ComplexScalar>(unsafeUninitializedCapacity: n) { buf, initialized in
            for i in 0..<n { buf[i] = integrand(points[i]) }
            initialized = n
        }
        return Scalar.weightedComplexSum(count: n, scale: 1, values: &vals, weights: weights)
    }

    @_disfavoredOverload
    @inlinable
    public func integrate<V: SIMD>(_ integrand: (SIMD2<Scalar>) -> V) -> V where V.Scalar == Scalar {
        var acc = V.zero
        for i in 0..<points.count {
            acc += integrand(points[i]) * weights[i]
        }
        return acc
    }

    @inlinable
    public func integrate(
        _ integrand: (UnsafeBufferPointer<SIMD2<Scalar>>, UnsafeMutableBufferPointer<Scalar>) -> Void
    ) -> Scalar {
        let n = points.count
        guard n > 0 else { return .zero }
        let yPtr = UnsafeMutablePointer<Scalar>.allocate(capacity: n)
        defer { yPtr.deallocate() }
        points.withUnsafeBufferPointer { ptsBuf in
            integrand(ptsBuf, UnsafeMutableBufferPointer(start: yPtr, count: n))
        }
        return Scalar.weightedSum(count: n, values: yPtr, weights: weights)
    }

    @_disfavoredOverload
    @inlinable
    public func integrate(
        _ integrand: (UnsafeBufferPointer<SIMD2<Scalar>>, UnsafeMutableBufferPointer<Scalar.ComplexScalar>) -> Void
    ) -> Scalar.ComplexScalar {
        let n = points.count
        guard n > 0 else { return .zero }
        let zPtr = UnsafeMutablePointer<Scalar.ComplexScalar>.allocate(capacity: n)
        defer { zPtr.deallocate() }
        points.withUnsafeBufferPointer { ptsBuf in
            integrand(ptsBuf, UnsafeMutableBufferPointer(start: zPtr, count: n))
        }
        return Scalar.weightedComplexSum(count: n, scale: 1, values: zPtr, weights: weights)
    }
}

/// 3D quadrature rule storing 3D `points` and `weights`.
public struct QuadratureRule3D<Scalar: QuadratureReal>: Sendable, Equatable {
    public let points: Array<SIMD3<Scalar>>
    public let weights: Array<Scalar>

    @inlinable public var count: Int { points.count }

    @inlinable
    public init(points: Array<SIMD3<Scalar>>, weights: Array<Scalar>) {
        precondition(points.count == weights.count, "points.count must equal weights.count")
        self.points = points
        self.weights = weights
    }

    @inlinable
    public func integrate(_ integrand: (SIMD3<Scalar>) -> Scalar) -> Scalar {
        let n = points.count
        guard n > 0 else { return .zero }
        var vals = Array<Scalar>(unsafeUninitializedCapacity: n) { buf, initialized in
            for i in 0..<n { buf[i] = integrand(points[i]) }
            initialized = n
        }
        return Scalar.weightedSum(count: n, values: &vals, weights: weights)
    }

    @_disfavoredOverload
    @inlinable
    public func integrate(_ integrand: (SIMD3<Scalar>) -> Scalar.ComplexScalar) -> Scalar.ComplexScalar {
        let n = points.count
        guard n > 0 else { return .zero }
        var vals = Array<Scalar.ComplexScalar>(unsafeUninitializedCapacity: n) { buf, initialized in
            for i in 0..<n { buf[i] = integrand(points[i]) }
            initialized = n
        }
        return Scalar.weightedComplexSum(count: n, scale: 1, values: &vals, weights: weights)
    }

    @_disfavoredOverload
    @inlinable
    public func integrate<V: SIMD>(_ integrand: (SIMD3<Scalar>) -> V) -> V where V.Scalar == Scalar {
        var acc = V.zero
        for i in 0..<points.count {
            acc += integrand(points[i]) * weights[i]
        }
        return acc
    }
}

// MARK: - Legendre Polynomial & Derivative Evaluator

public enum LegendrePolynomial {
    /// Evaluates `(P_n(x), P'_n(x))` on `(-1, 1)` using `fma` Bonnet three-term recurrence.
    @inlinable
    public static func evaluate(degree n: Int, at x: Float64) -> (value: Float64, derivative: Float64) {
        precondition(n >= 0, "Legendre degree must be non-negative")
        switch n {
        case 0:
            return (1.0, 0.0)
        case 1:
            return (x, 1.0)
        case 2:
            return (0.5 * fma(3.0 * x, x, -1.0), 3.0 * x)
        case 3:
            return (0.5 * x * fma(5.0 * x, x, -3.0), 1.5 * fma(5.0 * x, x, -1.0))
        default:
            var pPrev = 1.0
            var pCurr = x
            for k in 2...n {
                let fk = Float64(k)
                let pNext = fma(pPrev, 1.0 - fk, fma(fk, 2.0, -1.0) * x * pCurr) / fk
                pPrev = pCurr
                pCurr = pNext
            }
            let denom = fma(x, x, -1.0)
            let deriv = abs(denom) > 1e-30
                ? Float64(n) * fma(x, pCurr, -pPrev) / denom
                : (x >= 0 ? 0.5 : (n.isMultiple(of: 2) ? -0.5 : 0.5)) * Float64(n) * Float64(n + 1)
            return (pCurr, deriv)
        }
    }
}
