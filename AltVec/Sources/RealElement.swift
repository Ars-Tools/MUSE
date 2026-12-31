//
//  RealElement.swift
//  MUSE
//
import MKL
import vFORCE
import simd

/// Unified real floating-point vector scalar trait (`Float32` and `Float64`) combining
/// `ArithmeticElement`, `vFORCEElement`, `BLASElement`, `LAPACKElement`, type-cast conversions,
/// and scalar-vector / DSP / real-only `vForce` operations with zero pointer/length boilerplate.
public protocol RealElement:
    ArithmeticElement,
    vFORCEElement,
    BLASElement,
    LAPACKElement,
    Float32CompatibleElement,
    Float64CompatibleElement,
    BinaryFloatingPoint,
    SIMDScalar,
    BitwiseCopyable,
    Codable,
    Sendable
where Magnitude == Self {
    // MARK: Scalar Conversions
    @inlinable @inline(__always)
    init(_ value: Float64)

    @inlinable @inline(__always)
    var float64: Float64 { get }

    // MARK: Generation & 2D Block Move
    @inlinable @inline(__always)
    static func Ramp(initial: Self, increment: Self, result: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable @inline(__always)
    static func Move2D(columns: Int, rows: Int, source: UnsafePointer<Self>, srcStride: Int, destination: UnsafeMutablePointer<Self>, dstStride: Int)

    // MARK: Scalar-Vector Arithmetic & FMA
    @inlinable @inline(__always)
    static func Add(x: UnsafePointer<Self>, inc: Int, scalar: Self, z: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable @inline(__always)
    static func Sub(x: UnsafePointer<Self>, inc: Int, scalar: Self, z: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable @inline(__always)
    static func Sub(scalar: Self, y: UnsafePointer<Self>, inc: Int, z: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable @inline(__always)
    static func Div(x: UnsafePointer<Self>, inc: Int, scalar: Self, z: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable @inline(__always)
    static func Div(scalar: Self, y: UnsafePointer<Self>, inc: Int, z: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable @inline(__always)
    static func FMA(x: UnsafePointer<Self>, inc: Int, y: UnsafePointer<Self>, inc: Int, scalarZ: Self, w: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable @inline(__always)
    static func FMA(x: UnsafePointer<Self>, inc: Int, scalarY: Self, z: UnsafePointer<Self>, inc: Int, w: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable @inline(__always)
    static func FMA(x: UnsafePointer<Self>, inc: Int, scalarY: Self, scalarZ: Self, w: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    // MARK: Real Magnitude, Extrema, Clipping, Convolution & Reductions
    @inlinable @inline(__always)
    static func Abs(x: UnsafePointer<Self>, inc: Int, y: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable @inline(__always)
    static func Nabs(x: UnsafePointer<Self>, inc: Int, y: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable @inline(__always)
    static func Max(x: UnsafePointer<Self>, inc: Int, y: UnsafePointer<Self>, inc: Int, z: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable @inline(__always)
    static func Min(x: UnsafePointer<Self>, inc: Int, y: UnsafePointer<Self>, inc: Int, z: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable @inline(__always)
    static func Clip(x: UnsafePointer<Self>, inc: Int, low: Self, high: Self, z: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable @inline(__always)
    static func Convolve(signal: UnsafePointer<Self>, inc: Int, filterEnd: UnsafePointer<Self>, filterInc: Int, result: UnsafeMutablePointer<Self>, inc: Int, resultLength: Int, filterLength: Int)

    @inlinable @inline(__always)
    static func Sum(x: UnsafePointer<Self>, inc: Int, length: Int) -> Self

    @inlinable @inline(__always)
    static func SumOfSquares(x: UnsafePointer<Self>, inc: Int, length: Int) -> Self

    @inlinable @inline(__always)
    static func MaxValue(x: UnsafePointer<Self>, inc: Int, length: Int) -> Self

    @inlinable @inline(__always)
    static func MinValue(x: UnsafePointer<Self>, inc: Int, length: Int) -> Self

    // MARK: Real-Only vFORCE Operations
    @inlinable @inline(__always)
    static func trunc(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)

    @inlinable @inline(__always)
    static func rec(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)

    @inlinable @inline(__always)
    static func rsqrt(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)

    @inlinable @inline(__always)
    static func sincos(_ A: UnsafePointer<Self>, _ IA: Int, _ S: UnsafeMutablePointer<Self>, _ IS: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int)

    @inlinable @inline(__always)
    static func pows(_ A: UnsafePointer<Self>, _ IA: Int, _ B: Self, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int)

    /// Elementwise `copysign(magnitude: A, sign: B)` -> `C`.
    @inlinable @inline(__always)
    static func copysign(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int)

    // MARK: Polynomial & Chebyshev Evaluation
    @inlinable
    static func EvaluatePolynomial(descendingCoeffs: UnsafePointer<Self>, coeffInc: Int, degree: Int, x: UnsafePointer<Self>, inc: Int, y: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable
    static func EvaluatePolynomialAscending(coeffs: UnsafePointer<Self>, coeffInc: Int, degree: Int, x: UnsafePointer<Self>, inc: Int, y: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable
    static func EvaluateChebyshev(coeffs: UnsafePointer<Self>, count: Int, x: UnsafePointer<Self>, inc: Int, y: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    // MARK: Table Lookup & Monotone Cubic Hermite Spline
    @inlinable @inline(__always)
    static func LinearInterpolate(table: UnsafePointer<Self>, tableLength: Int, indices: UnsafePointer<Self>, inc: Int, result: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable @inline(__always)
    static func QuadraticInterpolate(table: UnsafePointer<Self>, tableLength: Int, indices: UnsafePointer<Self>, inc: Int, result: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable
    static func LookupPeriodicLinear(table: UnsafePointer<Self>, tableLength: Int, phase01: UnsafePointer<Self>, inc: Int, result: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable
    static func ComputeMonotoneCubicSlopes(xs: UnsafePointer<Self>, ys: UnsafePointer<Self>, slopes: UnsafeMutablePointer<Self>, count: Int)

    @inlinable
    static func EvaluateCubicHermite(xs: UnsafePointer<Self>, ys: UnsafePointer<Self>, slopes: UnsafePointer<Self>, knotCount: Int, x: UnsafePointer<Self>, inc: Int, y: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    // MARK: SIMD Vectorized 0/1 Comparisons & Logical Mask Operations
    @inlinable
    static func CompareEQ(lhs: UnsafePointer<Self>, inc: Int, rhs: UnsafePointer<Self>, inc: Int, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)
    @inlinable
    static func CompareNE(lhs: UnsafePointer<Self>, inc: Int, rhs: UnsafePointer<Self>, inc: Int, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)
    @inlinable
    static func CompareLT(lhs: UnsafePointer<Self>, inc: Int, rhs: UnsafePointer<Self>, inc: Int, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)
    @inlinable
    static func CompareLE(lhs: UnsafePointer<Self>, inc: Int, rhs: UnsafePointer<Self>, inc: Int, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)
    @inlinable
    static func CompareGT(lhs: UnsafePointer<Self>, inc: Int, rhs: UnsafePointer<Self>, inc: Int, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)
    @inlinable
    static func CompareGE(lhs: UnsafePointer<Self>, inc: Int, rhs: UnsafePointer<Self>, inc: Int, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable
    static func CompareEQ(lhs: UnsafePointer<Self>, inc: Int, scalar: Self, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)
    @inlinable
    static func CompareNE(lhs: UnsafePointer<Self>, inc: Int, scalar: Self, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)
    @inlinable
    static func CompareLT(lhs: UnsafePointer<Self>, inc: Int, scalar: Self, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)
    @inlinable
    static func CompareLE(lhs: UnsafePointer<Self>, inc: Int, scalar: Self, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)
    @inlinable
    static func CompareGT(lhs: UnsafePointer<Self>, inc: Int, scalar: Self, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)
    @inlinable
    static func CompareGE(lhs: UnsafePointer<Self>, inc: Int, scalar: Self, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    @inlinable
    static func LogicalAnd(lhs: UnsafePointer<Self>, inc: Int, rhs: UnsafePointer<Self>, inc: Int, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)
    @inlinable
    static func LogicalOr(lhs: UnsafePointer<Self>, inc: Int, rhs: UnsafePointer<Self>, inc: Int, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)
    @inlinable
    static func LogicalXor(lhs: UnsafePointer<Self>, inc: Int, rhs: UnsafePointer<Self>, inc: Int, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)
    @inlinable
    static func LogicalNot(x: UnsafePointer<Self>, inc: Int, out: UnsafeMutablePointer<Self>, inc: Int, length: Int)

    // MARK: Real Special Functions
    @inlinable
    static func erf(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    @inlinable
    static func erfc(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    @inlinable
    static func tgamma(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    @inlinable
    static func lgamma(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    @inlinable
    static func j0(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    @inlinable
    static func j1(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    @inlinable
    static func jn(_ n: Int, _ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    @inlinable
    static func y0(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    @inlinable
    static func y1(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    @inlinable
    static func yn(_ n: Int, _ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    @inlinable
    static func besselI0(_ x: Self) -> Self
    @inlinable
    static func besselI0(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)

    // MARK: Deterministic Fast PRNG Block Fill
    @inlinable
    static func FillUniform01(state: inout UInt64, result: UnsafeMutablePointer<Self>, inc: Int, length: Int)
    @inlinable
    static func FillStandardNormal(state: inout UInt64, result: UnsafeMutablePointer<Self>, inc: Int, length: Int)
}

// MARK: - Shared Contiguous / Strided vForce Dispatchers

extension RealElement {
    @inlinable @inline(__always) @_transparent
    package static func _vforceUnary(
        _ A: UnsafePointer<Self>, _ IA: Int,
        _ B: UnsafeMutablePointer<Self>, _ IB: Int,
        _ N: Int,
        _ kernel: (UnsafePointer<Self>, UnsafeMutablePointer<Self>, Int) -> Void
    ) {
        guard N > 0 else { return }
        switch (IA, IB) {
        case (0, 0):
            kernel(A, B, 1)
        case (1, 1):
            kernel(A, B, N)
        case (let ia, 1):
            Copy(x: A, inc: ia, y: B, inc: 1, length: N)
            kernel(B, B, N)
        case (1, let ib):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: N) { tmp in
                let tp = tmp.baseAddress.unsafelyUnwrapped
                kernel(A, tp, N)
                Copy(x: tp, inc: 1, y: B, inc: ib, length: N)
            }
        case (let ia, let ib):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: N) { tmp in
                let tp = tmp.baseAddress.unsafelyUnwrapped
                Copy(x: A, inc: ia, y: tp, inc: 1, length: N)
                kernel(tp, tp, N)
                Copy(x: tp, inc: 1, y: B, inc: ib, length: N)
            }
        }
    }

    @inlinable @inline(__always) @_transparent
    package static func _vforceBinary(
        _ A: UnsafePointer<Self>, _ IA: Int,
        _ B: UnsafePointer<Self>, _ IB: Int,
        _ C: UnsafeMutablePointer<Self>, _ IC: Int,
        _ N: Int,
        _ kernel: (UnsafePointer<Self>, UnsafePointer<Self>, UnsafeMutablePointer<Self>, Int) -> Void
    ) {
        guard N > 0 else { return }
        switch (IA, IB, IC) {
        case (0, 0, 0):
            kernel(A, B, C, 1)
        case (1, 1, 1):
            kernel(A, B, C, N)
        case (let ia, 1, 1):
            Copy(x: A, inc: ia, y: C, inc: 1, length: N)
            kernel(C, B, C, N)
        case (1, let ib, 1):
            Copy(x: B, inc: ib, y: C, inc: 1, length: N)
            kernel(A, C, C, N)
        case (1, 1, let ic):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: N) { tmp in
                let tp = tmp.baseAddress.unsafelyUnwrapped
                kernel(A, B, tp, N)
                Copy(x: tp, inc: 1, y: C, inc: ic, length: N)
            }
        default:
            withUnsafeTemporaryAllocation(of: Self.self, capacity: 3 * N) { tmp in
                let wp = tmp.baseAddress.unsafelyUnwrapped
                let xp = wp.advanced(by: N)
                let yp = wp.advanced(by: 2 * N)
                Copy(x: A, inc: IA, y: xp, inc: 1, length: N)
                Copy(x: B, inc: IB, y: yp, inc: 1, length: N)
                kernel(xp, yp, wp, N)
                Copy(x: wp, inc: 1, y: C, inc: IC, length: N)
            }
        }
    }

    @inlinable @inline(__always) @_transparent
    package static func _vforceSincos(
        _ A: UnsafePointer<Self>, _ IA: Int,
        _ S: UnsafeMutablePointer<Self>, _ IS: Int,
        _ C: UnsafeMutablePointer<Self>, _ IC: Int,
        _ N: Int,
        _ kernel: (UnsafePointer<Self>, UnsafeMutablePointer<Self>, UnsafeMutablePointer<Self>, Int) -> Void
    ) {
        guard N > 0 else { return }
        switch (IA, IS, IC) {
        case (0, 0, 0):
            kernel(A, S, C, 1)
        case (1, 1, 1):
            kernel(A, S, C, N)
        case (1, 1, let ic):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: N) { tmp in
                let cp = tmp.baseAddress.unsafelyUnwrapped
                kernel(A, S, cp, N)
                Copy(x: cp, inc: 1, y: C, inc: ic, length: N)
            }
        case (1, let isStride, 1):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: N) { tmp in
                let sp = tmp.baseAddress.unsafelyUnwrapped
                kernel(A, sp, C, N)
                Copy(x: sp, inc: 1, y: S, inc: isStride, length: N)
            }
        default:
            withUnsafeTemporaryAllocation(of: Self.self, capacity: 3 * N) { tmp in
                let xp = tmp.baseAddress.unsafelyUnwrapped
                let sp = xp.advanced(by: N)
                let cp = xp.advanced(by: 2 * N)
                Copy(x: A, inc: IA, y: xp, inc: 1, length: N)
                kernel(xp, sp, cp, N)
                Copy(x: sp, inc: 1, y: S, inc: IS, length: N)
                Copy(x: cp, inc: 1, y: C, inc: IC, length: N)
            }
        }
    }
}

// MARK: - Float32 Conformance

extension Float32: RealElement {
    @inlinable @inline(__always) @_transparent
    public var float64: Float64 { Float64(self) }

    @inlinable @inline(__always) @_transparent
    public static func Ramp(initial: Self, increment: Self, result: UnsafeMutablePointer<Self>, inc: Int, length: Int) {
        vDSP_ramp(initial, increment, result, inc, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Move2D(columns: Int, rows: Int, source: UnsafePointer<Self>, srcStride: Int, destination: UnsafeMutablePointer<Self>, dstStride: Int) {
        vDSP_copy(columns, rows, source, srcStride, destination, dstStride)
    }

    @inlinable @inline(__always) @_transparent
    public static func Add(x: UnsafePointer<Self>, inc incx: Int, scalar: Self, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_add(x, incx, scalar, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Sub(x: UnsafePointer<Self>, inc incx: Int, scalar: Self, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_sub(x, incx, scalar, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Sub(scalar: Self, y: UnsafePointer<Self>, inc incy: Int, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_sub(scalar, y, incy, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Div(x: UnsafePointer<Self>, inc incx: Int, scalar: Self, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_div(x, incx, scalar, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Div(scalar: Self, y: UnsafePointer<Self>, inc incy: Int, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_div(scalar, y, incy, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func FMA(x: UnsafePointer<Self>, inc incx: Int, y: UnsafePointer<Self>, inc incy: Int, scalarZ: Self, w: UnsafeMutablePointer<Self>, inc incw: Int, length: Int) {
        vDSP_fma(x, incx, y, incy, scalarZ, w, incw, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func FMA(x: UnsafePointer<Self>, inc incx: Int, scalarY: Self, z: UnsafePointer<Self>, inc incz: Int, w: UnsafeMutablePointer<Self>, inc incw: Int, length: Int) {
        vDSP_fma(x, incx, scalarY, z, incz, w, incw, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func FMA(x: UnsafePointer<Self>, inc incx: Int, scalarY: Self, scalarZ: Self, w: UnsafeMutablePointer<Self>, inc incw: Int, length: Int) {
        vDSP_fma(x, incx, scalarY, scalarZ, w, incw, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Abs(x: UnsafePointer<Self>, inc incx: Int, y: UnsafeMutablePointer<Self>, inc incy: Int, length: Int) {
        vDSP_abs(x, incx, y, incy, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Nabs(x: UnsafePointer<Self>, inc incx: Int, y: UnsafeMutablePointer<Self>, inc incy: Int, length: Int) {
        vDSP_nabs(x, incx, y, incy, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Max(x: UnsafePointer<Self>, inc incx: Int, y: UnsafePointer<Self>, inc incy: Int, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_max(x, incx, y, incy, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Min(x: UnsafePointer<Self>, inc incx: Int, y: UnsafePointer<Self>, inc incy: Int, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_min(x, incx, y, incy, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Clip(x: UnsafePointer<Self>, inc incx: Int, low: Self, high: Self, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_clip(x, incx, low, high, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Convolve(signal: UnsafePointer<Self>, inc signalInc: Int, filterEnd: UnsafePointer<Self>, filterInc: Int, result: UnsafeMutablePointer<Self>, inc resultInc: Int, resultLength: Int, filterLength: Int) {
        vDSP_convolve(signal, signalInc, filterEnd, filterInc, result, resultInc, resultLength, filterLength)
    }

    @inlinable @inline(__always) @_transparent
    public static func Sum(x: UnsafePointer<Self>, inc incx: Int, length: Int) -> Self {
        vDSP_sum(x, incx, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func SumOfSquares(x: UnsafePointer<Self>, inc incx: Int, length: Int) -> Self {
        vDSP_sumsq(x, incx, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func MaxValue(x: UnsafePointer<Self>, inc incx: Int, length: Int) -> Self {
        vDSP_maxval(x, incx, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func MinValue(x: UnsafePointer<Self>, inc incx: Int, length: Int) -> Self {
        vDSP_minval(x, incx, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func trunc(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        _vforceUnary(A, IA, B, IB, N, vvint)
    }

    @inlinable @inline(__always) @_transparent
    public static func rec(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        _vforceUnary(A, IA, B, IB, N, vvrec)
    }

    @inlinable @inline(__always) @_transparent
    public static func rsqrt(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        _vforceUnary(A, IA, B, IB, N, vvrsqrt)
    }

    @inlinable @inline(__always) @_transparent
    public static func sincos(_ A: UnsafePointer<Self>, _ IA: Int, _ S: UnsafeMutablePointer<Self>, _ IS: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        _vforceSincos(A, IA, S, IS, C, IC, N, vvsincos)
    }

    @inlinable @inline(__always) @_transparent
    public static func pows(_ A: UnsafePointer<Self>, _ IA: Int, _ B: Self, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        _vforceUnary(A, IA, C, IC, N) { src, dst, count in
            vvpow(src, B, dst, count)
        }
    }

    @inlinable @inline(__always) @_transparent
    public static func copysign(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        _vforceBinary(A, IA, B, IB, C, IC, N, vvcopysign)
    }
}

// MARK: - Float64 Conformance

extension Float64: RealElement {
    @inlinable @inline(__always) @_transparent
    public var float64: Float64 { self }

    @inlinable @inline(__always) @_transparent
    public static func Ramp(initial: Self, increment: Self, result: UnsafeMutablePointer<Self>, inc: Int, length: Int) {
        vDSP_ramp(initial, increment, result, inc, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Move2D(columns: Int, rows: Int, source: UnsafePointer<Self>, srcStride: Int, destination: UnsafeMutablePointer<Self>, dstStride: Int) {
        vDSP_copy(columns, rows, source, srcStride, destination, dstStride)
    }

    @inlinable @inline(__always) @_transparent
    public static func Add(x: UnsafePointer<Self>, inc incx: Int, scalar: Self, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_add(x, incx, scalar, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Sub(x: UnsafePointer<Self>, inc incx: Int, scalar: Self, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_sub(x, incx, scalar, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Sub(scalar: Self, y: UnsafePointer<Self>, inc incy: Int, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_sub(scalar, y, incy, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Div(x: UnsafePointer<Self>, inc incx: Int, scalar: Self, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_div(x, incx, scalar, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Div(scalar: Self, y: UnsafePointer<Self>, inc incy: Int, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_div(scalar, y, incy, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func FMA(x: UnsafePointer<Self>, inc incx: Int, y: UnsafePointer<Self>, inc incy: Int, scalarZ: Self, w: UnsafeMutablePointer<Self>, inc incw: Int, length: Int) {
        vDSP_fma(x, incx, y, incy, scalarZ, w, incw, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func FMA(x: UnsafePointer<Self>, inc incx: Int, scalarY: Self, z: UnsafePointer<Self>, inc incz: Int, w: UnsafeMutablePointer<Self>, inc incw: Int, length: Int) {
        vDSP_fma(x, incx, scalarY, z, incz, w, incw, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func FMA(x: UnsafePointer<Self>, inc incx: Int, scalarY: Self, scalarZ: Self, w: UnsafeMutablePointer<Self>, inc incw: Int, length: Int) {
        vDSP_fma(x, incx, scalarY, scalarZ, w, incw, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Abs(x: UnsafePointer<Self>, inc incx: Int, y: UnsafeMutablePointer<Self>, inc incy: Int, length: Int) {
        vDSP_abs(x, incx, y, incy, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Nabs(x: UnsafePointer<Self>, inc incx: Int, y: UnsafeMutablePointer<Self>, inc incy: Int, length: Int) {
        vDSP_nabs(x, incx, y, incy, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Max(x: UnsafePointer<Self>, inc incx: Int, y: UnsafePointer<Self>, inc incy: Int, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_max(x, incx, y, incy, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Min(x: UnsafePointer<Self>, inc incx: Int, y: UnsafePointer<Self>, inc incy: Int, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_min(x, incx, y, incy, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Clip(x: UnsafePointer<Self>, inc incx: Int, low: Self, high: Self, z: UnsafeMutablePointer<Self>, inc incz: Int, length: Int) {
        vDSP_clip(x, incx, low, high, z, incz, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func Convolve(signal: UnsafePointer<Self>, inc signalInc: Int, filterEnd: UnsafePointer<Self>, filterInc: Int, result: UnsafeMutablePointer<Self>, inc resultInc: Int, resultLength: Int, filterLength: Int) {
        vDSP_convolve(signal, signalInc, filterEnd, filterInc, result, resultInc, resultLength, filterLength)
    }

    @inlinable @inline(__always) @_transparent
    public static func Sum(x: UnsafePointer<Self>, inc incx: Int, length: Int) -> Self {
        vDSP_sum(x, incx, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func SumOfSquares(x: UnsafePointer<Self>, inc incx: Int, length: Int) -> Self {
        vDSP_sumsq(x, incx, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func MaxValue(x: UnsafePointer<Self>, inc incx: Int, length: Int) -> Self {
        vDSP_maxval(x, incx, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func MinValue(x: UnsafePointer<Self>, inc incx: Int, length: Int) -> Self {
        vDSP_minval(x, incx, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func trunc(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        _vforceUnary(A, IA, B, IB, N, vvint)
    }

    @inlinable @inline(__always) @_transparent
    public static func rec(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        _vforceUnary(A, IA, B, IB, N, vvrec)
    }

    @inlinable @inline(__always) @_transparent
    public static func rsqrt(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        _vforceUnary(A, IA, B, IB, N, vvrsqrt)
    }

    @inlinable @inline(__always) @_transparent
    public static func sincos(_ A: UnsafePointer<Self>, _ IA: Int, _ S: UnsafeMutablePointer<Self>, _ IS: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        _vforceSincos(A, IA, S, IS, C, IC, N, vvsincos)
    }

    @inlinable @inline(__always) @_transparent
    public static func pows(_ A: UnsafePointer<Self>, _ IA: Int, _ B: Self, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        _vforceUnary(A, IA, C, IC, N) { src, dst, count in
            vvpow(src, B, dst, count)
        }
    }

    @inlinable @inline(__always) @_transparent
    public static func copysign(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        _vforceBinary(A, IA, B, IB, C, IC, N, vvcopysign)
    }
}
