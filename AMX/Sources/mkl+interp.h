//
//  mkl+interp.h
//  MUSE
//
//  C11 / Accelerate / SIMD kernels for polynomial evaluation, Chebyshev Clenshaw recurrence,
//  periodic linear table lookup, and Fritsch–Carlson monotone cubic Hermite splines.
//
#include"module.h"
#include<math.h>
#include<stdlib.h>

// MARK: Descending & Ascending Polynomial Evaluation

__attribute__((always_inline, overloadable)) static inline
void vDSP_poly_desc(float32_t const*__nonnull const coeffs, intptr_t const incCoeff, intptr_t const degree,
                    float32_t const*__nonnull const x, intptr_t const incx,
                    float32_t      *__nonnull const y, intptr_t const incy,
                    intptr_t const length) {
    if (length <= 0) return;
    if (degree < 0) {
        vDSP_vclr(y, incy, (vDSP_Length)length);
    } else if (degree == 0) {
        float32_t const c0 = coeffs[0];
        vDSP_vfill(&c0, y, incy, (vDSP_Length)length);
    } else {
        vDSP_vpoly(coeffs, incCoeff, x, incx, y, incy, (vDSP_Length)length, (vDSP_Length)degree);
    }
}

__attribute__((always_inline, overloadable)) static inline
void vDSP_poly_desc(float64_t const*__nonnull const coeffs, intptr_t const incCoeff, intptr_t const degree,
                    float64_t const*__nonnull const x, intptr_t const incx,
                    float64_t      *__nonnull const y, intptr_t const incy,
                    intptr_t const length) {
    if (length <= 0) return;
    if (degree < 0) {
        vDSP_vclrD(y, incy, (vDSP_Length)length);
    } else if (degree == 0) {
        float64_t const c0 = coeffs[0];
        vDSP_vfillD(&c0, y, incy, (vDSP_Length)length);
    } else {
        vDSP_vpolyD(coeffs, incCoeff, x, incx, y, incy, (vDSP_Length)length, (vDSP_Length)degree);
    }
}

__attribute__((always_inline, overloadable)) static inline
void vDSP_poly_asc(float32_t const*__nonnull const coeffs, intptr_t const incCoeff, intptr_t const degree,
                   float32_t const*__nonnull const x, intptr_t const incx,
                   float32_t      *__nonnull const y, intptr_t const incy,
                   intptr_t const length) {
    if (length <= 0) return;
    if (degree < 0) {
        vDSP_vclr(y, incy, (vDSP_Length)length);
    } else if (degree == 0) {
        float32_t const c0 = coeffs[0];
        vDSP_vfill(&c0, y, incy, (vDSP_Length)length);
    } else {
        intptr_t const count = degree + 1;
        float32_t stackBuf[64];
        float32_t *rev = (count <= 64) ? stackBuf : (float32_t *)malloc((size_t)count * sizeof(float32_t));
        for (intptr_t k = 0; k < count; ++k) {
            rev[k] = coeffs[(degree - k) * incCoeff];
        }
        vDSP_vpoly(rev, 1, x, incx, y, incy, (vDSP_Length)length, (vDSP_Length)degree);
        if (rev != stackBuf) free(rev);
    }
}

__attribute__((always_inline, overloadable)) static inline
void vDSP_poly_asc(float64_t const*__nonnull const coeffs, intptr_t const incCoeff, intptr_t const degree,
                   float64_t const*__nonnull const x, intptr_t const incx,
                   float64_t      *__nonnull const y, intptr_t const incy,
                   intptr_t const length) {
    if (length <= 0) return;
    if (degree < 0) {
        vDSP_vclrD(y, incy, (vDSP_Length)length);
    } else if (degree == 0) {
        float64_t const c0 = coeffs[0];
        vDSP_vfillD(&c0, y, incy, (vDSP_Length)length);
    } else {
        intptr_t const count = degree + 1;
        float64_t stackBuf[64];
        float64_t *rev = (count <= 64) ? stackBuf : (float64_t *)malloc((size_t)count * sizeof(float64_t));
        for (intptr_t k = 0; k < count; ++k) {
            rev[k] = coeffs[(degree - k) * incCoeff];
        }
        vDSP_vpolyD(rev, 1, x, incx, y, incy, (vDSP_Length)length, (vDSP_Length)degree);
        if (rev != stackBuf) free(rev);
    }
}

