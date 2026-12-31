//
//  RealElement+Interpolation.swift
//  MUSE
//
//  Zero-overhead Swift wrappers forwarding polynomial, Chebyshev, table lookup,
//  and Fritsch–Carlson monotone cubic Hermite spline calls to AMX C11 kernels.
//

import MKL

extension RealElement {
    /// Convenience alias accepting `ascendingCoeffs:` label for $c_0 + c_1 x + \dots + c_P x^P$.
    @inlinable @inline(__always) @_transparent
    public static func EvaluatePolynomialAscending(
        ascendingCoeffs: UnsafePointer<Self>, coeffInc: Int, degree: Int,
        x: UnsafePointer<Self>, inc incx: Int,
        y: UnsafeMutablePointer<Self>, inc incy: Int,
        length: Int
    ) {
        EvaluatePolynomialAscending(coeffs: ascendingCoeffs, coeffInc: coeffInc, degree: degree,
                                    x: x, inc: incx, y: y, inc: incy, length: length)
    }
}

// MARK: - Float32 C11 Forwarders

extension Float32 {
    @inlinable @inline(__always) @_transparent
    public static func EvaluatePolynomial(
        descendingCoeffs: UnsafePointer<Float32>, coeffInc: Int, degree: Int,
        x: UnsafePointer<Float32>, inc incx: Int,
        y: UnsafeMutablePointer<Float32>, inc incy: Int,
        length: Int
    ) {
        vDSP_poly_desc(descendingCoeffs, coeffInc, degree, x, incx, y, incy, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func EvaluatePolynomialAscending(
        coeffs: UnsafePointer<Float32>, coeffInc: Int, degree: Int,
        x: UnsafePointer<Float32>, inc incx: Int,
        y: UnsafeMutablePointer<Float32>, inc incy: Int,
        length: Int
    ) {
        vDSP_poly_asc(coeffs, coeffInc, degree, x, incx, y, incy, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func EvaluateChebyshev(
        coeffs: UnsafePointer<Float32>, count: Int,
        x: UnsafePointer<Float32>, inc incx: Int,
        y: UnsafeMutablePointer<Float32>, inc incy: Int,
        length: Int
    ) {
        vDSP_chebyshev(coeffs, count, x, incx, y, incy, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func LinearInterpolate(
        table: UnsafePointer<Float32>, tableLength: Int,
        indices: UnsafePointer<Float32>, inc incIndex: Int,
        result: UnsafeMutablePointer<Float32>, inc incResult: Int,
        length: Int
    ) {
        guard length > 0 && tableLength > 0 else { return }
        vDSP_lint(table, indices, incIndex, result, incResult, length, tableLength)
    }

    @inlinable @inline(__always) @_transparent
    public static func QuadraticInterpolate(
        table: UnsafePointer<Float32>, tableLength: Int,
        indices: UnsafePointer<Float32>, inc incIndex: Int,
        result: UnsafeMutablePointer<Float32>, inc incResult: Int,
        length: Int
    ) {
        guard length > 0 && tableLength > 0 else { return }
        vDSP_qint(table, indices, incIndex, result, incResult, length, tableLength)
    }

    @inlinable @inline(__always) @_transparent
    public static func LookupPeriodicLinear(
        table: UnsafePointer<Float32>, tableLength: Int,
        phase01: UnsafePointer<Float32>, inc incPhase: Int,
        result: UnsafeMutablePointer<Float32>, inc incResult: Int,
        length: Int
    ) {
        vDSP_periodic_lint(table, tableLength, phase01, incPhase, result, incResult, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func ComputeMonotoneCubicSlopes(
        xs: UnsafePointer<Float32>,
        ys: UnsafePointer<Float32>,
        slopes: UnsafeMutablePointer<Float32>,
        count: Int
    ) {
        vDSP_pchip_slopes(xs, ys, slopes, count)
    }

    @inlinable @inline(__always) @_transparent
    public static func EvaluateCubicHermite(
        xs: UnsafePointer<Float32>,
        ys: UnsafePointer<Float32>,
        slopes: UnsafePointer<Float32>,
        knotCount: Int,
        x: UnsafePointer<Float32>, inc incx: Int,
        y: UnsafeMutablePointer<Float32>, inc incy: Int,
        length: Int
    ) {
        vDSP_hermite_eval(xs, ys, slopes, knotCount, x, incx, y, incy, length)
    }
}

// MARK: - Float64 C11 Forwarders

extension Float64 {
    @inlinable @inline(__always) @_transparent
    public static func EvaluatePolynomial(
        descendingCoeffs: UnsafePointer<Float64>, coeffInc: Int, degree: Int,
        x: UnsafePointer<Float64>, inc incx: Int,
        y: UnsafeMutablePointer<Float64>, inc incy: Int,
        length: Int
    ) {
        vDSP_poly_desc(descendingCoeffs, coeffInc, degree, x, incx, y, incy, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func EvaluatePolynomialAscending(
        coeffs: UnsafePointer<Float64>, coeffInc: Int, degree: Int,
        x: UnsafePointer<Float64>, inc incx: Int,
        y: UnsafeMutablePointer<Float64>, inc incy: Int,
        length: Int
    ) {
        vDSP_poly_asc(coeffs, coeffInc, degree, x, incx, y, incy, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func EvaluateChebyshev(
        coeffs: UnsafePointer<Float64>, count: Int,
        x: UnsafePointer<Float64>, inc incx: Int,
        y: UnsafeMutablePointer<Float64>, inc incy: Int,
        length: Int
    ) {
        vDSP_chebyshev(coeffs, count, x, incx, y, incy, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func LinearInterpolate(
        table: UnsafePointer<Float64>, tableLength: Int,
        indices: UnsafePointer<Float64>, inc incIndex: Int,
        result: UnsafeMutablePointer<Float64>, inc incResult: Int,
        length: Int
    ) {
        guard length > 0 && tableLength > 0 else { return }
        vDSP_lint(table, indices, incIndex, result, incResult, length, tableLength)
    }

    @inlinable @inline(__always) @_transparent
    public static func QuadraticInterpolate(
        table: UnsafePointer<Float64>, tableLength: Int,
        indices: UnsafePointer<Float64>, inc incIndex: Int,
        result: UnsafeMutablePointer<Float64>, inc incResult: Int,
        length: Int
    ) {
        guard length > 0 && tableLength > 0 else { return }
        vDSP_qint(table, indices, incIndex, result, incResult, length, tableLength)
    }

    @inlinable @inline(__always) @_transparent
    public static func LookupPeriodicLinear(
        table: UnsafePointer<Float64>, tableLength: Int,
        phase01: UnsafePointer<Float64>, inc incPhase: Int,
        result: UnsafeMutablePointer<Float64>, inc incResult: Int,
        length: Int
    ) {
        vDSP_periodic_lint(table, tableLength, phase01, incPhase, result, incResult, length)
    }

    @inlinable @inline(__always) @_transparent
    public static func ComputeMonotoneCubicSlopes(
        xs: UnsafePointer<Float64>,
        ys: UnsafePointer<Float64>,
        slopes: UnsafeMutablePointer<Float64>,
        count: Int
    ) {
        vDSP_pchip_slopes(xs, ys, slopes, count)
    }

    @inlinable @inline(__always) @_transparent
    public static func EvaluateCubicHermite(
        xs: UnsafePointer<Float64>,
        ys: UnsafePointer<Float64>,
        slopes: UnsafePointer<Float64>,
        knotCount: Int,
        x: UnsafePointer<Float64>, inc incx: Int,
        y: UnsafeMutablePointer<Float64>, inc incy: Int,
        length: Int
    ) {
        vDSP_hermite_eval(xs, ys, slopes, knotCount, x, incx, y, incy, length)
    }
}
