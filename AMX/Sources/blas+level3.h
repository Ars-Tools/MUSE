//
//  blas+level3.h
//  MUSE
//
//  Created by Kota on 6/18/26.
//
#include"module.h"
// MARK: gemm
__attribute__((always_inline, overloadable)) static inline
void gemm(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const k,
          float32_t const alpha,
          float32_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA,
          float32_t const*__nonnull const B, __LAPACK_int const ldB, op_t const opB,
          float32_t const beta,
          float32_t      *__nonnull const C, __LAPACK_int const ldC) {
    sgemm_((const char *)&opA, (const char *)&opB,
           &m, &n, &k,
           &alpha,
           A, &ldA,
           B, &ldB,
           &beta,
           C, &ldC);
}
__attribute__((always_inline, overloadable)) static inline
void gemm(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const k,
          float64_t const alpha,
          float64_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA,
          float64_t const*__nonnull const B, __LAPACK_int const ldB, op_t const opB,
          float64_t const beta,
          float64_t      *__nonnull const C, __LAPACK_int const ldC) {
    dgemm_((const char *)&opA, (const char *)&opB,
           &m, &n, &k,
           &alpha,
           A, &ldA,
           B, &ldB,
           &beta,
           C, &ldC);
}
__attribute__((always_inline, overloadable)) static inline
void gemm(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const k,
          complex64_t const alpha,
          complex64_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA,
          complex64_t const*__nonnull const B, __LAPACK_int const ldB, op_t const opB,
          complex64_t const beta,
          complex64_t      *__nonnull const C, __LAPACK_int const ldC) {
    cgemm_((const char *)&opA, (const char *)&opB,
           &m, &n, &k,
           (const __LAPACK_float_complex *)&alpha,
           (const __LAPACK_float_complex *)A, &ldA,
           (const __LAPACK_float_complex *)B, &ldB,
           (const __LAPACK_float_complex *)&beta,
           (__LAPACK_float_complex *)C, &ldC);
}
__attribute__((always_inline, overloadable)) static inline
void gemm(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const k,
          complex128_t const alpha,
          complex128_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA,
          complex128_t const*__nonnull const B, __LAPACK_int const ldB, op_t const opB,
          complex128_t const beta,
          complex128_t      *__nonnull const C, __LAPACK_int const ldC) {
    zgemm_((const char *)&opA, (const char *)&opB,
           &m, &n, &k,
           (const __LAPACK_double_complex *)&alpha,
           (const __LAPACK_double_complex *)A, &ldA,
           (const __LAPACK_double_complex *)B, &ldB,
           (const __LAPACK_double_complex *)&beta,
           (__LAPACK_double_complex *)C, &ldC);
}
// MARK: symm
__attribute__((always_inline, overloadable)) static inline
void symm(__LAPACK_int const M, __LAPACK_int const N,
          float32_t const alpha,
          float32_t const*__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA, side_t const sideA,
          float32_t const*__nonnull const B, __LAPACK_int const ldB,
          float32_t const beta,
          float32_t      *__nonnull const C, __LAPACK_int const ldC) {
    ssymm_((const char *)&sideA, (const char *)&uploA,
           &M, &N,
           &alpha,
           A, &ldA,
           B, &ldB,
           &beta,
           C, &ldC);
}
__attribute__((always_inline, overloadable)) static inline
void symm(__LAPACK_int const M, __LAPACK_int const N,
          float64_t const alpha,
          float64_t const*__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA, side_t const sideA,
          float64_t const*__nonnull const B, __LAPACK_int const ldB,
          float64_t const beta,
          float64_t      *__nonnull const C, __LAPACK_int const ldC) {
    dsymm_((const char *)&sideA, (const char *)&uploA,
           &M, &N,
           &alpha,
           A, &ldA,
           B, &ldB,
           &beta,
           C, &ldC);
}
__attribute__((always_inline, overloadable)) static inline
void symm(__LAPACK_int const M, __LAPACK_int const N,
          complex64_t const alpha,
          complex64_t const*__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA, side_t const sideA,
          complex64_t const*__nonnull const B, __LAPACK_int const ldB,
          complex64_t const beta,
          complex64_t      *__nonnull const C, __LAPACK_int const ldC) {
    csymm_((const char *)&sideA, (const char *)&uploA,
           &M, &N,
           (const __LAPACK_float_complex *)&alpha,
           (const __LAPACK_float_complex *)A, &ldA,
           (const __LAPACK_float_complex *)B, &ldB,
           (const __LAPACK_float_complex *)&beta,
           (__LAPACK_float_complex *)C, &ldC);
}
__attribute__((always_inline, overloadable)) static inline
void symm(__LAPACK_int const M, __LAPACK_int const N,
          complex128_t const alpha,
          complex128_t const*__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA, side_t const sideA,
          complex128_t const*__nonnull const B, __LAPACK_int const ldB,
          complex128_t const beta,
          complex128_t      *__nonnull const C, __LAPACK_int const ldC) {
    zsymm_((const char *)&sideA, (const char *)&uploA,
           &M, &N,
           (const __LAPACK_double_complex *)&alpha,
           (const __LAPACK_double_complex *)A, &ldA,
           (const __LAPACK_double_complex *)B, &ldB,
           (const __LAPACK_double_complex *)&beta,
           (__LAPACK_double_complex *)C, &ldC);
}
__attribute__((always_inline, overloadable)) static inline
void hemm(__LAPACK_int const M, __LAPACK_int const N,
          complex64_t const alpha,
          complex64_t const*__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA, side_t const sideA,
          complex64_t const*__nonnull const B, __LAPACK_int const ldB,
          complex64_t const beta,
          complex64_t      *__nonnull const C, __LAPACK_int const ldC) {
    chemm_((const char *)&sideA, (const char *)&uploA,
           &M, &N,
           (const __LAPACK_float_complex *)&alpha,
           (const __LAPACK_float_complex *)A, &ldA,
           (const __LAPACK_float_complex *)B, &ldB,
           (const __LAPACK_float_complex *)&beta,
           (__LAPACK_float_complex *)C, &ldC);
}
__attribute__((always_inline, overloadable)) static inline
void hemm(__LAPACK_int const M, __LAPACK_int const N,
          complex128_t const alpha,
          complex128_t const*__nonnull const A, __LAPACK_int const ldA, uplo_t const uploA, side_t const sideA,
          complex128_t const*__nonnull const B, __LAPACK_int const ldB,
          complex128_t const beta,
          complex128_t      *__nonnull const C, __LAPACK_int const ldC) {
    zhemm_((const char *)&sideA, (const char *)&uploA,
           &M, &N,
           (const __LAPACK_double_complex *)&alpha,
           (const __LAPACK_double_complex *)A, &ldA,
           (const __LAPACK_double_complex *)B, &ldB,
           (const __LAPACK_double_complex *)&beta,
           (__LAPACK_double_complex *)C, &ldC);
}
// MARK: trmm
__attribute__((always_inline, overloadable)) static inline
void trmm(__LAPACK_int const M, __LAPACK_int const N,
          float32_t const alpha,
          float32_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA, uplo_t const uploA, diag_t const diagA, side_t const sideA,
          float32_t      *__nonnull const B, __LAPACK_int const ldB) {
    strmm_((const char *)&sideA,
           (const char *)&uploA, (const char *)&opA, (const char *)&diagA,
           &M, &N,
           &alpha,
           A, &ldA,
           B, &ldB);
}
__attribute__((always_inline, overloadable)) static inline
void trmm(__LAPACK_int const M, __LAPACK_int const N,
          float64_t const alpha,
          float64_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA, uplo_t const uploA, diag_t const diagA, side_t const sideA,
          float64_t      *__nonnull const B, __LAPACK_int const ldB) {
    dtrmm_((const char *)&sideA,
           (const char *)&uploA, (const char *)&opA, (const char *)&diagA,
           &M, &N,
           &alpha,
           A, &ldA,
           B, &ldB);
}
__attribute__((always_inline, overloadable)) static inline
void trmm(__LAPACK_int const M, __LAPACK_int const N,
          complex64_t const alpha,
          complex64_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA, uplo_t const uploA, diag_t const diagA, side_t const sideA,
          complex64_t      *__nonnull const B, __LAPACK_int const ldB) {
    ctrmm_((const char *)&sideA,
           (const char *)&uploA, (const char *)&opA, (const char *)&diagA,
           &M, &N,
           (const __LAPACK_float_complex *)&alpha,
           (const __LAPACK_float_complex *)A, &ldA,
           (__LAPACK_float_complex *)B, &ldB);
}
__attribute__((always_inline, overloadable)) static inline
void trmm(__LAPACK_int const M, __LAPACK_int const N,
          complex128_t const alpha,
          complex128_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA, uplo_t const uploA, diag_t const diagA, side_t const sideA,
          complex128_t      *__nonnull const B, __LAPACK_int const ldB) {
    ztrmm_((const char *)&sideA,
           (const char *)&uploA, (const char *)&opA, (const char *)&diagA,
           &M, &N,
           (const __LAPACK_double_complex *)&alpha,
           (const __LAPACK_double_complex *)A, &ldA,
           (__LAPACK_double_complex *)B, &ldB);
}
// MARK: syrk
__attribute__((always_inline, overloadable)) static inline
void syrk(__LAPACK_int const N, __LAPACK_int const K,
          float32_t const alpha,
          float32_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA,
          float32_t const beta,
          float32_t      *__nonnull const C, __LAPACK_int const ldC, uplo_t const uploC) {
    ssyrk_((const char *)&uploC,
           (const char *)&opA,
           &N, &K,
           &alpha,
           A, &ldA,
           &beta,
           C, &ldC);
}
__attribute__((always_inline, overloadable)) static inline
void syrk(__LAPACK_int const N, __LAPACK_int const K,
          float64_t const alpha,
          float64_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA,
          float64_t const beta,
          float64_t      *__nonnull const C, __LAPACK_int const ldC, uplo_t const uploC) {
    dsyrk_((const char *)&uploC,
           (const char *)&opA,
           &N, &K,
           &alpha,
           A, &ldA,
           &beta,
           C, &ldC);
}
__attribute__((always_inline, overloadable)) static inline
void syrk(__LAPACK_int const N, __LAPACK_int const K,
          complex64_t const alpha,
          complex64_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA,
          complex64_t const beta,
          complex64_t      *__nonnull const C, __LAPACK_int const ldC, uplo_t const uploC) {
    csyrk_((const char *)&uploC,
           (const char *)&opA,
           &N, &K,
           (const __LAPACK_float_complex *)&alpha,
           (const __LAPACK_float_complex *)A, &ldA,
           (const __LAPACK_float_complex *)&beta,
           (__LAPACK_float_complex *)C, &ldC);
}
__attribute__((always_inline, overloadable)) static inline
void syrk(__LAPACK_int const N, __LAPACK_int const K,
          complex128_t const alpha,
          complex128_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA,
          complex128_t const beta,
          complex128_t      *__nonnull const C, __LAPACK_int const ldC, uplo_t const uploC) {
    zsyrk_((const char *)&uploC,
           (const char *)&opA,
           &N, &K,
           (const __LAPACK_double_complex *)&alpha,
           (const __LAPACK_double_complex *)A, &ldA,
           (const __LAPACK_double_complex *)&beta,
           (__LAPACK_double_complex *)C, &ldC);
}
__attribute__((always_inline, overloadable)) static inline
void herk(__LAPACK_int const N, __LAPACK_int const K,
          float32_t const alpha,
          complex64_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA,
          float32_t const beta,
          complex64_t      *__nonnull const C, __LAPACK_int const ldC, uplo_t const uploC) {
    cherk_((const char *)&uploC,
           (const char *)&opA,
           &N, &K,
           &alpha,
           (const __LAPACK_float_complex *)A, &ldA,
           &beta,
           (__LAPACK_float_complex *)C, &ldC);
}
__attribute__((always_inline, overloadable)) static inline
void herk(__LAPACK_int const N, __LAPACK_int const K,
          float64_t const alpha,
          complex128_t const*__nonnull const A, __LAPACK_int const ldA, op_t const opA,
          float64_t const beta,
          complex128_t      *__nonnull const C, __LAPACK_int const ldC, uplo_t const uploC) {
    zherk_((const char *)&uploC,
           (const char *)&opA,
           &N, &K,
           &alpha,
           (const __LAPACK_double_complex *)A, &ldA,
           &beta,
           (__LAPACK_double_complex *)C, &ldC);
}