// MARK: Vectorized Clenshaw Chebyshev Evaluation

__attribute__((always_inline, overloadable)) static inline
void vDSP_chebyshev(float32_t const*__nonnull const coeffs, intptr_t const count,
                    float32_t const*__nonnull const x, intptr_t const incx,
                    float32_t      *__nonnull const y, intptr_t const incy,
                    intptr_t const length) {
    if (length <= 0) return;
    if (count <= 0) {
        vDSP_vclr(y, incy, (vDSP_Length)length);
        return;
    }
    if (count == 1) {
        float32_t const c0 = coeffs[0];
        vDSP_vfill(&c0, y, incy, (vDSP_Length)length);
        return;
    }
    if (count == 2) {
        float32_t const c1 = coeffs[1];
        float32_t const c0 = coeffs[0];
        vDSP_vsmsa(x, incx, &c1, &c0, y, incy, (vDSP_Length)length);
        return;
    }

    intptr_t idx = 0;
    if (incx == 1 && incy == 1) {
        simd_float8 const cLast = coeffs[count - 1];
        simd_float8 const cPrev = coeffs[count - 2];
        simd_float8 const c0Vec = coeffs[0];
        simd_float8 const twoVec = 2.0f;
        while (idx + 8 <= length) {
            simd_float8 const xv = *(simd_packed_float8 const *)(x + idx);
            simd_float8 const twoX = xv * twoVec;
            simd_float8 b2 = cLast;
            simd_float8 b1 = simd_muladd(twoX, b2, cPrev);
            for (intptr_t k = count - 3; k >= 1; --k) {
                simd_float8 const ck = coeffs[k];
                simd_float8 const b0 = simd_muladd(twoX, b1, ck - b2);
                b2 = b1;
                b1 = b0;
            }
            *(simd_packed_float8 *)(y + idx) = simd_muladd(xv, b1, c0Vec - b2);
            idx += 8;
        }
    }

    float32_t const cLastS = coeffs[count - 1];
    float32_t const cPrevS = coeffs[count - 2];
    float32_t const c0S = coeffs[0];
    while (idx < length) {
        float32_t const xv = x[idx * incx];
        float32_t const twoX = 2.0f * xv;
        float32_t b2 = cLastS;
        float32_t b1 = fmaf(twoX, b2, cPrevS);
        for (intptr_t k = count - 3; k >= 1; --k) {
            float32_t const b0 = fmaf(twoX, b1, coeffs[k] - b2);
            b2 = b1;
            b1 = b0;
        }
        y[idx * incy] = fmaf(xv, b1, c0S - b2);
        ++idx;
    }
}

