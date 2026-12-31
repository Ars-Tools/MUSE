//
//  mkl+dsp.h
//  MUSE
//
#include"module.h"
// MARK: max - vv
__attribute__((always_inline, overloadable)) static inline
void vDSP_max(float32_t const*__nonnull const x, intptr_t const incx,
              float32_t const*__nonnull const y, intptr_t const incy,
              float32_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vmax(x, incx, y, incy, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_max(float64_t const*__nonnull const x, intptr_t const incx,
              float64_t const*__nonnull const y, intptr_t const incy,
              float64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vmaxD(x, incx, y, incy, z, incz, (vDSP_Length)length);
}
// MARK: min - vv
__attribute__((always_inline, overloadable)) static inline
void vDSP_min(float32_t const*__nonnull const x, intptr_t const incx,
              float32_t const*__nonnull const y, intptr_t const incy,
              float32_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vmin(x, incx, y, incy, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_min(float64_t const*__nonnull const x, intptr_t const incx,
              float64_t const*__nonnull const y, intptr_t const incy,
              float64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vminD(x, incx, y, incy, z, incz, (vDSP_Length)length);
}
// MARK: clip
__attribute__((always_inline, overloadable)) static inline
void vDSP_clip(float32_t const*__nonnull const x, intptr_t const incx,
               float32_t const low, float32_t const high,
               float32_t      *__nonnull const z, intptr_t const incz,
               intptr_t const length) {
    vDSP_vclip(x, incx, (float32_t const[]){low}, (float32_t const[]){high}, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_clip(float64_t const*__nonnull const x, intptr_t const incx,
               float64_t const low, float64_t const high,
               float64_t      *__nonnull const z, intptr_t const incz,
               intptr_t const length) {
    vDSP_vclipD(x, incx, (float64_t const[]){low}, (float64_t const[]){high}, z, incz, (vDSP_Length)length);
}
// MARK: convolve / correlate
__attribute__((always_inline, overloadable)) static inline
void vDSP_convolve(float32_t const*__nonnull const signal, intptr_t const signalStride,
                   float32_t const*__nonnull const filter, intptr_t const filterStride,
                   float32_t      *__nonnull const result, intptr_t const resultStride,
                   intptr_t const resultLength, intptr_t const filterLength) {
    vDSP_conv(signal, signalStride, filter, filterStride, result, resultStride,
              (vDSP_Length)resultLength, (vDSP_Length)filterLength);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_convolve(float64_t const*__nonnull const signal, intptr_t const signalStride,
                   float64_t const*__nonnull const filter, intptr_t const filterStride,
                   float64_t      *__nonnull const result, intptr_t const resultStride,
                   intptr_t const resultLength, intptr_t const filterLength) {
    vDSP_convD(signal, signalStride, filter, filterStride, result, resultStride,
               (vDSP_Length)resultLength, (vDSP_Length)filterLength);
}
// MARK: reductions (sum, sumsq, maxval, minval)
__attribute__((always_inline, overloadable)) static inline
float32_t vDSP_sum(float32_t const*__nonnull const x, intptr_t const incx, intptr_t const length) {
    float32_t result = 0;
    vDSP_sve(x, incx, &result, (vDSP_Length)length);
    return result;
}
__attribute__((always_inline, overloadable)) static inline
float64_t vDSP_sum(float64_t const*__nonnull const x, intptr_t const incx, intptr_t const length) {
    float64_t result = 0;
    vDSP_sveD(x, incx, &result, (vDSP_Length)length);
    return result;
}
__attribute__((always_inline, overloadable)) static inline
float32_t vDSP_sumsq(float32_t const*__nonnull const x, intptr_t const incx, intptr_t const length) {
    float32_t result = 0;
    vDSP_svesq(x, incx, &result, (vDSP_Length)length);
    return result;
}
__attribute__((always_inline, overloadable)) static inline
float64_t vDSP_sumsq(float64_t const*__nonnull const x, intptr_t const incx, intptr_t const length) {
    float64_t result = 0;
    vDSP_svesqD(x, incx, &result, (vDSP_Length)length);
    return result;
}
__attribute__((always_inline, overloadable)) static inline
float32_t vDSP_maxval(float32_t const*__nonnull const x, intptr_t const incx, intptr_t const length) {
    float32_t result = 0;
    vDSP_maxv(x, incx, &result, (vDSP_Length)length);
    return result;
}
__attribute__((always_inline, overloadable)) static inline
float64_t vDSP_maxval(float64_t const*__nonnull const x, intptr_t const incx, intptr_t const length) {
    float64_t result = 0;
    vDSP_maxvD(x, incx, &result, (vDSP_Length)length);
    return result;
}
__attribute__((always_inline, overloadable)) static inline
float32_t vDSP_minval(float32_t const*__nonnull const x, intptr_t const incx, intptr_t const length) {
    float32_t result = 0;
    vDSP_minv(x, incx, &result, (vDSP_Length)length);
    return result;
}
__attribute__((always_inline, overloadable)) static inline
float64_t vDSP_minval(float64_t const*__nonnull const x, intptr_t const incx, intptr_t const length) {
    float64_t result = 0;
    vDSP_minvD(x, incx, &result, (vDSP_Length)length);
    return result;
}
// MARK: polynomial evaluation (descending coefficients p[0]*x^degreeP + ... + p[degreeP])
__attribute__((always_inline, overloadable)) static inline
void vDSP_poly(float32_t const*__nonnull const p, intptr_t const incp,
               float32_t const*__nonnull const x, intptr_t const incx,
               float32_t      *__nonnull const y, intptr_t const incy,
               intptr_t const length, intptr_t const degreeP) {
    vDSP_vpoly(p, incp, x, incx, y, incy, (vDSP_Length)length, (vDSP_Length)degreeP);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_poly(float64_t const*__nonnull const p, intptr_t const incp,
               float64_t const*__nonnull const x, intptr_t const incx,
               float64_t      *__nonnull const y, intptr_t const incy,
               intptr_t const length, intptr_t const degreeP) {
    vDSP_vpolyD(p, incp, x, incx, y, incy, (vDSP_Length)length, (vDSP_Length)degreeP);
}
// MARK: table lookup (linear & quadratic interpolation)
__attribute__((always_inline, overloadable)) static inline
void vDSP_lint(float32_t const*__nonnull const table,
               float32_t const*__nonnull const indexVector, intptr_t const incIndex,
               float32_t      *__nonnull const result, intptr_t const incResult,
               intptr_t const lengthResult, intptr_t const lengthTable) {
    vDSP_vlint(table, indexVector, incIndex, result, incResult,
               (vDSP_Length)lengthResult, (vDSP_Length)lengthTable);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_lint(float64_t const*__nonnull const table,
               float64_t const*__nonnull const indexVector, intptr_t const incIndex,
               float64_t      *__nonnull const result, intptr_t const incResult,
               intptr_t const lengthResult, intptr_t const lengthTable) {
    vDSP_vlintD(table, indexVector, incIndex, result, incResult,
                (vDSP_Length)lengthResult, (vDSP_Length)lengthTable);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_qint(float32_t const*__nonnull const table,
               float32_t const*__nonnull const indexVector, intptr_t const incIndex,
               float32_t      *__nonnull const result, intptr_t const incResult,
               intptr_t const lengthResult, intptr_t const lengthTable) {
    vDSP_vqint(table, indexVector, incIndex, result, incResult,
               (vDSP_Length)lengthResult, (vDSP_Length)lengthTable);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_qint(float64_t const*__nonnull const table,
               float64_t const*__nonnull const indexVector, intptr_t const incIndex,
               float64_t      *__nonnull const result, intptr_t const incResult,
               intptr_t const lengthResult, intptr_t const lengthTable) {
    vDSP_vqintD(table, indexVector, incIndex, result, incResult,
                (vDSP_Length)lengthResult, (vDSP_Length)lengthTable);
}
