//
//  blas.h
//  MUSE
//
//  Created by Kota on 6/18/26.
//
#include"module.h"
// MARK: axpy
__attribute__((always_inline, overloadable)) static inline
void axpy(__LAPACK_int const N,
          float32_t const alpha,
          float32_t const*__nonnull const x, __LAPACK_int const incx,
          float32_t      *__nonnull const y, __LAPACK_int const incy) {
    saxpy_(&N,
           &alpha,
           x, &incx,
           y, &incy);
}
__attribute__((always_inline, overloadable)) static inline
void axpy(__LAPACK_int const N,
          float64_t const alpha,
          float64_t const*__nonnull const x, __LAPACK_int const incx,
          float64_t      *__nonnull const y, __LAPACK_int const incy) {
    daxpy_(&N,
           &alpha,
           x, &incx,
           y, &incy);
}
__attribute__((always_inline, overloadable)) static inline
void axpy(__LAPACK_int const N,
          complex64_t const alpha,
          complex64_t const*__nonnull const x, __LAPACK_int const incx,
          complex64_t      *__nonnull const y, __LAPACK_int const incy) {
    caxpy_(&N,
           (const __LAPACK_float_complex *)&alpha,
           (const __LAPACK_float_complex *)x, &incx,
           (__LAPACK_float_complex *)y, &incy);
}
__attribute__((always_inline, overloadable)) static inline
void axpy(__LAPACK_int const N,
          complex128_t const alpha,
          complex128_t const*__nonnull const x, __LAPACK_int const incx,
          complex128_t      *__nonnull const y, __LAPACK_int const incy) {
    zaxpy_(&N,
           (const __LAPACK_double_complex *)&alpha,
           (const __LAPACK_double_complex *)x, &incx,
           (__LAPACK_double_complex *)y, &incy);
}
// MARK: scal
__attribute__((always_inline, overloadable)) static inline
void scal(__LAPACK_int const N,
          float32_t const alpha,
          float32_t      *__nonnull const x, __LAPACK_int const inc) {
    sscal_(&N, &alpha, x, &inc);
}
__attribute__((always_inline, overloadable)) static inline
void scal(__LAPACK_int const N,
          float64_t const alpha,
          float64_t      *__nonnull const x, __LAPACK_int const inc) {
    dscal_(&N, &alpha, x, &inc);
}
__attribute__((always_inline, overloadable)) static inline
void scal(__LAPACK_int const N,
          complex64_t const alpha,
          complex64_t      *__nonnull const x, __LAPACK_int const inc) {
    cscal_(&N, (const __LAPACK_float_complex *)&alpha, (__LAPACK_float_complex *)x, &inc);
}
__attribute__((always_inline, overloadable)) static inline
void scal(__LAPACK_int const N,
          complex128_t const alpha,
          complex128_t      *__nonnull const x, __LAPACK_int const inc) {
    zscal_(&N, (const __LAPACK_double_complex *)&alpha, (__LAPACK_double_complex *)x, &inc);
}
// MARK: copy
__attribute__((always_inline, overloadable)) static inline
void copy(__LAPACK_int const N,
          float32_t const*__nonnull const x, __LAPACK_int const incx,
          float32_t      *__nonnull const y, __LAPACK_int const incy) {
    scopy_(&N, x, &incx, y, &incy);
}
__attribute__((always_inline, overloadable)) static inline
void copy(__LAPACK_int const N,
          float64_t const*__nonnull const x, __LAPACK_int const incx,
          float64_t      *__nonnull const y, __LAPACK_int const incy) {
    dcopy_(&N, x, &incx, y, &incy);
}
__attribute__((always_inline, overloadable)) static inline
void copy(__LAPACK_int const N,
          complex64_t const*__nonnull const x, __LAPACK_int const incx,
          complex64_t      *__nonnull const y, __LAPACK_int const incy) {
    ccopy_(&N, (const __LAPACK_float_complex *)x, &incx, (__LAPACK_float_complex *)y, &incy);
}
__attribute__((always_inline, overloadable)) static inline
void copy(__LAPACK_int const N,
          complex128_t const*__nonnull const x, __LAPACK_int const incx,
          complex128_t      *__nonnull const y, __LAPACK_int const incy) {
    zcopy_(&N, (const __LAPACK_double_complex *)x, &incx, (__LAPACK_double_complex *)y, &incy);
}
// MARK: swap
__attribute__((always_inline, overloadable)) static inline
void swap(__LAPACK_int const N,
          float32_t      *__nonnull const x, __LAPACK_int const incx,
          float32_t      *__nonnull const y, __LAPACK_int const incy) {
    sswap_(&N, x, &incx, y, &incy);
}
__attribute__((always_inline, overloadable)) static inline
void swap(__LAPACK_int const N,
          float64_t      *__nonnull const x, __LAPACK_int const incx,
          float64_t      *__nonnull const y, __LAPACK_int const incy) {
    dswap_(&N, x, &incx, y, &incy);
}
__attribute__((always_inline, overloadable)) static inline
void swap(__LAPACK_int const N,
          complex64_t      *__nonnull const x, __LAPACK_int const incx,
          complex64_t      *__nonnull const y, __LAPACK_int const incy) {
    cswap_(&N, (__LAPACK_float_complex *)x, &incx, (__LAPACK_float_complex *)y, &incy);
}
__attribute__((always_inline, overloadable)) static inline
void swap(__LAPACK_int const N,
          complex128_t      *__nonnull const x, __LAPACK_int const incx,
          complex128_t      *__nonnull const y, __LAPACK_int const incy) {
    zswap_(&N, (__LAPACK_double_complex *)x, &incx, (__LAPACK_double_complex *)y, &incy);
}
// MARK: dot
__attribute__((always_inline, overloadable)) static inline
float32_t dot(__LAPACK_int const N,
              float32_t const*__nonnull const x, __LAPACK_int const incx,
              float32_t const*__nonnull const y, __LAPACK_int const incy) {
    return sdot_(&N, x, &incx, y, &incy);
}
__attribute__((always_inline, overloadable)) static inline
float64_t dot(__LAPACK_int const N,
              float64_t const*__nonnull const x, __LAPACK_int const incx,
              float64_t const*__nonnull const y, __LAPACK_int const incy) {
    return ddot_(&N, x, &incx, y, &incy);
}
__attribute__((always_inline, overloadable)) static inline
complex64_t dot(__LAPACK_int const N,
                complex64_t const*__nonnull const x, __LAPACK_int const incx,
                complex64_t const*__nonnull const y, __LAPACK_int const incy) {
    __LAPACK_float_complex result = 0;
    cdotu_(&result, &N, (const __LAPACK_float_complex *)x, &incx, (const __LAPACK_float_complex *)y, &incy);
    return (complex64_t){ .lapack = result };
}
__attribute__((always_inline, overloadable)) static inline
complex128_t dot(__LAPACK_int const N,
                 complex128_t const*__nonnull const x, __LAPACK_int const incx,
                 complex128_t const*__nonnull const y, __LAPACK_int const incy) {
    __LAPACK_double_complex result = 0;
    zdotu_(&result, &N, (const __LAPACK_double_complex *)x, &incx, (const __LAPACK_double_complex *)y, &incy);
    return (complex128_t){ .lapack = result };
}
// MARK: dotc
__attribute__((always_inline, overloadable)) static inline
complex64_t dotc(__LAPACK_int const N,
                 complex64_t const*__nonnull const x, __LAPACK_int const incx,
                 complex64_t const*__nonnull const y, __LAPACK_int const incy) {
    __LAPACK_float_complex result = 0;
    cdotc_(&result, &N, (const __LAPACK_float_complex *)x, &incx, (const __LAPACK_float_complex *)y, &incy);
    return (complex64_t){ .lapack = result };
}
__attribute__((always_inline, overloadable)) static inline
complex128_t dotc(__LAPACK_int const N,
                  complex128_t const*__nonnull const x, __LAPACK_int const incx,
                  complex128_t const*__nonnull const y, __LAPACK_int const incy) {
    __LAPACK_double_complex result = 0;
    zdotc_(&result, &N, (const __LAPACK_double_complex *)x, &incx, (const __LAPACK_double_complex *)y, &incy);
    return (complex128_t){ .lapack = result };
}
// MARK: 2-norm
__attribute__((always_inline, overloadable)) static inline
float32_t nrm2(__LAPACK_int const n,
               float32_t const*__nonnull const x, __LAPACK_int const incx) {
    return snrm2_(&n, x, &incx);
}
__attribute__((always_inline, overloadable)) static inline
float64_t nrm2(__LAPACK_int const n,
               float64_t const*__nonnull const x, __LAPACK_int const incx) {
    return dnrm2_(&n, x, &incx);
}
__attribute__((always_inline, overloadable)) static inline
float32_t nrm2(__LAPACK_int const n,
               complex64_t const*__nonnull const x, __LAPACK_int const incx) {
    return scnrm2_(&n, (const __LAPACK_float_complex *)x, &incx);
}
__attribute__((always_inline, overloadable)) static inline
float64_t nrm2(__LAPACK_int const n,
               complex128_t const*__nonnull const x, __LAPACK_int const incx) {
    return dznrm2_(&n, (const __LAPACK_double_complex *)x, &incx);
}
// MARK: 1-norm
__attribute__((always_inline, overloadable)) static inline
float32_t asum(__LAPACK_int const n,
               float32_t const*__nonnull const x, __LAPACK_int const incx) {
    return sasum_(&n, x, &incx);
}
__attribute__((always_inline, overloadable)) static inline
float64_t asum(__LAPACK_int const n,
               float64_t const*__nonnull const x, __LAPACK_int const incx) {
    return dasum_(&n, x, &incx);
}
__attribute__((always_inline, overloadable)) static inline
float32_t asum(__LAPACK_int const n,
               complex64_t const*__nonnull const x, __LAPACK_int const incx) {
    return scasum_(&n, (const __LAPACK_float_complex *)x, &incx);
}
__attribute__((always_inline, overloadable)) static inline
float64_t asum(__LAPACK_int const n,
               complex128_t const*__nonnull const x, __LAPACK_int const incx) {
    return dzasum_(&n, (const __LAPACK_double_complex *)x, &incx);
}
// MARK: ∞-norm
__attribute__((always_inline, overloadable)) static inline
__LAPACK_int iamax(__LAPACK_int const N,
                   float32_t const*__nonnull const x, __LAPACK_int const incx) {
    return isamax_(&N, x, &incx);
}
__attribute__((always_inline, overloadable)) static inline
__LAPACK_int iamax(__LAPACK_int const N,
                   float64_t const*__nonnull const x, __LAPACK_int const incx) {
    return idamax_(&N, x, &incx);
}
__attribute__((always_inline, overloadable)) static inline
__LAPACK_int iamax(__LAPACK_int const N,
                   complex64_t const*__nonnull const x, __LAPACK_int const incx) {
    return icamax_(&N, (const __LAPACK_float_complex *)x, &incx);
}
__attribute__((always_inline, overloadable)) static inline
__LAPACK_int iamax(__LAPACK_int const N,
                   complex128_t const*__nonnull const x, __LAPACK_int const incx) {
    return izamax_(&N, (const __LAPACK_double_complex *)x, &incx);
}
// MARK: sparse-dense gather dot (unconjugated & conjugated)
__attribute__((always_inline, overloadable)) static inline
float32_t sparse_gather_dot(intptr_t const nz,
                            float32_t const*__nonnull const xm,
                            int64_t const*__nonnull const xi,
                            float32_t const*__nonnull const ym,
                            intptr_t const ys) {
    if (nz <= 0) return 0.0f;
    return sparse_inner_product_dense_float((sparse_dimension)nz, xm, (const sparse_index *)xi, ym, (sparse_stride)ys);
}
__attribute__((always_inline, overloadable)) static inline
float64_t sparse_gather_dot(intptr_t const nz,
                            float64_t const*__nonnull const xm,
                            int64_t const*__nonnull const xi,
                            float64_t const*__nonnull const ym,
                            intptr_t const ys) {
    if (nz <= 0) return 0.0;
    return sparse_inner_product_dense_double((sparse_dimension)nz, xm, (const sparse_index *)xi, ym, (sparse_stride)ys);
}
__attribute__((always_inline, overloadable)) static inline
complex64_t sparse_gather_dot(intptr_t const nz,
                              complex64_t const*__nonnull const xm,
                              int64_t const*__nonnull const xi,
                              complex64_t const*__nonnull const ym,
                              intptr_t const ys) {
    float64_t re = 0.0;
    float64_t im = 0.0;
    for (intptr_t k = 0; k < nz; ++k) {
        complex64_t const a = xm[k];
        complex64_t const b = ym[ys * (intptr_t)xi[k]];
        float64_t const ar = (float64_t)a.r, ai = (float64_t)a.i;
        float64_t const br = (float64_t)b.r, bi = (float64_t)b.i;
        re = fma(ar, br, fma(-ai, bi, re));
        im = fma(ar, bi, fma( ai, br, im));
    }
    return (complex64_t){ .r = (float32_t)re, .i = (float32_t)im };
}
__attribute__((always_inline, overloadable)) static inline
complex128_t sparse_gather_dot(intptr_t const nz,
                               complex128_t const*__nonnull const xm,
                               int64_t const*__nonnull const xi,
                               complex128_t const*__nonnull const ym,
                               intptr_t const ys) {
    float64_t re = 0.0;
    float64_t im = 0.0;
    for (intptr_t k = 0; k < nz; ++k) {
        complex128_t const a = xm[k];
        complex128_t const b = ym[ys * (intptr_t)xi[k]];
        re = fma(a.r, b.r, fma(-a.i, b.i, re));
        im = fma(a.r, b.i, fma( a.i, b.r, im));
    }
    return (complex128_t){ .r = re, .i = im };
}
__attribute__((always_inline, overloadable)) static inline
float32_t sparse_gather_dotc(intptr_t const nz,
                             float32_t const*__nonnull const xm,
                             int64_t const*__nonnull const xi,
                             float32_t const*__nonnull const ym,
                             intptr_t const ys) {
    return sparse_gather_dot(nz, xm, xi, ym, ys);
}
__attribute__((always_inline, overloadable)) static inline
float64_t sparse_gather_dotc(intptr_t const nz,
                             float64_t const*__nonnull const xm,
                             int64_t const*__nonnull const xi,
                             float64_t const*__nonnull const ym,
                             intptr_t const ys) {
    return sparse_gather_dot(nz, xm, xi, ym, ys);
}
__attribute__((always_inline, overloadable)) static inline
complex64_t sparse_gather_dotc(intptr_t const nz,
                               complex64_t const*__nonnull const xm,
                               int64_t const*__nonnull const xi,
                               complex64_t const*__nonnull const ym,
                               intptr_t const ys) {
    float64_t re = 0.0;
    float64_t im = 0.0;
    for (intptr_t k = 0; k < nz; ++k) {
        complex64_t const a = xm[k];
        complex64_t const b = ym[ys * (intptr_t)xi[k]];
        float64_t const ar = (float64_t)a.r, ai = (float64_t)a.i;
        float64_t const br = (float64_t)b.r, bi = (float64_t)b.i;
        re = fma(ar, br, fma( ai, bi, re));
        im = fma(ar, bi, fma(-ai, br, im));
    }
    return (complex64_t){ .r = (float32_t)re, .i = (float32_t)im };
}
__attribute__((always_inline, overloadable)) static inline
complex128_t sparse_gather_dotc(intptr_t const nz,
                                complex128_t const*__nonnull const xm,
                                int64_t const*__nonnull const xi,
                                complex128_t const*__nonnull const ym,
                                intptr_t const ys) {
    float64_t re = 0.0;
    float64_t im = 0.0;
    for (intptr_t k = 0; k < nz; ++k) {
        complex128_t const a = xm[k];
        complex128_t const b = ym[ys * (intptr_t)xi[k]];
        re = fma(a.r, b.r, fma( a.i, b.i, re));
        im = fma(a.r, b.i, fma(-a.i, b.r, im));
    }
    return (complex128_t){ .r = re, .i = im };
}