__attribute__((always_inline, overloadable)) static inline
void vDSP_chebyshev(float64_t const*__nonnull const coeffs, intptr_t const count,
                    float64_t const*__nonnull const x, intptr_t const incx,
                    float64_t      *__nonnull const y, intptr_t const incy,
                    intptr_t const length) {
    if (length <= 0) return;
    if (count <= 0) {
        vDSP_vclrD(y, incy, (vDSP_Length)length);
        return;
    }
    if (count == 1) {
        float64_t const c0 = coeffs[0];
        vDSP_vfillD(&c0, y, incy, (vDSP_Length)length);
        return;
    }
    if (count == 2) {
        float64_t const c1 = coeffs[1];
        float64_t const c0 = coeffs[0];
        vDSP_vsmsaD(x, incx, &c1, &c0, y, incy, (vDSP_Length)length);
        return;
    }

    intptr_t idx = 0;
    if (incx == 1 && incy == 1) {
        simd_double4 const cLast = coeffs[count - 1];
        simd_double4 const cPrev = coeffs[count - 2];
        simd_double4 const c0Vec = coeffs[0];
        simd_double4 const twoVec = 2.0;
        while (idx + 4 <= length) {
            simd_double4 const xv = *(simd_packed_double4 const *)(x + idx);
            simd_double4 const twoX = xv * twoVec;
            simd_double4 b2 = cLast;
            simd_double4 b1 = simd_muladd(twoX, b2, cPrev);
            for (intptr_t k = count - 3; k >= 1; --k) {
                simd_double4 const ck = coeffs[k];
                simd_double4 const b0 = simd_muladd(twoX, b1, ck - b2);
                b2 = b1;
                b1 = b0;
            }
            *(simd_packed_double4 *)(y + idx) = simd_muladd(xv, b1, c0Vec - b2);
            idx += 4;
        }
    }

    float64_t const cLastS = coeffs[count - 1];
    float64_t const cPrevS = coeffs[count - 2];
    float64_t const c0S = coeffs[0];
    while (idx < length) {
        float64_t const xv = x[idx * incx];
        float64_t const twoX = 2.0 * xv;
        float64_t b2 = cLastS;
        float64_t b1 = fma(twoX, b2, cPrevS);
        for (intptr_t k = count - 3; k >= 1; --k) {
            float64_t const b0 = fma(twoX, b1, coeffs[k] - b2);
            b2 = b1;
            b1 = b0;
        }
        y[idx * incy] = fma(xv, b1, c0S - b2);
        ++idx;
    }
}

// MARK: Periodic [0, 1) Linear Wavetable Lookup

__attribute__((always_inline, overloadable)) static inline
void vDSP_periodic_lint(float32_t const*__nonnull const table, intptr_t const tableLength,
                        float32_t const*__nonnull const phase01, intptr_t const incPhase,
                        float32_t      *__nonnull const result, intptr_t const incResult,
                        intptr_t const length) {
    if (length <= 0) return;
    if (tableLength <= 0) {
        vDSP_vclr(result, incResult, (vDSP_Length)length);
        return;
    }
    if (tableLength == 1) {
        float32_t const t0 = table[0];
        vDSP_vfill(&t0, result, incResult, (vDSP_Length)length);
        return;
    }

    float32_t const fLen = (float32_t)tableLength;
    intptr_t idx = 0;
    if (incPhase == 1) {
        simd_float8 const lenVec = fLen;
        simd_float8 const oneVec = 1.0f;
        simd_float8 const zeroVec = 0.0f;
        while (idx + 8 <= length) {
            simd_float8 const pv = *(simd_packed_float8 const *)(phase01 + idx);
            simd_float8 u = pv - __tg_floor(pv);
            u = simd_select(u, zeroVec, (u >= oneVec) | ~(u >= zeroVec));
            simd_float8 pos = u * lenVec;
            pos = simd_select(pos, zeroVec, pos >= lenVec);
            for (int lane = 0; lane < 8; ++lane) {
                float32_t const s = pos[lane];
                intptr_t const i0 = (intptr_t)s;
                intptr_t const i1 = (i0 + 1 == tableLength) ? 0 : (i0 + 1);
                float32_t const frac = s - (float32_t)i0;
                float32_t const v0 = table[i0];
                result[(idx + lane) * incResult] = fmaf(frac, table[i1] - v0, v0);
            }
            idx += 8;
        }
    }

    while (idx < length) {
        float32_t const p = phase01[idx * incPhase];
        float32_t u = p - floorf(p);
        if (!(u >= 0.0f) || u >= 1.0f) u = 0.0f;
        float32_t pos = u * fLen;
        if (pos >= fLen) pos = 0.0f;
        intptr_t const i0 = (intptr_t)pos;
        intptr_t const i1 = (i0 + 1 == tableLength) ? 0 : (i0 + 1);
        float32_t const frac = pos - (float32_t)i0;
        float32_t const v0 = table[i0];
        result[idx * incResult] = fmaf(frac, table[i1] - v0, v0);
        ++idx;
    }
}

