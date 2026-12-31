//
//  lapack+qr.h
//  MUSE
//
//  Created by Kota on 8/29/26.
//
#include"module.h"
#ifndef __LAPACK__QR__H
#define __LAPACK__QR__H
typedef CF_ENUM(char) {
    seqr_job_t_E = 'E',
    seqr_job_t_S = 'S'
} seqr_job_t;
typedef CF_ENUM(char) {
    seqr_z_t_N = 'N',
    seqr_z_t_I = 'I',
    seqr_z_t_V = 'V'
} seqr_z_t;
// MARK: geqr
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int geqr(__LAPACK_int const m, __LAPACK_int const n,
                  float32_t * _Nullable const A, __LAPACK_int const ldA,
                  float32_t * _Nullable const t, __LAPACK_int const tsize,
                  float32_t * _Nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    __LAPACK_int info = 0;
    float32_t size = 0;
    sgeqr_(&m, &n,
           A, &ldA,
           t, &tsize,
           work ? work : &size, work ? &lwork : &query,
           &info);
    return info ? info : work ? info : (__LAPACK_int)size;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int geqr(__LAPACK_int const m, __LAPACK_int const n,
                  float64_t * _Nullable const A, __LAPACK_int const ldA,
                  float64_t * _Nullable const t, __LAPACK_int const tsize,
                  float64_t * _Nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    __LAPACK_int info = 0;
    float64_t size = 0;
    dgeqr_(&m, &n,
           A, &ldA,
           t, &tsize,
           work ? work : &size, work ? &lwork : &query,
           &info);
    return info ? info : work ? info : (__LAPACK_int)size;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int geqr(__LAPACK_int const m, __LAPACK_int const n,
                  complex64_t * _Nullable const A, __LAPACK_int const ldA,
                  complex64_t * _Nullable const t, __LAPACK_int const tsize,
                  complex64_t * _Nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    __LAPACK_int info = 0;
    float32_t size[2] = {0, 0};
    cgeqr_(&m, &n,
           (__LAPACK_float_complex *)A, &ldA,
           (__LAPACK_float_complex *)t, &tsize,
           work ? (__LAPACK_float_complex *)work : (__LAPACK_float_complex *)size, work ? &lwork : &query,
           &info);
    return info ? info : work ? info : (__LAPACK_int)size[0];
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int geqr(__LAPACK_int const m, __LAPACK_int const n,
                  complex128_t * _Nullable const A, __LAPACK_int const ldA,
                  complex128_t * _Nullable const t, __LAPACK_int const tsize,
                  complex128_t * _Nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    __LAPACK_int info = 0;
    float64_t size[2] = {0, 0};
    zgeqr_(&m, &n,
           (__LAPACK_double_complex *)A, &ldA,
           (__LAPACK_double_complex *)t, &tsize,
           work ? (__LAPACK_double_complex *)work : (__LAPACK_double_complex *)size, work ? &lwork : &query,
           &info);
    return info ? info : work ? info : (__LAPACK_int)size[0];
}
// MARK: hseqr
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int hseqr(seqr_job_t const job,
                   seqr_z_t const compz,
                   __LAPACK_int const n,
                   __LAPACK_int const ilo,
                   __LAPACK_int const ihi,
                   float32_t*__nullable const h, __LAPACK_int const ldh,
                   float32_t*__nullable const r,
                   float32_t*__nullable const i,
                   float32_t*__nullable const z, __LAPACK_int const ldz,
                   float32_t*__nullable const work, __LAPACK_int const lwork) {
    __LAPACK_int info = 0;
    float32_t size = 0;
    shseqr_((const char *)&job, (const char *)&compz,
            &n,
            &ilo, &ihi,
            h, &ldh,
            r, i,
            z, &ldz,
            work ? work : &size, work ? &lwork : (__LAPACK_int const[]) {-1},
            &info);
    return info ? info : work ? info : (__LAPACK_int)size;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int hseqr(seqr_job_t const job,
                   seqr_z_t const compz,
                   __LAPACK_int const n,
                   __LAPACK_int const ilo,
                   __LAPACK_int const ihi,
                   float64_t*__nullable const h, __LAPACK_int const ldh,
                   float64_t*__nullable const r,
                   float64_t*__nullable const i,
                   float64_t*__nullable const z, __LAPACK_int const ldz,
                   float64_t*__nullable const work, __LAPACK_int const lwork) {
    __LAPACK_int info = 0;
    float64_t size = 0;
    dhseqr_((const char *)&job, (const char *)&compz,
            &n,
            &ilo, &ihi,
            h, &ldh,
            r, i,
            z, &ldz,
            work ? work : &size, work ? &lwork : (__LAPACK_int const[]) {-1},
            &info);
    return info ? info : work ? info : (__LAPACK_int)size;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int hseqr(seqr_job_t const job,
                   seqr_z_t const compz,
                   __LAPACK_int const n,
                   __LAPACK_int const ilo,
                   __LAPACK_int const ihi,
                   complex64_t*__nullable const h, __LAPACK_int const ldh,
                   complex64_t*__nullable const v,
                   complex64_t*__nullable const z, __LAPACK_int const ldz,
                   complex64_t*__nullable const work, __LAPACK_int const lwork) {
    __LAPACK_int info = 0;
    float32_t size[2] = {0, 0};
    chseqr_((const char *)&job, (const char *)&compz,
            &n,
            &ilo, &ihi,
            (__LAPACK_float_complex *)h, &ldh,
            (__LAPACK_float_complex *)v,
            (__LAPACK_float_complex *)z, &ldz,
            work ? (__LAPACK_float_complex *)work : (__LAPACK_float_complex *)size, work ? &lwork : (__LAPACK_int const[]) {-1},
            &info);
    return info ? info : work ? info : (__LAPACK_int)size[0];
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int hseqr(seqr_job_t const job,
                   seqr_z_t const compz,
                   __LAPACK_int const n,
                   __LAPACK_int const ilo,
                   __LAPACK_int const ihi,
                   complex128_t*__nullable const h, __LAPACK_int const ldh,
                   complex128_t*__nullable const v,
                   complex128_t*__nullable const z, __LAPACK_int const ldz,
                   complex128_t*__nullable const work, __LAPACK_int const lwork) {
    __LAPACK_int info = 0;
    float64_t size[2] = {0, 0};
    zhseqr_((const char *)&job, (const char *)&compz,
            &n,
            &ilo, &ihi,
            (__LAPACK_double_complex *)h, &ldh,
            (__LAPACK_double_complex *)v,
            (__LAPACK_double_complex *)z, &ldz,
            work ? (__LAPACK_double_complex *)work : (__LAPACK_double_complex *)size, work ? &lwork : (__LAPACK_int const[]) {-1},
            &info);
    return info ? info : work ? info : (__LAPACK_int)size[0];
}
// MARK: GEQRF
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int geqrf(__LAPACK_int const m, __LAPACK_int const n,
                   float32_t * _Nullable const A, __LAPACK_int const ldA,
                   float32_t * _Nullable const tau,
                   float32_t * _Nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    __LAPACK_int info = 0;
    float32_t size = 0;
    sgeqrf_(&m, &n,
            A, &ldA,
            tau,
            work ? work : &size, work ? &lwork : &query, &info);
    return info ? info : work ? info : (__LAPACK_int)size;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int geqrf(__LAPACK_int const m, __LAPACK_int const n,
                   float64_t * _Nullable const A, __LAPACK_int const ldA,
                   float64_t * _Nullable const tau,
                   float64_t * _Nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    __LAPACK_int info = 0;
    float64_t size = 0;
    dgeqrf_(&m, &n,
            A, &ldA,
            tau,
            work ? work : &size, work ? &lwork : &query, &info);
    return info ? info : work ? info : (__LAPACK_int)size;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int geqrf(__LAPACK_int const m, __LAPACK_int const n,
                   complex64_t * _Nullable const A, __LAPACK_int const ldA,
                   complex64_t * _Nullable const tau,
                   complex64_t * _Nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    __LAPACK_int info = 0;
    float32_t size[2] = {0, 0};
    cgeqrf_(&m, &n,
            (__LAPACK_float_complex *)A, &ldA,
            (__LAPACK_float_complex *)tau,
            work ? (__LAPACK_float_complex *)work : (__LAPACK_float_complex *)size, work ? &lwork : &query, &info);
    return info ? info : work ? info : (__LAPACK_int)size[0];
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int geqrf(__LAPACK_int const m, __LAPACK_int const n,
                   complex128_t * _Nullable const A, __LAPACK_int const ldA,
                   complex128_t * _Nullable const tau,
                   complex128_t * _Nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    __LAPACK_int info = 0;
    float64_t size[2] = {0, 0};
    zgeqrf_(&m, &n,
            (__LAPACK_double_complex *)A, &ldA,
            (__LAPACK_double_complex *)tau,
            work ? (__LAPACK_double_complex *)work : (__LAPACK_double_complex *)size, work ? &lwork : &query, &info);
    return info ? info : work ? info : (__LAPACK_int)size[0];
}
// MARK: MQR
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int ormqr(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const k,
                   float32_t const*_Nullable const A, __LAPACK_int const ldA, op_t const opA, side_t const sideA,
                   float32_t const*_Nullable const tau,
                   float32_t      *_Nullable const C, __LAPACK_int const ldC,
                   float32_t      *_Nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    __LAPACK_int info = 0;
    float32_t size = 0;
    sormqr_((const char *)&sideA, (const char *)&opA,
            &m, &n, &k,
            (float32_t *)A, &ldA,
            tau,
            C, &ldC,
            work ? work : &size, work ? &lwork : &query, &info);
    return info ? info : work ? info : (__LAPACK_int)size;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int ormqr(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const k,
                   float64_t const*_Nullable const A, __LAPACK_int const ldA, op_t const opA, side_t const sideA,
                   float64_t const*_Nullable const tau,
                   float64_t      *_Nullable const C, __LAPACK_int const ldC,
                   float64_t      *_Nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    __LAPACK_int info = 0;
    float64_t size = 0;
    dormqr_((const char *)&sideA, (const char *)&opA,
            &m, &n, &k,
            (float64_t *)A, &ldA,
            tau,
            C, &ldC,
            work ? work : &size, work ? &lwork : &query, &info);
    return info ? info : work ? info : (__LAPACK_int)size;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int unmqr(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const k,
                   complex64_t const*_Nullable const A, __LAPACK_int const ldA, op_t const opA, side_t const sideA,
                   complex64_t const*_Nullable const tau,
                   complex64_t      *_Nullable const C, __LAPACK_int const ldC,
                   complex64_t      *_Nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    __LAPACK_int info = 0;
    float32_t size[2] = {0, 0};
    cunmqr_((const char *)&sideA, (const char *)&opA,
            &m, &n, &k,
            (__LAPACK_float_complex *)A, &ldA,
            (const __LAPACK_float_complex *)tau,
            (__LAPACK_float_complex *)C, &ldC,
            work ? (__LAPACK_float_complex *)work : (__LAPACK_float_complex *)size, work ? &lwork : &query, &info);
    return info ? info : work ? info : (__LAPACK_int)size[0];
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int unmqr(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const k,
                   complex128_t const*_Nullable const A, __LAPACK_int const ldA, op_t const opA, side_t const sideA,
                   complex128_t const*_Nullable const tau,
                   complex128_t      *_Nullable const C, __LAPACK_int const ldC,
                   complex128_t      *_Nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    __LAPACK_int info = 0;
    float64_t size[2] = {0, 0};
    zunmqr_((const char *)&sideA, (const char *)&opA,
            &m, &n, &k,
            (__LAPACK_double_complex *)A, &ldA,
            (const __LAPACK_double_complex *)tau,
            (__LAPACK_double_complex *)C, &ldC,
            work ? (__LAPACK_double_complex *)work : (__LAPACK_double_complex *)size, work ? &lwork : &query, &info);
    return info ? info : work ? info : (__LAPACK_int)size[0];
}
// MARK: LARF
__attribute__((always_inline, overloadable)) inline static
void larf(__LAPACK_int const m, __LAPACK_int const n,
          float32_t * _Nullable v, __LAPACK_int const incv, side_t const sidev,
          float32_t const tau,
          float32_t * _Nullable c, __LAPACK_int const ldc,
          float32_t * _Nullable work) {
    slarf_((const char *)&sidev,
           &m, &n,
           v, &incv,
           &tau,
           c, &ldc,
           work);
}
__attribute__((always_inline, overloadable)) inline static
void larf(__LAPACK_int const m, __LAPACK_int const n,
          float64_t * _Nullable v, __LAPACK_int const incv, side_t const sidev,
          float64_t const tau,
          float64_t * _Nullable c, __LAPACK_int const ldc,
          float64_t * _Nullable work) {
    dlarf_((const char *)&sidev,
           &m, &n,
           v, &incv,
           &tau,
           c, &ldc,
           work);
}
__attribute__((always_inline, overloadable)) inline static
void larf(__LAPACK_int const m, __LAPACK_int const n,
          complex64_t * _Nullable v, __LAPACK_int const incv, side_t const sidev,
          complex64_t const tau,
          complex64_t * _Nullable c, __LAPACK_int const ldc,
          complex64_t * _Nullable work) {
    clarf_((const char *)&sidev,
           &m, &n,
           (__LAPACK_float_complex *)v, &incv,
           (const __LAPACK_float_complex *)&tau,
           (__LAPACK_float_complex *)c, &ldc,
           (__LAPACK_float_complex *)work);
}
__attribute__((always_inline, overloadable)) inline static
void larf(__LAPACK_int const m, __LAPACK_int const n,
          complex128_t * _Nullable v, __LAPACK_int const incv, side_t const sidev,
          complex128_t const tau,
          complex128_t * _Nullable c, __LAPACK_int const ldc,
          complex128_t * _Nullable work) {
    zlarf_((const char *)&sidev,
           &m, &n,
           (__LAPACK_double_complex *)v, &incv,
           (const __LAPACK_double_complex *)&tau,
           (__LAPACK_double_complex *)c, &ldc,
           (__LAPACK_double_complex *)work);
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
simd_float2 larfg(__LAPACK_int const n,
                  float32_t alpha, float32_t tau,
                  float32_t * _Nullable const x, __LAPACK_int const incx) {
    slarfg_(&n, &alpha, x, &incx, &tau);
    return (simd_float2) { alpha, tau };
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
simd_double2 larfg(__LAPACK_int const n,
                   float64_t alpha, float64_t tau,
                   float64_t * _Nullable const x, __LAPACK_int const incx) {
    dlarfg_(&n, &alpha, x, &incx, &tau);
    return (simd_double2) { alpha, tau };
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
simd_float2x2 larfg(__LAPACK_int const n,
                    complex64_t alpha, complex64_t tau,
                    complex64_t * _Nullable const x, __LAPACK_int const incx) {
    clarfg_(&n, (__LAPACK_float_complex *)&alpha, (__LAPACK_float_complex *)x, &incx, (__LAPACK_float_complex *)&tau);
    return simd_matrix(alpha.vector, tau.vector);
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
simd_double2x2 larfg(__LAPACK_int const n,
                     complex128_t alpha, complex128_t tau,
                     complex128_t * _Nullable const x, __LAPACK_int const incx) {
    zlarfg_(&n, (__LAPACK_double_complex *)&alpha, (__LAPACK_double_complex *)x, &incx, (__LAPACK_double_complex *)&tau);
    return simd_matrix(alpha.vector, tau.vector);
}
#endif
