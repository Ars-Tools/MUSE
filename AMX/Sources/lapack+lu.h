//
//  lapack+lu.h
//  MUSE
//
//  Created by Kota on 6/18/26.
//
#include"module.h"
#include<stdlib.h>
// MARK: getrf
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int getrf(__LAPACK_int const m, __LAPACK_int const n,
                   float32_t*__nonnull const A, __LAPACK_int const ldA,
                   __LAPACK_int*__nonnull const ipiv) {
    __LAPACK_int info = 0;
    sgetrf_(&m, &n,
            A, &ldA,
            ipiv,
            &info);
    return info;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int getrf(__LAPACK_int const m, __LAPACK_int const n,
                   float64_t*__nonnull const A, __LAPACK_int const ldA,
                   __LAPACK_int*__nonnull const ipiv) {
    __LAPACK_int info = 0;
    dgetrf_(&m, &n,
            A, &ldA,
            ipiv,
            &info);
    return info;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int getrf(__LAPACK_int const m, __LAPACK_int const n,
                   complex64_t*__nonnull const A, __LAPACK_int const ldA,
                   __LAPACK_int*__nonnull const ipiv) {
    __LAPACK_int info = 0;
    cgetrf_(&m, &n,
            (__LAPACK_float_complex *)A, &ldA,
            ipiv,
            &info);
    return info;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int getrf(__LAPACK_int const m, __LAPACK_int const n,
                   complex128_t*__nonnull const A, __LAPACK_int const ldA,
                   __LAPACK_int*__nonnull const ipiv) {
    __LAPACK_int info = 0;
    zgetrf_(&m, &n,
            (__LAPACK_double_complex *)A, &ldA,
            ipiv,
            &info);
    return info;
}
// MARK: getrs
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int getrs(__LAPACK_int const n, __LAPACK_int const nrhs,
                   float32_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA,
                   __LAPACK_int const*__nonnull const ipiv,
                   float32_t      *__nonnull const B, __LAPACK_int const ldB) {
    __LAPACK_int info = 0;
    sgetrs_((const char *)&opA,
            &n, &nrhs,
            A, &ldA,
            ipiv,
            B, &ldB,
            &info);
    return info;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int getrs(__LAPACK_int const n, __LAPACK_int const nrhs,
                   float64_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA,
                   __LAPACK_int const*__nonnull const ipiv,
                   float64_t      *__nonnull const B, __LAPACK_int const ldB) {
    __LAPACK_int info = 0;
    dgetrs_((const char *)&opA,
            &n, &nrhs,
            A, &ldA,
            ipiv,
            B, &ldB,
            &info);
    return info;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int getrs(__LAPACK_int const n, __LAPACK_int const nrhs,
                   complex64_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA,
                   __LAPACK_int const*__nonnull const ipiv,
                   complex64_t      *__nonnull const B, __LAPACK_int const ldB) {
    __LAPACK_int info = 0;
    cgetrs_((const char *)&opA,
            &n, &nrhs,
            (const __LAPACK_float_complex *)A, &ldA,
            ipiv,
            (__LAPACK_float_complex *)B, &ldB,
            &info);
    return info;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int getrs(__LAPACK_int const n, __LAPACK_int const nrhs,
                   complex128_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA,
                   __LAPACK_int const*__nonnull const ipiv,
                   complex128_t      *__nonnull const B, __LAPACK_int const ldB) {
    __LAPACK_int info = 0;
    zgetrs_((const char *)&opA,
            &n, &nrhs,
            (const __LAPACK_double_complex *)A, &ldA,
            ipiv,
            (__LAPACK_double_complex *)B, &ldB,
            &info);
    return info;
}
// MARK: getri
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int getri(__LAPACK_int const n,
                   float32_t         *__nonnull const A, __LAPACK_int const ldA,
                   __LAPACK_int const*__nonnull const ipiv,
                   float32_t         *__nullable const work, __LAPACK_int const lwork) {
    if ( 0 < lwork ) {
        __LAPACK_int info = 0;
        sgetri_(&n, A, &ldA, ipiv, work, &lwork, &info);
        return info;
    } else if ( lwork < 0 ) {
        __LAPACK_int info = 0;
        float32_t size = (float32_t)MAX(1, n);
        sgetri_(&n, A, &ldA, ipiv, &size, &lwork, &info);
        return info ? info : (__LAPACK_int)size;
    } else {
        __LAPACK_int info = 0;
        __LAPACK_int const size = MAX(1, n);
        float32_t stack_buf[64];
        float32_t *w = (size <= 64) ? stack_buf : (float32_t *)malloc((size_t)size * sizeof(float32_t));
        sgetri_(&n, A, &ldA, ipiv, w, &size, &info);
        if (w != stack_buf) free(w);
        return info;
    }
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int getri(__LAPACK_int const n,
                   float64_t         *__nonnull const A, __LAPACK_int const ldA,
                   __LAPACK_int const*__nonnull const ipiv,
                   float64_t         *__nullable const work, __LAPACK_int const lwork) {
    if ( 0 < lwork ) {
        __LAPACK_int info = 0;
        dgetri_(&n, A, &ldA, ipiv, work, &lwork, &info);
        return info;
    } else if ( lwork < 0 ) {
        __LAPACK_int info = 0;
        float64_t size = (float64_t)MAX(1, n);
        dgetri_(&n, A, &ldA, ipiv, &size, &lwork, &info);
        return info ? info : (__LAPACK_int)size;
    } else {
        __LAPACK_int info = 0;
        __LAPACK_int const size = MAX(1, n);
        float64_t stack_buf[64];
        float64_t *w = (size <= 64) ? stack_buf : (float64_t *)malloc((size_t)size * sizeof(float64_t));
        dgetri_(&n, A, &ldA, ipiv, w, &size, &info);
        if (w != stack_buf) free(w);
        return info;
    }
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int getri(__LAPACK_int const n,
                   complex64_t       *__nonnull const A, __LAPACK_int const ldA,
                   __LAPACK_int const*__nonnull const ipiv,
                   complex64_t       *__nullable const work, __LAPACK_int const lwork) {
    if ( 0 < lwork ) {
        __LAPACK_int info = 0;
        cgetri_(&n, (__LAPACK_float_complex *)A, &ldA, ipiv, (__LAPACK_float_complex *)work, &lwork, &info);
        return info;
    } else if ( lwork < 0 ) {
        __LAPACK_int info = 0;
        float32_t size[2] = { (float32_t)MAX(1, n), 0 };
        cgetri_(&n, (__LAPACK_float_complex *)A, &ldA, ipiv, (__LAPACK_float_complex *)size, &lwork, &info);
        return info ? info : (__LAPACK_int)size[0];
    } else {
        __LAPACK_int info = 0;
        __LAPACK_int const size = MAX(1, n);
        float32_t stack_buf[128];
        float32_t *w = (size <= 64) ? stack_buf : (float32_t *)malloc(2 * (size_t)size * sizeof(float32_t));
        cgetri_(&n, (__LAPACK_float_complex *)A, &ldA, ipiv, (__LAPACK_float_complex *)w, &size, &info);
        if (w != stack_buf) free(w);
        return info;
    }
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int getri(__LAPACK_int const n,
                   complex128_t      *__nonnull const A, __LAPACK_int const ldA,
                   __LAPACK_int const*__nonnull const ipiv,
                   complex128_t      *__nullable const work, __LAPACK_int const lwork) {
    if ( 0 < lwork ) {
        __LAPACK_int info = 0;
        zgetri_(&n, (__LAPACK_double_complex *)A, &ldA, ipiv, (__LAPACK_double_complex *)work, &lwork, &info);
        return info;
    } else if ( lwork < 0 ) {
        __LAPACK_int info = 0;
        float64_t size[2] = { (float64_t)MAX(1, n), 0 };
        zgetri_(&n, (__LAPACK_double_complex *)A, &ldA, ipiv, (__LAPACK_double_complex *)size, &lwork, &info);
        return info ? info : (__LAPACK_int)size[0];
    } else {
        __LAPACK_int info = 0;
        __LAPACK_int const size = MAX(1, n);
        float64_t stack_buf[128];
        float64_t *w = (size <= 64) ? stack_buf : (float64_t *)malloc(2 * (size_t)size * sizeof(float64_t));
        zgetri_(&n, (__LAPACK_double_complex *)A, &ldA, ipiv, (__LAPACK_double_complex *)w, &size, &info);
        if (w != stack_buf) free(w);
        return info;
    }
}
// MARK: laswp
__attribute__((always_inline, __overloadable__)) inline static
void laswp(__LAPACK_int const n,
           float32_t      *__nonnull const A, __LAPACK_int const ldA,
           __LAPACK_int const k1, __LAPACK_int const k2,
           __LAPACK_int const*__nonnull const ipiv, __LAPACK_int const inc) {
    slaswp_(&n, A, &ldA, &k1, &k2, ipiv, &inc);
}
__attribute__((always_inline, __overloadable__)) inline static
void laswp(__LAPACK_int const n,
           float64_t      *__nonnull const A, __LAPACK_int const ldA,
           __LAPACK_int const k1, __LAPACK_int const k2,
           __LAPACK_int const*__nonnull const ipiv, __LAPACK_int const inc) {
    dlaswp_(&n, A, &ldA, &k1, &k2, ipiv, &inc);
}
__attribute__((always_inline, __overloadable__)) inline static
void laswp(__LAPACK_int const n,
           complex64_t      *__nonnull const A, __LAPACK_int const ldA,
           __LAPACK_int const k1, __LAPACK_int const k2,
           __LAPACK_int const*__nonnull const ipiv, __LAPACK_int const inc) {
    claswp_(&n, (__LAPACK_float_complex *)A, &ldA, &k1, &k2, ipiv, &inc);
}
__attribute__((always_inline, __overloadable__)) inline static
void laswp(__LAPACK_int const n,
           complex128_t      *__nonnull const A, __LAPACK_int const ldA,
           __LAPACK_int const k1, __LAPACK_int const k2,
           __LAPACK_int const*__nonnull const ipiv, __LAPACK_int const inc) {
    zlaswp_(&n, (__LAPACK_double_complex *)A, &ldA, &k1, &k2, ipiv, &inc);
}