__attribute__((always_inline, overloadable)) static inline
void vDSP_periodic_lint(float64_t const*__nonnull const table, intptr_t const tableLength,
                        float64_t const*__nonnull const phase01, intptr_t const incPhase,
                        float64_t      *__nonnull const result, intptr_t const incResult,
                        intptr_t const length) {
    if (length <= 0) return;
    if (tableLength <= 0) {
        vDSP_vclrD(result, incResult, (vDSP_Length)length);
        return;
    }
    if (tableLength == 1) {
        float64_t const t0 = table[0];
        vDSP_vfillD(&t0, result, incResult, (vDSP_Length)length);
        return;
    }

    float64_t const fLen = (float64_t)tableLength;
    intptr_t idx = 0;
    if (incPhase == 1) {
        simd_double4 const lenVec = fLen;
        simd_double4 const oneVec = 1.0;
        simd_double4 const zeroVec = 0.0;
        while (idx + 4 <= length) {
            simd_double4 const pv = *(simd_packed_double4 const *)(phase01 + idx);
            simd_double4 u = pv - __tg_floor(pv);
            u = simd_select(u, zeroVec, (u >= oneVec) | ~(u >= zeroVec));
            simd_double4 pos = u * lenVec;
            pos = simd_select(pos, zeroVec, pos >= lenVec);
            for (int lane = 0; lane < 4; ++lane) {
                float64_t const s = pos[lane];
                intptr_t const i0 = (intptr_t)s;
                intptr_t const i1 = (i0 + 1 == tableLength) ? 0 : (i0 + 1);
                float64_t const frac = s - (float64_t)i0;
                float64_t const v0 = table[i0];
                result[(idx + lane) * incResult] = fma(frac, table[i1] - v0, v0);
            }
            idx += 4;
        }
    }

    while (idx < length) {
        float64_t const p = phase01[idx * incPhase];
        float64_t u = p - floor(p);
        if (!(u >= 0.0) || u >= 1.0) u = 0.0;
        float64_t pos = u * fLen;
        if (pos >= fLen) pos = 0.0;
        intptr_t const i0 = (intptr_t)pos;
        intptr_t const i1 = (i0 + 1 == tableLength) ? 0 : (i0 + 1);
        float64_t const frac = pos - (float64_t)i0;
        float64_t const v0 = table[i0];
        result[idx * incResult] = fma(frac, table[i1] - v0, v0);
        ++idx;
    }
}

// MARK: Fritsch–Carlson Monotone Cubic Hermite Spline (PCHIP)

