//
//  lapack+ls.h
//  MUSE
//
//  Created by Kota on 6/18/26.
//
#include"module.h"
// MARK: gels
__attribute__((always_inline, __overloadable__)) inline static
__LAPACK_int gels(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const nrhs,
                  float32_t      *__nullable const A, __LAPACK_int const ldA, op_t const opA,
                  float32_t      *__nullable const B, __LAPACK_int const ldB,
                  float32_t      *__nullable work, __LAPACK_int const lwork) {
    __LAPACK_int info = 0;
    float32_t size = 0;
    sgels_((const char *)&opA,
           &m, &n, &nrhs,
           A, &ldA,
           B, &ldB,
           work ? work : &size, work ? &lwork : (__LAPACK_int const[]) {-1},
           &info);
    return work ? info : info ? info : (__LAPACK_int)size;
}
__attribute__((always_inline, __overloadable__)) inline static
__LAPACK_int gels(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const nrhs,
                  float64_t      *__nullable const A, __LAPACK_int const ldA, op_t const opA,
                  float64_t      *__nullable const B, __LAPACK_int const ldB,
                  float64_t      *__nullable work, __LAPACK_int const lwork) {
    __LAPACK_int info = 0;
    float64_t size = 0;
    dgels_((const char *)&opA,
           &m, &n, &nrhs,
           A, &ldA,
           B, &ldB,
           work ? work : &size, work ? &lwork : (__LAPACK_int const[]) {-1},
           &info);
    return work ? info : info ? info : (__LAPACK_int)size;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int gels(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const nrhs,
                  complex64_t      *__nullable const A, __LAPACK_int const ldA, op_t const opA,
                  complex64_t      *__nullable const B, __LAPACK_int const ldB,
                  complex64_t      *__nullable work, __LAPACK_int const lwork) {
    __LAPACK_int info = 0;
    float32_t size[2] = {0, 0};
    cgels_((const char *)&opA,
           &m, &n, &nrhs,
           (__LAPACK_float_complex *)A, &ldA,
           (__LAPACK_float_complex *)B, &ldB,
           work ? (__LAPACK_float_complex *)work : (__LAPACK_float_complex *)size, work ? &lwork : (__LAPACK_int const[]) {-1},
           &info);
    return work ? info : info ? info : (__LAPACK_int)size[0];
}
__attribute__((always_inline, __overloadable__)) inline static
__LAPACK_int gels(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const nrhs,
                  complex128_t      *__nullable const A, __LAPACK_int const ldA, op_t const opA,
                  complex128_t      *__nullable const B, __LAPACK_int const ldB,
                  complex128_t      *__nullable work, __LAPACK_int const lwork) {
    __LAPACK_int info = 0;
    float64_t size[2] = {0, 0};
    zgels_((const char *)&opA,
           &m, &n, &nrhs,
           (__LAPACK_double_complex *)A, &ldA,
           (__LAPACK_double_complex *)B, &ldB,
           work ? (__LAPACK_double_complex *)work : (__LAPACK_double_complex *)size, work ? &lwork : (__LAPACK_int const[]) {-1},
           &info);
    return work ? info : info ? info : (__LAPACK_int)size[0];
}
// MARK: gglse
__attribute__((always_inline, __overloadable__)) inline static
__LAPACK_int gglse(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const p,
                   float      *_Nullable const A, __LAPACK_int const ldA,
                   float      *_Nullable const B, __LAPACK_int const ldB,
                   float      *_Nullable const c,
                   float      *_Nullable const d,
                   float      *_Nullable const x,
                   float      *_Nullable const work, __LAPACK_int const lwork) {
    __LAPACK_int info = 0;
    float size = 0;
    sgglse_(&m, &n, &p,
            A, &ldA,
            B, &ldB,
            c, d,
            x,
            work ? work : &size, work ? &lwork : (__LAPACK_int const[]) {-1},
            &info);
    return work ? info : info ? info : (__LAPACK_int)size;
}
__attribute__((always_inline, __overloadable__)) inline static
__LAPACK_int gglse(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const p,
                   double      *_Nullable const A, __LAPACK_int const ldA,
                   double      *_Nullable const B, __LAPACK_int const ldB,
                   double      *_Nullable const c,
                   double      *_Nullable const d,
                   double      *_Nullable const x,
                   double      *_Nullable const work, __LAPACK_int const lwork) {
    __LAPACK_int info = 0;
    double size = 0;
    dgglse_(&m, &n, &p,
            A, &ldA,
            B, &ldB,
            c, d,
            x,
            work ? work : &size, work ? &lwork : (__LAPACK_int const[]) {-1},
            &info);
    return work ? info : info ? info : (__LAPACK_int)size;
}
__attribute__((always_inline, __overloadable__)) inline static
__LAPACK_int gglse(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const p,
                   complex64_t      *_Nullable const A, __LAPACK_int const ldA,
                   complex64_t      *_Nullable const B, __LAPACK_int const ldB,
                   complex64_t      *_Nullable const c,
                   complex64_t      *_Nullable const d,
                   complex64_t      *_Nullable const x,
                   complex64_t      *_Nullable const work, __LAPACK_int const lwork) {
    __LAPACK_int info = 0;
    float32_t size[2] = {0, 0};
    cgglse_(&m, &n, &p,
            (__LAPACK_float_complex *)A, &ldA,
            (__LAPACK_float_complex *)B, &ldB,
            (__LAPACK_float_complex *)c, (__LAPACK_float_complex *)d,
            (__LAPACK_float_complex *)x,
            work ? (__LAPACK_float_complex *)work : (__LAPACK_float_complex *)size, work ? &lwork : (__LAPACK_int const[]) {-1},
            &info);
    return work ? info : info ? info : (__LAPACK_int)size[0];
}
__attribute__((always_inline, __overloadable__)) inline static
__LAPACK_int gglse(__LAPACK_int const m, __LAPACK_int const n, __LAPACK_int const p,
                   complex128_t      *_Nullable const A, __LAPACK_int const ldA,
                   complex128_t      *_Nullable const B, __LAPACK_int const ldB,
                   complex128_t      *_Nullable const c,
                   complex128_t      *_Nullable const d,
                   complex128_t      *_Nullable const x,
                   complex128_t      *_Nullable const work, __LAPACK_int const lwork) {
    __LAPACK_int info = 0;
    float64_t size[2] = {0, 0};
    zgglse_(&m, &n, &p,
            (__LAPACK_double_complex *)A, &ldA,
            (__LAPACK_double_complex *)B, &ldB,
            (__LAPACK_double_complex *)c, (__LAPACK_double_complex *)d,
            (__LAPACK_double_complex *)x,
            work ? (__LAPACK_double_complex *)work : (__LAPACK_double_complex *)size, work ? &lwork : (__LAPACK_int const[]) {-1},
            &info);
    return work ? info : info ? info : (__LAPACK_int)size[0];
}
