//
//  lapack+eig.h
//  MUSE
//
//  Created by Kota on 6/18/26.
//
#include"module.h"
// MARK: GEEV
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const geev(__LAPACK_int const n,
                        float32_t*__nullable const A, __LAPACK_int const ldA,
                        float32_t*__nullable const r,
                        float32_t*__nullable const i,
                        float32_t*__nullable const vl, __LAPACK_int const ldvl,
                        float32_t*__nullable const vr, __LAPACK_int const ldvr,
                        float32_t*__nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    static char const job[] = "VN";
    __LAPACK_int info;
    float32_t size;
    sgeev_(job + !vl, job + !vr,
           &n,
           A, &ldA,
           r, i,
           vl, &ldvl,
           vr, &ldvr,
           work ? work : &size, work ? &lwork : &query,
           &info);
    return info ? info : work ? info : size;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const geev(__LAPACK_int const n,
                        float64_t*__nullable const A, __LAPACK_int const ldA,
                        float64_t*__nullable const r,
                        float64_t*__nullable const i,
                        float64_t*__nullable const vl, __LAPACK_int const ldvl,
                        float64_t*__nullable const vr, __LAPACK_int const ldvr,
                        float64_t*__nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    static char const job[] = "VN";
    __LAPACK_int info;
    float64_t size;
    dgeev_(job + !vl, job + !vr,
           &n,
           A, &ldA,
           r, i,
           vl, &ldvl,
           vr, &ldvr,
           work ? work : &size, work ? &lwork : &query,
           &info);
    return info ? info : work ? info : size;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const geev(__LAPACK_int const n,
                        complex64_t*__nullable const A, __LAPACK_int const ldA,
                        complex64_t*__nullable const w,
                        complex64_t*__nullable const vl, __LAPACK_int const ldvl,
                        complex64_t*__nullable const vr, __LAPACK_int const ldvr,
                        complex64_t*__nullable const work, __LAPACK_int const lwork,
                        float32_t*__nonnull const rwork /* require 2N elements space */) {
    static __LAPACK_int const query = -1;
    static char const job[] = "VN";
    __LAPACK_int info;
    __complex float size;
    cgeev_(job + !vl, job + !vr,
           &n,
           A, &ldA,
           w,
           vl, &ldvl,
           vr, &ldvr,
           work ? work : &size, work ? &lwork : &query, rwork,
           &info);
    return info ? info : work ? info : __real(size);
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const geev(__LAPACK_int const n,
                        complex128_t*__nullable const A, __LAPACK_int const ldA,
                        complex128_t*__nullable const w,
                        complex128_t*__nullable const vl, __LAPACK_int const ldvl,
                        complex128_t*__nullable const vr, __LAPACK_int const ldvr,
                        complex128_t*__nullable const work, __LAPACK_int const lwork,
                        float64_t*__nonnull const rwork /* require 2N elements space */) {
    static __LAPACK_int const query = -1;
    static char const job[] = "VN";
    __LAPACK_int info;
    __complex double size;
    zgeev_(job + !vl, job + !vr,
           &n,
           A, &ldA,
           w,
           vl, &ldvl,
           vr, &ldvr,
           work ? work : &size, work ? &lwork : &query, rwork,
           &info);
    return info ? info : work ? info : __real(size);
}
// MARK: SYEV
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const syev(__LAPACK_int const n,
                        float32_t*__nullable const A, __LAPACK_int const ldA, uplo_t const uploA, bool const eigvA,
                        float32_t*__nullable const w,
                        float32_t*__nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    static char const job[] = "VN";
    __LAPACK_int info;
    float32_t size;
    ssyev_(job + !eigvA, &uploA, &n,
           A, &ldA,
           w,
           work ? work : &size, work ? &lwork : &query,
           &info);
    return info ? info : work ? info : size;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const syev(__LAPACK_int const n,
                        float64_t*__nullable const A, __LAPACK_int const ldA, uplo_t const uploA, bool const eigvA,
                        float64_t*__nullable const w,
                        float64_t*__nullable const work, __LAPACK_int const lwork) {
    static __LAPACK_int const query = -1;
    static char const job[] = "VN";
    __LAPACK_int info;
    float64_t size;
    dsyev_(job + !eigvA, &uploA, &n,
           A, &ldA,
           w,
           work ? work : &size, work ? &lwork : &query,
           &info);
    return info ? info : work ? info : size;
}
// MARK: HEEV
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const heev(__LAPACK_int const n,
                        complex64_t*__nullable const A, __LAPACK_int const ldA, uplo_t const uploA, bool const eigvA,
                        float32_t*__nullable const w,
                        complex64_t*__nullable const work, __LAPACK_int const lwork,
                        float32_t*__nonnull const rwork /* require max(1, 3N-2) elements */) {
    static __LAPACK_int const query = -1;
    static char const job[] = "VN";
    __LAPACK_int info = 0;
    __complex float size = 0;
    cheev_(job + !eigvA, &uploA, &n,
           (__LAPACK_float_complex*)A, &ldA,
           w,
           work ? (__LAPACK_float_complex*)work : (__LAPACK_float_complex*)&size, work ? &lwork : &query,
           rwork,
           &info);
    return info ? info : work ? info : (__LAPACK_int)__real(size);
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const heev(__LAPACK_int const n,
                        complex128_t*__nullable const A, __LAPACK_int const ldA, uplo_t const uploA, bool const eigvA,
                        float64_t*__nullable const w,
                        complex128_t*__nullable const work, __LAPACK_int const lwork,
                        float64_t*__nonnull const rwork /* require max(1, 3N-2) elements */) {
    static __LAPACK_int const query = -1;
    static char const job[] = "VN";
    __LAPACK_int info = 0;
    __complex double size = 0;
    zheev_(job + !eigvA, &uploA, &n,
           (__LAPACK_double_complex*)A, &ldA,
           w,
           work ? (__LAPACK_double_complex*)work : (__LAPACK_double_complex*)&size, work ? &lwork : &query,
           rwork,
           &info);
    return info ? info : work ? info : (__LAPACK_int)__real(size);
}
// MARK: SYEVD
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const syevd(__LAPACK_int const n,
                         float32_t*__nullable const A, __LAPACK_int const ldA, uplo_t const uploA, bool const eigvA,
                         float32_t*__nullable const w,
                         float32_t*__nonnull const work, __LAPACK_int const lwork,
                         __LAPACK_int*__nonnull const iwork, __LAPACK_int const liwork) {
    static char const job[] = "VN";
    __LAPACK_int info = 0;
    ssyevd_(job + !eigvA, &uploA, &n, A, &ldA, w, work, &lwork, iwork, &liwork, &info);
    return info;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const syevd(__LAPACK_int const n,
                         float64_t*__nullable const A, __LAPACK_int const ldA, uplo_t const uploA, bool const eigvA,
                         float64_t*__nullable const w,
                         float64_t*__nonnull const work, __LAPACK_int const lwork,
                         __LAPACK_int*__nonnull const iwork, __LAPACK_int const liwork) {
    static char const job[] = "VN";
    __LAPACK_int info = 0;
    dsyevd_(job + !eigvA, &uploA, &n, A, &ldA, w, work, &lwork, iwork, &liwork, &info);
    return info;
}
// MARK: HEEVD
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const heevd(__LAPACK_int const n,
                         complex64_t*__nullable const A, __LAPACK_int const ldA, uplo_t const uploA, bool const eigvA,
                         float32_t*__nullable const w,
                         complex64_t*__nonnull const work, __LAPACK_int const lwork,
                         float32_t*__nonnull const rwork, __LAPACK_int const lrwork,
                         __LAPACK_int*__nonnull const iwork, __LAPACK_int const liwork) {
    static char const job[] = "VN";
    __LAPACK_int info = 0;
    cheevd_(job + !eigvA, &uploA, &n, (__LAPACK_float_complex*)A, &ldA, w,
            (__LAPACK_float_complex*)work, &lwork, rwork, &lrwork, iwork, &liwork, &info);
    return info;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const heevd(__LAPACK_int const n,
                         complex128_t*__nullable const A, __LAPACK_int const ldA, uplo_t const uploA, bool const eigvA,
                         float64_t*__nullable const w,
                         complex128_t*__nonnull const work, __LAPACK_int const lwork,
                         float64_t*__nonnull const rwork, __LAPACK_int const lrwork,
                         __LAPACK_int*__nonnull const iwork, __LAPACK_int const liwork) {
    static char const job[] = "VN";
    __LAPACK_int info = 0;
    zheevd_(job + !eigvA, &uploA, &n, (__LAPACK_double_complex*)A, &ldA, w,
            (__LAPACK_double_complex*)work, &lwork, rwork, &lrwork, iwork, &liwork, &info);
    return info;
}
// MARK: SBEVD / HBEVD
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const sbevd(__LAPACK_int const n, __LAPACK_int const kd,
                         float32_t*__nullable const AB, __LAPACK_int const ldAB, uplo_t const uploAB, bool const eigvZ,
                         float32_t*__nullable const w,
                         float32_t*__nullable const Z, __LAPACK_int const ldZ,
                         float32_t*__nonnull const work, __LAPACK_int const lwork,
                         __LAPACK_int*__nonnull const iwork, __LAPACK_int const liwork) {
    static char const job[] = "VN";
    __LAPACK_int info = 0;
    ssbevd_(job + !eigvZ, &uploAB, &n, &kd, AB, &ldAB, w, Z, &ldZ, work, &lwork, iwork, &liwork, &info);
    return info;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const sbevd(__LAPACK_int const n, __LAPACK_int const kd,
                         float64_t*__nullable const AB, __LAPACK_int const ldAB, uplo_t const uploAB, bool const eigvZ,
                         float64_t*__nullable const w,
                         float64_t*__nullable const Z, __LAPACK_int const ldZ,
                         float64_t*__nonnull const work, __LAPACK_int const lwork,
                         __LAPACK_int*__nonnull const iwork, __LAPACK_int const liwork) {
    static char const job[] = "VN";
    __LAPACK_int info = 0;
    dsbevd_(job + !eigvZ, &uploAB, &n, &kd, AB, &ldAB, w, Z, &ldZ, work, &lwork, iwork, &liwork, &info);
    return info;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const hbevd(__LAPACK_int const n, __LAPACK_int const kd,
                         complex64_t*__nullable const AB, __LAPACK_int const ldAB, uplo_t const uploAB, bool const eigvZ,
                         float32_t*__nullable const w,
                         complex64_t*__nullable const Z, __LAPACK_int const ldZ,
                         complex64_t*__nonnull const work, __LAPACK_int const lwork,
                         float32_t*__nonnull const rwork, __LAPACK_int const lrwork,
                         __LAPACK_int*__nonnull const iwork, __LAPACK_int const liwork) {
    static char const job[] = "VN";
    __LAPACK_int info = 0;
    chbevd_(job + !eigvZ, &uploAB, &n, &kd, (__LAPACK_float_complex*)AB, &ldAB, w,
            (__LAPACK_float_complex*)Z, &ldZ,
            (__LAPACK_float_complex*)work, &lwork, rwork, &lrwork, iwork, &liwork, &info);
    return info;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const hbevd(__LAPACK_int const n, __LAPACK_int const kd,
                         complex128_t*__nullable const AB, __LAPACK_int const ldAB, uplo_t const uploAB, bool const eigvZ,
                         float64_t*__nullable const w,
                         complex128_t*__nullable const Z, __LAPACK_int const ldZ,
                         complex128_t*__nonnull const work, __LAPACK_int const lwork,
                         float64_t*__nonnull const rwork, __LAPACK_int const lrwork,
                         __LAPACK_int*__nonnull const iwork, __LAPACK_int const liwork) {
    static char const job[] = "VN";
    __LAPACK_int info = 0;
    zhbevd_(job + !eigvZ, &uploAB, &n, &kd, (__LAPACK_double_complex*)AB, &ldAB, w,
            (__LAPACK_double_complex*)Z, &ldZ,
            (__LAPACK_double_complex*)work, &lwork, rwork, &lrwork, iwork, &liwork, &info);
    return info;
}
// MARK: STEV
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const stev(__LAPACK_int const n,
                        float32_t*__nonnull const d,
                        float32_t*__nullable const e,
                        float32_t*__nullable const z, __LAPACK_int const ldZ,
                        float32_t*__nullable const work /* require max(1, 2N-2) elements if z != NULL */) {
    static char const job[] = "VN";
    __LAPACK_int info = 0;
    sstev_(job + !z, &n, d, e, z, &ldZ, work, &info);
    return info;
}
__attribute__((always_inline, __overloadable__, warn_unused_result)) inline static
__LAPACK_int const stev(__LAPACK_int const n,
                        float64_t*__nonnull const d,
                        float64_t*__nullable const e,
                        float64_t*__nullable const z, __LAPACK_int const ldZ,
                        float64_t*__nullable const work /* require max(1, 2N-2) elements if z != NULL */) {
    static char const job[] = "VN";
    __LAPACK_int info = 0;
    dstev_(job + !z, &n, d, e, z, &ldZ, work, &info);
    return info;
}