__attribute__((always_inline, overloadable)) static inline
void vDSP_pchip_slopes(float32_t const*__nonnull const xs,
                       float32_t const*__nonnull const ys,
                       float32_t      *__nonnull const slopes,
                       intptr_t const count) {
    if (count <= 0) return;
    if (count == 1) {
        slopes[0] = 0.0f;
        return;
    }
    if (count == 2) {
        float32_t const h = xs[1] - xs[0];
        float32_t const sec = (h != 0.0f) ? ((ys[1] - ys[0]) / h) : 0.0f;
        slopes[0] = sec;
        slopes[1] = sec;
        return;
    }

    intptr_t const segCount = count - 1;
    float32_t stackBuf[512];
    float32_t *buf = (segCount <= 256) ? stackBuf : (float32_t *)malloc((size_t)(2 * segCount) * sizeof(float32_t));
    float32_t *h = buf;
    float32_t *delta = buf + segCount;

    for (intptr_t k = 0; k < segCount; ++k) {
        float32_t const hk = xs[k + 1] - xs[k];
        h[k] = hk;
        delta[k] = (hk != 0.0f) ? ((ys[k + 1] - ys[k]) / hk) : 0.0f;
    }

    for (intptr_t k = 1; k < segCount; ++k) {
        float32_t const d0 = delta[k - 1];
        float32_t const d1 = delta[k];
        if (d0 == 0.0f || d1 == 0.0f || ((d0 > 0.0f) != (d1 > 0.0f))) {
            slopes[k] = 0.0f;
        } else {
            float32_t const h0 = h[k - 1];
            float32_t const h1 = h[k];
            float32_t const w1 = 2.0f * h1 + h0;
            float32_t const w2 = h1 + 2.0f * h0;
            slopes[k] = (w1 + w2) / (w1 / d0 + w2 / d1);
        }
    }

    {
        float32_t const h0 = h[0], h1 = h[1];
        float32_t const d0 = delta[0], d1 = delta[1];
        float32_t m0 = ((2.0f * h0 + h1) * d0 - h0 * d1) / (h0 + h1);
        if (d0 == 0.0f || ((m0 > 0.0f) != (d0 > 0.0f))) {
            m0 = 0.0f;
        } else if (((d0 > 0.0f) != (d1 > 0.0f)) && fabsf(m0) > fabsf(3.0f * d0)) {
            m0 = 3.0f * d0;
        }
        slopes[0] = m0;
    }

    {
        float32_t const hn1 = h[segCount - 1], hn2 = h[segCount - 2];
        float32_t const dn1 = delta[segCount - 1], dn2 = delta[segCount - 2];
        float32_t mn = ((2.0f * hn1 + hn2) * dn1 - hn1 * dn2) / (hn1 + hn2);
        if (dn1 == 0.0f || ((mn > 0.0f) != (dn1 > 0.0f))) {
            mn = 0.0f;
        } else if (((dn1 > 0.0f) != (dn2 > 0.0f)) && fabsf(mn) > fabsf(3.0f * dn1)) {
            mn = 3.0f * dn1;
        }
        slopes[count - 1] = mn;
    }

    for (intptr_t k = 0; k < segCount; ++k) {
        float32_t const dk = delta[k];
        if (dk == 0.0f) {
            slopes[k] = 0.0f;
            slopes[k + 1] = 0.0f;
        } else {
            float32_t const alpha = slopes[k] / dk;
            float32_t const beta = slopes[k + 1] / dk;
            float32_t const radSq = fmaf(alpha, alpha, beta * beta);
            if (radSq > 9.0f) {
                float32_t const tau = 3.0f / sqrtf(radSq);
                slopes[k] = tau * alpha * dk;
                slopes[k + 1] = tau * beta * dk;
            }
        }
    }

    if (buf != stackBuf) free(buf);
}

