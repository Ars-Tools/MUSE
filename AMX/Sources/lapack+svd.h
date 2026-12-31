//
//  lapack+svd.h
//  MUSE
//
//  Created by Kota on 9/9/26.
//
#include"module.h"
#include<stdlib.h>
// MARK: gesvd
typedef CF_ENUM(char) {
    svd_job_t_A = 'A',
    svd_job_t_S = 'S',
    svd_job_t_O = 'O',
    svd_job_t_N = 'N',
} svd_job_t;
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int gesvd(__LAPACK_int const m, __LAPACK_int const n,
                   float32_t      *__nullable A, __LAPACK_int const ldA,
                   float32_t      *__nullable s,
                   float32_t      *__nullable U, __LAPACK_int const ldU,
                   float32_t      *__nullable V, __LAPACK_int const ldV,
                   float32_t      *__nullable work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    static char const jobuv[] = "SN";
    __LAPACK_int info = 0;
    float32_t size = 0;
    sgesvd_(jobuv + !U, jobuv + !V,
            &m, &n,
            A, &ldA,
            s,
            U, &ldU,
            V, &ldV,
            work ? work : &size, work ? &lwork : &query,
            &info);
    return work ? info : info ? info : (__LAPACK_int)size;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int gesvd(__LAPACK_int const m, __LAPACK_int const n,
                   float64_t      *__nullable A, __LAPACK_int const ldA,
                   float64_t      *__nullable s,
                   float64_t      *__nullable U, __LAPACK_int const ldU,
                   float64_t      *__nullable V, __LAPACK_int const ldV,
                   float64_t      *__nullable work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    static char const jobuv[] = "SN";
    __LAPACK_int info = 0;
    float64_t size = 0;
    dgesvd_(jobuv + !U, jobuv + !V,
            &m, &n,
            A, &ldA,
            s,
            U, &ldU,
            V, &ldV,
            work ? work : &size, work ? &lwork : &query,
            &info);
    return work ? info : info ? info : (__LAPACK_int)size;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int gesvd(__LAPACK_int const m, __LAPACK_int const n,
                   complex64_t    *__nullable A, __LAPACK_int const ldA,
                   float32_t      *__nullable s,
                   complex64_t    *__nullable U, __LAPACK_int const ldU,
                   complex64_t    *__nullable V, __LAPACK_int const ldV,
                   complex64_t    *__nullable work, __LAPACK_int const lwork,
                   float32_t      *__nullable const rwork /* 5 * min(m, n) */) {
    static __LAPACK_int const query = -1;
    static char const jobuv[] = "SN";
    __LAPACK_int info = 0;
    float32_t size[2] = {0, 0};
    __LAPACK_int const rwork_len = work ? MAX(1, 5 * MIN(m, n)) : 1;
    float32_t stack_rwork[320];
    float32_t *rw = rwork ? rwork : ((rwork_len <= 320) ? stack_rwork : (float32_t *)malloc((size_t)rwork_len * sizeof(float32_t)));
    cgesvd_(jobuv + !U, jobuv + !V,
            &m, &n,
            (__LAPACK_float_complex *)A, &ldA,
            s,
            (__LAPACK_float_complex *)U, &ldU,
            (__LAPACK_float_complex *)V, &ldV,
            work ? (__LAPACK_float_complex *)work : (__LAPACK_float_complex *)size, work ? &lwork : &query,
            rw,
            &info);
    if (!rwork && rw != stack_rwork) free(rw);
    return work ? info : info ? info : (__LAPACK_int)size[0];
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int gesvd(__LAPACK_int const m, __LAPACK_int const n,
                   complex128_t   *__nullable A, __LAPACK_int const ldA,
                   float64_t      *__nullable s,
                   complex128_t   *__nullable U, __LAPACK_int const ldU,
                   complex128_t   *__nullable V, __LAPACK_int const ldV,
                   complex128_t   *__nullable work, __LAPACK_int const lwork,
                   float64_t      *__nullable const rwork /* 5 * min(m, n) */) {
    static __LAPACK_int const query = -1;
    static char const jobuv[] = "SN";
    __LAPACK_int info = 0;
    float64_t size[2] = {0, 0};
    __LAPACK_int const rwork_len = work ? MAX(1, 5 * MIN(m, n)) : 1;
    float64_t stack_rwork[320];
    float64_t *rw = rwork ? rwork : ((rwork_len <= 320) ? stack_rwork : (float64_t *)malloc((size_t)rwork_len * sizeof(float64_t)));
    zgesvd_(jobuv + !U, jobuv + !V,
            &m, &n,
            (__LAPACK_double_complex *)A, &ldA,
            s,
            (__LAPACK_double_complex *)U, &ldU,
            (__LAPACK_double_complex *)V, &ldV,
            work ? (__LAPACK_double_complex *)work : (__LAPACK_double_complex *)size, work ? &lwork : &query,
            rw,
            &info);
    if (!rwork && rw != stack_rwork) free(rw);
    return work ? info : info ? info : (__LAPACK_int)size[0];
}
// MARK: gesvj
typedef CF_ENUM(char) {
    svj_joba_t_U = 'U', // upper
    svj_joba_t_L = 'L', // lower
    svj_joba_t_G = 'G'  // general
} svj_joba_t;
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int gesvj(__LAPACK_int const m, __LAPACK_int const n,
                   float32_t * _Nullable A, __LAPACK_int const ldA, svj_joba_t const jobA,
                   float32_t * _Nullable s,
                   __LAPACK_int const mv,
                   float32_t * _Nullable V, __LAPACK_int const ldV,
                   float32_t * _Nullable work, __LAPACK_int const lwork) {
    // Accelerate rejects LWORK=-1 for real GESVJ. Return its required size.
    if (!work) return MAX(6, m + n);
    static char const jobuv[] = "VN";
    __LAPACK_int info = 0;
    sgesvj_((const char *)&jobA, "N", jobuv + !V,
            &m, &n,
            A, &ldA,
            s,
            &mv,
            V, &ldV,
            work, &lwork, &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
__LAPACK_int gesvj(__LAPACK_int const m, __LAPACK_int const n,
                   float64_t * _Nullable A, __LAPACK_int const ldA, svj_joba_t const jobA,
                   float64_t * _Nullable s,
                   __LAPACK_int const mv,
                   float64_t * _Nullable V, __LAPACK_int const ldV,
                   float64_t * _Nullable work, __LAPACK_int const lwork) {
    // Accelerate rejects LWORK=-1 for real GESVJ. Return its required size.
    if (!work) return MAX(6, m + n);
    static char const jobuv[] = "VN";
    __LAPACK_int info = 0;
    dgesvj_((const char *)&jobA, "N", jobuv + !V,
            &m, &n,
            A, &ldA,
            s,
            &mv,
            V, &ldV,
            work, &lwork, &info);
    return info;
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
simd_long2 gesvj(__LAPACK_int const m, __LAPACK_int const n,
                 complex64_t * _Nullable A, __LAPACK_int const ldA, svj_joba_t const jobA,
                 float32_t   * _Nullable s,
                 __LAPACK_int const mv,
                 complex64_t * _Nullable V, __LAPACK_int const ldV,
                 complex64_t * _Nullable work, __LAPACK_int const lwork,
                 float32_t   * _Nullable rwork, __LAPACK_int const lrwork) {
    static __LAPACK_int const query = -1;
    static char const jobuv[] = "VN";
    __LAPACK_int info = 0;
    float32_t csize[2] = {0, 0};
    float32_t rsize = 0;
    cgesvj_((const char *)&jobA, "N", jobuv + !V,
            &m, &n,
            (__LAPACK_float_complex *)A, &ldA,
            s,
            &mv,
            (__LAPACK_float_complex *)V, &ldV,
            work ? (__LAPACK_float_complex *)work : (__LAPACK_float_complex *)csize, work ? &lwork : &query,
            rwork ? rwork : &rsize, rwork ? &lrwork : &query,
            &info);
    return (work && rwork)
        ? (simd_long2){ info, info }
        : (info ? (simd_long2){ info, info } : (simd_long2){ (__LAPACK_int)csize[0], (__LAPACK_int)rsize });
}
__attribute__((always_inline, overloadable, warn_unused_result)) inline static
simd_long2 gesvj(__LAPACK_int const m, __LAPACK_int const n,
                 complex128_t * _Nullable A, __LAPACK_int const ldA, svj_joba_t const jobA,
                 float64_t    * _Nullable s,
                 __LAPACK_int const mv,
                 complex128_t * _Nullable V, __LAPACK_int const ldV,
                 complex128_t * _Nullable work, __LAPACK_int const lwork,
                 float64_t    * _Nullable rwork, __LAPACK_int const lrwork) {
    static __LAPACK_int const query = -1;
    static char const jobuv[] = "VN";
    __LAPACK_int info = 0;
    float64_t zsize[2] = {0, 0};
    float64_t rsize = 0;
    zgesvj_((const char *)&jobA, "N", jobuv + !V,
            &m, &n,
            (__LAPACK_double_complex *)A, &ldA,
            s,
            &mv,
            (__LAPACK_double_complex *)V, &ldV,
            work ? (__LAPACK_double_complex *)work : (__LAPACK_double_complex *)zsize, work ? &lwork : &query,
            rwork ? rwork : &rsize, rwork ? &lrwork : &query,
            &info);
    return (work && rwork)
        ? (simd_long2){ info, info }
        : (info ? (simd_long2){ info, info } : (simd_long2){ (__LAPACK_int)zsize[0], (__LAPACK_int)rsize });
}
