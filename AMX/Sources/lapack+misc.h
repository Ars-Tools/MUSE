//
//  lapack+misc.h
//  MUSE
//
//  Created by Kota on 6/26/26.
//
#include"module.h"
#include<stdlib.h>
#ifndef __LAPACK_MISC_H
#define __LAPACK_MISC_H
__attribute__((always_inline, overloadable)) inline static
void lacgv(__LAPACK_int const length,
           complex64_t*__nonnull const x, __LAPACK_int const incx) {
    clacgv_(&length, (__LAPACK_float_complex *)x, &incx);
}
__attribute__((always_inline, overloadable)) inline static
void lacgv(__LAPACK_int const length,
           complex128_t*__nonnull const x, __LAPACK_int const incx) {
    zlacgv_(&length, (__LAPACK_double_complex *)x, &incx);
}
// MARK: TRCON
typedef CF_ENUM(char) {
    trcon_norm_t_O = 'O',
    trcon_norm_t_I = 'I',
} trcon_norm_t;
// WORK: 3*n reals; IWORK: n integers. TRCON has no workspace query.
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int trcon(trcon_norm_t const f,
                   __LAPACK_int const n,
                   float32_t const*_Nullable const A, __LAPACK_int const ldA, uplo_t const uploA, diag_t const diagA,
                   float32_t      *__nonnull const rcond,
                   float32_t      *_Nullable work,
                   __LAPACK_int   *_Nullable iwork) {
    __LAPACK_int const nn = MAX(1, n);
    float32_t stack_work[192];
    __LAPACK_int stack_iwork[64];
    float32_t *w = work ? work : ((nn <= 64) ? stack_work : (float32_t *)malloc(3 * (size_t)nn * sizeof(float32_t)));
    __LAPACK_int *iw = iwork ? iwork : ((nn <= 64) ? stack_iwork : (__LAPACK_int *)malloc((size_t)nn * sizeof(__LAPACK_int)));
    __LAPACK_int info = 0;
    strcon_((const char *)&f, (const char *)&uploA, (const char *)&diagA, &n, A, &ldA, rcond, w, iw, &info);
    if (!work && w != stack_work) free(w);
    if (!iwork && iw != stack_iwork) free(iw);
    return info;
}

// WORK: 3*n reals; IWORK: n integers. TRCON has no workspace query.
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int trcon(trcon_norm_t const f,
                   __LAPACK_int const n,
                   float64_t const*_Nullable const A, __LAPACK_int const ldA, uplo_t const uploA, diag_t const diagA,
                   float64_t      *__nonnull const rcond,
                   float64_t      *_Nullable work,
                   __LAPACK_int   *_Nullable iwork) {
    __LAPACK_int const nn = MAX(1, n);
    float64_t stack_work[192];
    __LAPACK_int stack_iwork[64];
    float64_t *w = work ? work : ((nn <= 64) ? stack_work : (float64_t *)malloc(3 * (size_t)nn * sizeof(float64_t)));
    __LAPACK_int *iw = iwork ? iwork : ((nn <= 64) ? stack_iwork : (__LAPACK_int *)malloc((size_t)nn * sizeof(__LAPACK_int)));
    __LAPACK_int info = 0;
    dtrcon_((const char *)&f, (const char *)&uploA, (const char *)&diagA, &n, A, &ldA, rcond, w, iw, &info);
    if (!work && w != stack_work) free(w);
    if (!iwork && iw != stack_iwork) free(iw);
    return info;
}

// WORK: 2*n complex values; RWORK: n reals; RCOND is real.
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int trcon(trcon_norm_t const f,
                   __LAPACK_int const n,
                   complex64_t const*_Nullable const A, __LAPACK_int const ldA, uplo_t const uploA, diag_t const diagA,
                   float32_t        *__nonnull const rcond,
                   complex64_t      *_Nullable work,
                   float32_t        *_Nullable rwork) {
    __LAPACK_int const nn = MAX(1, n);
    float32_t stack_work[256];
    float32_t stack_rwork[64];
    float32_t *w = work ? (float32_t *)work : ((nn <= 64) ? stack_work : (float32_t *)malloc(4 * (size_t)nn * sizeof(float32_t)));
    float32_t *rw = rwork ? rwork : ((nn <= 64) ? stack_rwork : (float32_t *)malloc((size_t)nn * sizeof(float32_t)));
    __LAPACK_int info = 0;
    ctrcon_((const char *)&f, (const char *)&uploA, (const char *)&diagA, &n,
            (const __LAPACK_float_complex *)A, &ldA, rcond,
            (__LAPACK_float_complex *)w, rw, &info);
    if (!work && w != stack_work) free(w);
    if (!rwork && rw != stack_rwork) free(rw);
    return info;
}

// WORK: 2*n complex values; RWORK: n reals; RCOND is real.
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int trcon(trcon_norm_t const f,
                   __LAPACK_int const n,
                   complex128_t const*_Nullable const A, __LAPACK_int const ldA, uplo_t const uploA, diag_t const diagA,
                   float64_t         *__nonnull const rcond,
                   complex128_t      *_Nullable work,
                   float64_t         *_Nullable rwork) {
    __LAPACK_int const nn = MAX(1, n);
    float64_t stack_work[256];
    float64_t stack_rwork[64];
    float64_t *w = work ? (float64_t *)work : ((nn <= 64) ? stack_work : (float64_t *)malloc(4 * (size_t)nn * sizeof(float64_t)));
    float64_t *rw = rwork ? rwork : ((nn <= 64) ? stack_rwork : (float64_t *)malloc((size_t)nn * sizeof(float64_t)));
    __LAPACK_int info = 0;
    ztrcon_((const char *)&f, (const char *)&uploA, (const char *)&diagA, &n,
            (const __LAPACK_double_complex *)A, &ldA, rcond,
            (__LAPACK_double_complex *)w, rw, &info);
    if (!work && w != stack_work) free(w);
    if (!rwork && rw != stack_rwork) free(rw);
    return info;
}
#endif