__attribute__((always_inline, overloadable)) static inline
void vDSP_pchip_slopes(float64_t const*__nonnull const xs,
                       float64_t const*__nonnull const ys,
                       float64_t      *__nonnull const slopes,
                       intptr_t const count) {
    if (count <= 0) return;
    if (count == 1) {
        slopes[0] = 0.0;
        return;
    }
    if (count == 2) {
        float64_t const h = xs[1] - xs[0];
        float64_t const sec = (h != 0.0) ? ((ys[1] - ys[0]) / h) : 0.0;
        slopes[0] = sec;
        slopes[1] = sec;
        return;
    }

    intptr_t const segCount = count - 1;
    float64_t stackBuf[512];
    float64_t *buf = (segCount <= 256) ? stackBuf : (float64_t *)malloc((size_t)(2 * segCount) * sizeof(float64_t));
    float64_t *h = buf;
    float64_t *delta = buf + segCount;

    for (intptr_t k = 0; k < segCount; ++k) {
        float64_t const hk = xs[k + 1] - xs[k];
        h[k] = hk;
        delta[k] = (hk != 0.0) ? ((ys[k + 1] - ys[k]) / hk) : 0.0;
    }

    for (intptr_t k = 1; k < segCount; ++k) {
        float64_t const d0 = delta[k - 1];
        float64_t const d1 = delta[k];
        if (d0 == 0.0 || d1 == 0.0 || ((d0 > 0.0) != (d1 > 0.0))) {
            slopes[k] = 0.0;
        } else {
            float64_t const h0 = h[k - 1];
            float64_t const h1 = h[k];
            float64_t const w1 = 2.0 * h1 + h0;
            float64_t const w2 = h1 + 2.0 * h0;
            slopes[k] = (w1 + w2) / (w1 / d0 + w2 / d1);
        }
    }

    {
        float64_t const h0 = h[0], h1 = h[1];
        float64_t const d0 = delta[0], d1 = delta[1];
        float64_t m0 = ((2.0 * h0 + h1) * d0 - h0 * d1) / (h0 + h1);
        if (d0 == 0.0 || ((m0 > 0.0) != (d0 > 0.0))) {
            m0 = 0.0;
        } else if (((d0 > 0.0) != (d1 > 0.0)) && fabs(m0) > fabs(3.0 * d0)) {
            m0 = 3.0 * d0;
        }
        slopes[0] = m0;
    }

    {
        float64_t const hn1 = h[segCount - 1], hn2 = h[segCount - 2];
        float64_t const dn1 = delta[segCount - 1], dn2 = delta[segCount - 2];
        float64_t mn = ((2.0 * hn1 + hn2) * dn1 - hn1 * dn2) / (hn1 + hn2);
        if (dn1 == 0.0 || ((mn > 0.0) != (dn1 > 0.0))) {
            mn = 0.0;
        } else if (((dn1 > 0.0) != (dn2 > 0.0)) && fabs(mn) > fabs(3.0 * dn1)) {
            mn = 3.0 * dn1;
        }
        slopes[count - 1] = mn;
    }

    for (intptr_t k = 0; k < segCount; ++k) {
        float64_t const dk = delta[k];
        if (dk == 0.0) {
            slopes[k] = 0.0;
            slopes[k + 1] = 0.0;
        } else {
            float64_t const alpha = slopes[k] / dk;
            float64_t const beta = slopes[k + 1] / dk;
            float64_t const radSq = fma(alpha, alpha, beta * beta);
            if (radSq > 9.0) {
                float64_t const tau = 3.0 / sqrt(radSq);
                slopes[k] = tau * alpha * dk;
                slopes[k + 1] = tau * beta * dk;
            }
        }
    }

    if (buf != stackBuf) free(buf);
}

__attribute__((always_inline, overloadable)) static inline
void vDSP_hermite_eval(float32_t const*__nonnull const xs,
                       float32_t const*__nonnull const ys,
                       float32_t const*__nonnull const slopes,
                       intptr_t const knotCount,
                       float32_t const*__nonnull const x, intptr_t const incx,
                       float32_t      *__nonnull const y, intptr_t const incy,
                       intptr_t const length) {
    if (length <= 0) return;
    if (knotCount <= 0) {
        vDSP_vclr(y, incy, (vDSP_Length)length);
        return;
    }
    if (knotCount == 1) {
        float32_t const yf = ys[0];
        vDSP_vfill(&yf, y, incy, (vDSP_Length)length);
        return;
    }

    float32_t const xFirst = xs[0];
    float32_t const xLast = xs[knotCount - 1];
    float32_t const yFirst = ys[0];
    float32_t const yLast = ys[knotCount - 1];
    intptr_t const maxSeg = knotCount - 2;
    intptr_t seg = 0;

    for (intptr_t i = 0; i < length; ++i) {
        float32_t const xq = x[i * incx];
        if (xq <= xFirst) {
            y[i * incy] = yFirst;
            continue;
        }
        if (xq >= xLast) {
            y[i * incy] = yLast;
            continue;
        }
        if (xq < xs[seg] || xq >= xs[seg + 1]) {
            if (seg + 1 <= maxSeg && xq >= xs[seg + 1] && xq < xs[seg + 2]) {
                ++seg;
            } else {
                intptr_t lo = 0;
                intptr_t hi = knotCount - 1;
                while (hi - lo > 1) {
                    intptr_t const mid = (lo + hi) >> 1;
                    if (xs[mid] <= xq) lo = mid;
                    else hi = mid;
                }
                seg = (lo < maxSeg) ? lo : maxSeg;
            }
        }
        float32_t const xk0 = xs[seg];
        float32_t const h = xs[seg + 1] - xk0;
        if (h <= 0.0f) {
            y[i * incy] = ys[seg];
            continue;
        }
        float32_t const t = (xq - xk0) / h;
        float32_t const yk0 = ys[seg];
        float32_t const dy = ys[seg + 1] - yk0;
        float32_t const hm0 = h * slopes[seg];
        float32_t const hm1 = h * slopes[seg + 1];
        float32_t const c3 = (hm0 + hm1) - 2.0f * dy;
        float32_t const c2 = 3.0f * dy - (2.0f * hm0 + hm1);
        float32_t const acc = fmaf(t, fmaf(t, c3, c2), hm0);
        y[i * incy] = fmaf(t, acc, yk0);
    }
}

