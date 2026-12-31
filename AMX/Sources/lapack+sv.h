//
//  lapack+sv.h
//  MUSE
//
//  Created by Kota on 6/18/26.
//
#include"module.h"
// MARK: gesv
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int gesv(__LAPACK_int const n, __LAPACK_int const nrhs,
                  float32_t      *__nonnull const A, __LAPACK_int const ldA, op_t const opA,
                  __LAPACK_int   *__nonnull ipiv,
                  float32_t      *__nonnull const B, __LAPACK_int const ldB) {
    (void)opA;
    __LAPACK_int info = 0;
    sgesv_(&n, &nrhs,
           A, &ldA,
           ipiv,
           B, &ldB,
           &info);
    return info;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int gesv(__LAPACK_int const n, __LAPACK_int const nrhs,
                  float64_t      *__nonnull const A, __LAPACK_int const ldA, op_t const opA,
                  __LAPACK_int   *__nonnull ipiv,
                  float64_t      *__nonnull const B, __LAPACK_int const ldB) {
    (void)opA;
    __LAPACK_int info = 0;
    dgesv_(&n, &nrhs,
           A, &ldA,
           ipiv,
           B, &ldB,
           &info);
    return info;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int gesv(__LAPACK_int const n, __LAPACK_int const nrhs,
                  complex64_t    *__nonnull const A, __LAPACK_int const ldA, op_t const opA,
                  __LAPACK_int   *__nonnull ipiv,
                  complex64_t    *__nonnull const B, __LAPACK_int const ldB) {
    (void)opA;
    __LAPACK_int info = 0;
    cgesv_(&n, &nrhs,
           (__LAPACK_float_complex *)A, &ldA,
           ipiv,
           (__LAPACK_float_complex *)B, &ldB,
           &info);
    return info;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int gesv(__LAPACK_int const n, __LAPACK_int const nrhs,
                  complex128_t   *__nonnull const A, __LAPACK_int const ldA, op_t const opA,
                  __LAPACK_int   *__nonnull ipiv,
                  complex128_t   *__nonnull const B, __LAPACK_int const ldB) {
    (void)opA;
    __LAPACK_int info = 0;
    zgesv_(&n, &nrhs,
           (__LAPACK_double_complex *)A, &ldA,
           ipiv,
           (__LAPACK_double_complex *)B, &ldB,
           &info);
    return info;
}
// MARK: posv
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int posv(__LAPACK_int const n, __LAPACK_int const nrhs,
                  float32_t      *__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA,
                  float32_t      *__nonnull const B, __LAPACK_int const ldB) {
    __LAPACK_int info = 0;
    sposv_((const char *)&uploA,
           &n, &nrhs,
           A, &ldA,
           B, &ldB,
           &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int posv(__LAPACK_int const n, __LAPACK_int const nrhs,
                  float64_t      *__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA,
                  float64_t      *__nonnull const B, __LAPACK_int const ldB) {
    __LAPACK_int info = 0;
    dposv_((const char *)&uploA,
           &n, &nrhs,
           A, &ldA,
           B, &ldB,
           &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int posv(__LAPACK_int const n, __LAPACK_int const nrhs,
                  complex64_t    *__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA,
                  complex64_t    *__nonnull const B, __LAPACK_int const ldB) {
    __LAPACK_int info = 0;
    cposv_((const char *)&uploA,
           &n, &nrhs,
           (__LAPACK_float_complex *)A, &ldA,
           (__LAPACK_float_complex *)B, &ldB,
           &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int posv(__LAPACK_int const n, __LAPACK_int const nrhs,
                  complex128_t   *__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA,
                  complex128_t   *__nonnull const B, __LAPACK_int const ldB) {
    __LAPACK_int info = 0;
    zposv_((const char *)&uploA,
           &n, &nrhs,
           (__LAPACK_double_complex *)A, &ldA,
           (__LAPACK_double_complex *)B, &ldB,
           &info);
    return info;
}
// MARK: POTRF & POTRS
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int potrf(__LAPACK_int const n, float32_t    *__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA) {
    __LAPACK_int info = 0;
    spotrf_((const char *)&uploA, &n, A, &ldA, &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int potrf(__LAPACK_int const n, float64_t    *__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA) {
    __LAPACK_int info = 0;
    dpotrf_((const char *)&uploA, &n, A, &ldA, &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int potrf(__LAPACK_int const n, complex64_t  *__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA) {
    __LAPACK_int info = 0;
    cpotrf_((const char *)&uploA, &n, (__LAPACK_float_complex *)A, &ldA, &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int potrf(__LAPACK_int const n, complex128_t *__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA) {
    __LAPACK_int info = 0;
    zpotrf_((const char *)&uploA, &n, (__LAPACK_double_complex *)A, &ldA, &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int potrs(__LAPACK_int const n, __LAPACK_int const nrhs,
                   float32_t const*__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA,
                   float32_t      *__nonnull const B, __LAPACK_int const ldB) {
    __LAPACK_int info = 0;
    spotrs_((const char *)&uploA,
            &n, &nrhs,
            A, &ldA,
            B, &ldB,
            &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int potrs(__LAPACK_int const n, __LAPACK_int const nrhs,
                   float64_t const*__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA,
                   float64_t      *__nonnull const B, __LAPACK_int const ldB) {
    __LAPACK_int info = 0;
    dpotrs_((const char *)&uploA,
            &n, &nrhs,
            A, &ldA,
            B, &ldB,
            &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int potrs(__LAPACK_int const n, __LAPACK_int const nrhs,
                   complex64_t const*__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA,
                   complex64_t      *__nonnull const B, __LAPACK_int const ldB) {
    __LAPACK_int info = 0;
    cpotrs_((const char *)&uploA,
            &n, &nrhs,
            (const __LAPACK_float_complex *)A, &ldA,
            (__LAPACK_float_complex *)B, &ldB,
            &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int potrs(__LAPACK_int const n, __LAPACK_int const nrhs,
                   complex128_t const*__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA,
                   complex128_t      *__nonnull const B, __LAPACK_int const ldB) {
    __LAPACK_int info = 0;
    zpotrs_((const char *)&uploA,
            &n, &nrhs,
            (const __LAPACK_double_complex *)A, &ldA,
            (__LAPACK_double_complex *)B, &ldB,
            &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int potri(__LAPACK_int const n,
                   float32_t * __nonnull const A, __LAPACK_int const ldA, uplo_t const uploA) {
    __LAPACK_int info = 0;
    spotri_((const char *)&uploA, &n,
            A, &ldA, &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int potri(__LAPACK_int const n,
                   float64_t * __nonnull const A, __LAPACK_int const ldA, uplo_t const uploA) {
    __LAPACK_int info = 0;
    dpotri_((const char *)&uploA, &n,
            A, &ldA, &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int potri(__LAPACK_int const n,
                   complex64_t * __nonnull const A, __LAPACK_int const ldA, uplo_t const uploA) {
    __LAPACK_int info = 0;
    cpotri_((const char *)&uploA, &n,
            (__LAPACK_float_complex *)A, &ldA, &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int potri(__LAPACK_int const n,
                   complex128_t * __nonnull const A, __LAPACK_int const ldA, uplo_t const uploA) {
    __LAPACK_int info = 0;
    zpotri_((const char *)&uploA, &n,
            (__LAPACK_double_complex *)A, &ldA, &info);
    return info;
}