__attribute__((always_inline, overloadable)) static inline
void vDSP_hermite_eval(float64_t const*__nonnull const xs,
                       float64_t const*__nonnull const ys,
                       float64_t const*__nonnull const slopes,
                       intptr_t const knotCount,
                       float64_t const*__nonnull const x, intptr_t const incx,
                       float64_t      *__nonnull const y, intptr_t const incy,
                       intptr_t const length) {
    if (length <= 0) return;
    if (knotCount <= 0) {
        vDSP_vclrD(y, incy, (vDSP_Length)length);
        return;
    }
    if (knotCount == 1) {
        float64_t const yf = ys[0];
        vDSP_vfillD(&yf, y, incy, (vDSP_Length)length);
        return;
    }

    float64_t const xFirst = xs[0];
    float64_t const xLast = xs[knotCount - 1];
    float64_t const yFirst = ys[0];
    float64_t const yLast = ys[knotCount - 1];
    intptr_t const maxSeg = knotCount - 2;
    intptr_t seg = 0;

    for (intptr_t i = 0; i < length; ++i) {
        float64_t const xq = x[i * incx];
        if (xq <= xFirst) {
            y[i * incy] = yFirst;
            continue;
        }
        if (xq >= xLast) {
            y[i * incy] = yLast;
            continue;
        }
        if (xq < xs[seg] || xq >= xs[seg + 1]) {
            if (seg + 1 <= maxSeg && xq >= xs[seg + 1] && xq < xs[seg + 2]) {
                ++seg;
            } else {
                intptr_t lo = 0;
                intptr_t hi = knotCount - 1;
                while (hi - lo > 1) {
                    intptr_t const mid = (lo + hi) >> 1;
                    if (xs[mid] <= xq) lo = mid;
                    else hi = mid;
                }
                seg = (lo < maxSeg) ? lo : maxSeg;
            }
        }
        float64_t const xk0 = xs[seg];
        float64_t const h = xs[seg + 1] - xk0;
        if (h <= 0.0) {
            y[i * incy] = ys[seg];
            continue;
        }
        float64_t const t = (xq - xk0) / h;
        float64_t const yk0 = ys[seg];
        float64_t const dy = ys[seg + 1] - yk0;
        float64_t const hm0 = h * slopes[seg];
        float64_t const hm1 = h * slopes[seg + 1];
        float64_t const c3 = (hm0 + hm1) - 2.0 * dy;
        float64_t const c2 = 3.0 * dy - (2.0 * hm0 + hm1);
        float64_t const acc = fma(t, fma(t, c3, c2), hm0);
        y[i * incy] = fma(t, acc, yk0);
    }
}
