//
//  mkl+arithmetic.h
//  MUSE
//
//  Created by Kota on 6/19/26.
//
#include"module.h"
// MARK: neg
__attribute__((always_inline, overloadable)) static inline
void vDSP_neg(float32_t const*__nonnull const x, intptr_t const incx,
              float32_t      *__nonnull const y, intptr_t const incy,
              intptr_t const length) {
    vDSP_vneg(x, incx, y, incy, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_neg(float64_t const*__nonnull const x, intptr_t const incx,
              float64_t      *__nonnull const y, intptr_t const incy,
              intptr_t const length) {
    vDSP_vnegD(x, incx, y, incy, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_neg(complex64_t const*__nonnull const x, intptr_t const incx,
              complex64_t      *__nonnull const y, intptr_t const incy,
              intptr_t const length) {
    vDSP_zvneg(&(DSPSplitComplex const) {
        .realp = (float32_t *)&x->r,
        .imagp = (float32_t *)&x->i
    }, 2 * incx, &(DSPSplitComplex const) {
        .realp = (float32_t *)&y->r,
        .imagp = (float32_t *)&y->i
    }, 2 * incy, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_neg(complex128_t const*__nonnull const x, intptr_t const incx,
              complex128_t      *__nonnull const y, intptr_t const incy,
              intptr_t const length) {
    vDSP_zvnegD(&(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&x->r,
        .imagp = (float64_t *)&x->i
    }, 2 * incx, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&y->r,
        .imagp = (float64_t *)&y->i
    }, 2 * incy, (vDSP_Length)length);
}
// MARK: add - vv
__attribute__((always_inline, overloadable)) static inline
void vDSP_add(float32_t const*__nonnull const x, intptr_t const incx,
              float32_t const*__nonnull const y, intptr_t const incy,
              float32_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vadd(x, incx, y, incy, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_add(float64_t const*__nonnull const x, intptr_t const incx,
              float64_t const*__nonnull const y, intptr_t const incy,
              float64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vaddD(x, incx, y, incy, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_add(complex64_t const*__nonnull const x, intptr_t const incx,
              complex64_t const*__nonnull const y, intptr_t const incy,
              complex64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_zvadd(&(DSPSplitComplex const) {
        .realp = (float32_t *)&x->r,
        .imagp = (float32_t *)&x->i,
    }, 2 * incx, &(DSPSplitComplex const) {
        .realp = (float32_t *)&y->r,
        .imagp = (float32_t *)&y->i,
    }, 2 * incy, &(DSPSplitComplex const) {
        .realp = (float32_t *)&z->r,
        .imagp = (float32_t *)&z->i,
    }, 2 * incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_add(complex128_t const*__nonnull const x, intptr_t const incx,
              complex128_t const*__nonnull const y, intptr_t const incy,
              complex128_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_zvaddD(&(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&x->r,
        .imagp = (float64_t *)&x->i,
    }, 2 * incx, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&y->r,
        .imagp = (float64_t *)&y->i,
    }, 2 * incy, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&z->r,
        .imagp = (float64_t *)&z->i,
    }, 2 * incz, (vDSP_Length)length);
}
// MARK: add - vs
__attribute__((always_inline, overloadable)) static inline
void vDSP_add(float32_t const*__nonnull const x, intptr_t const incx,
              float32_t const y,
              float32_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vsadd(x, incx, &y, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_add(float64_t const*__nonnull const x, intptr_t const incx,
              float64_t const y,
              float64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vsaddD(x, incx, &y, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_add(complex64_t const*__nonnull const x, intptr_t const incx,
              complex64_t const y,
              complex64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vsadd(&x->r, 2 * incx, &y.r, (float32_t *)&z->r, 2 * incz, (vDSP_Length)length);
    vDSP_vsadd(&x->i, 2 * incx, &y.i, (float32_t *)&z->i, 2 * incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_add(complex128_t const*__nonnull const x, intptr_t const incx,
              complex128_t const y,
              complex128_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vsaddD(&x->r, 2 * incx, &y.r, (float64_t *)&z->r, 2 * incz, (vDSP_Length)length);
    vDSP_vsaddD(&x->i, 2 * incx, &y.i, (float64_t *)&z->i, 2 * incz, (vDSP_Length)length);
}
// MARK: sub
__attribute__((always_inline, overloadable)) static inline
void vDSP_sub(float32_t const*__nonnull const x, intptr_t const incx,
              float32_t const*__nonnull const y, intptr_t const incy,
              float32_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vsub(y, incy, x, incx, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_sub(float64_t const*__nonnull const x, intptr_t const incx,
              float64_t const*__nonnull const y, intptr_t const incy,
              float64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vsubD(y, incy, x, incx, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_sub(complex64_t const*__nonnull const x, intptr_t const incx,
              complex64_t const*__nonnull const y, intptr_t const incy,
              complex64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_zvsub(&(DSPSplitComplex const) {
        .realp = (float32_t *)&x->r,
        .imagp = (float32_t *)&x->i,
    }, 2 * incx, &(DSPSplitComplex const) {
        .realp = (float32_t *)&y->r,
        .imagp = (float32_t *)&y->i,
    }, 2 * incy, &(DSPSplitComplex const) {
        .realp = (float32_t *)&z->r,
        .imagp = (float32_t *)&z->i,
    }, 2 * incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_sub(complex128_t const*__nonnull const x, intptr_t const incx,
              complex128_t const*__nonnull const y, intptr_t const incy,
              complex128_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_zvsubD(&(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&x->r,
        .imagp = (float64_t *)&x->i,
    }, 2 * incx, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&y->r,
        .imagp = (float64_t *)&y->i,
    }, 2 * incy, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&z->r,
        .imagp = (float64_t *)&z->i,
    }, 2 * incz, (vDSP_Length)length);
}
// MARK: sub - vs
__attribute__((always_inline, overloadable)) static inline
void vDSP_sub(float32_t const*__nonnull const x, intptr_t const incx,
              float32_t const y,
              float32_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vsadd(x, incx, (float32_t const[]){-y}, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_sub(float64_t const*__nonnull const x, intptr_t const incx,
              float64_t const y,
              float64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vsaddD(x, incx, (float64_t const[]){-y}, z, incz, (vDSP_Length)length);
}
// MARK: sub - sv
__attribute__((always_inline, overloadable)) static inline
void vDSP_sub(float32_t const x,
              float32_t const*__nonnull const y, intptr_t const incy,
              float32_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vsmsa(y, incy, (float32_t const[]){-1}, (float32_t const[]){x}, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_sub(float64_t const x,
              float64_t const*__nonnull const y, intptr_t const incy,
              float64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vsmsaD(y, incy, (float64_t const[]){-1}, (float64_t const[]){x}, z, incz, (vDSP_Length)length);
}
// MARK: addsub
__attribute__((always_inline, overloadable)) static inline
void vDSP_addsub(float32_t const*__nonnull const x, intptr_t const incx,
                 float32_t const*__nonnull const y, intptr_t const incy,
                 float32_t      *__nonnull const a, intptr_t const inca,
                 float32_t      *__nonnull const s, intptr_t const incs,
                 intptr_t const length) {
    vDSP_vaddsub(y, incy, x, incx, a, inca, s, incs, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_addsub(float64_t const*__nonnull const x, intptr_t const incx,
                 float64_t const*__nonnull const y, intptr_t const incy,
                 float64_t      *__nonnull const a, intptr_t const inca,
                 float64_t      *__nonnull const s, intptr_t const incs,
                 intptr_t const length) {
    vDSP_vaddsubD(y, incy, x, incx, a, inca, s, incs, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_addsub(complex64_t const*__nonnull const x, intptr_t const incx,
                 complex64_t const*__nonnull const y, intptr_t const incy,
                 complex64_t      *__nonnull const a, intptr_t const inca,
                 complex64_t      *__nonnull const s, intptr_t const incs,
                 intptr_t const length) {
    vDSP_vaddsub(&y->r, 2 * incy, &x->r, 2 * incx, (float32_t *)&a->r, 2 * inca, (float32_t *)&s->r, 2 * incs, (vDSP_Length)length);
    vDSP_vaddsub(&y->i, 2 * incy, &x->i, 2 * incx, (float32_t *)&a->i, 2 * inca, (float32_t *)&s->i, 2 * incs, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_addsub(complex128_t const*__nonnull const x, intptr_t const incx,
                 complex128_t const*__nonnull const y, intptr_t const incy,
                 complex128_t      *__nonnull const a, intptr_t const inca,
                 complex128_t      *__nonnull const s, intptr_t const incs,
                 intptr_t const length) {
    vDSP_vaddsubD(&y->r, 2 * incy, &x->r, 2 * incx, (float64_t *)&a->r, 2 * inca, (float64_t *)&s->r, 2 * incs, (vDSP_Length)length);
    vDSP_vaddsubD(&y->i, 2 * incy, &x->i, 2 * incx, (float64_t *)&a->i, 2 * inca, (float64_t *)&s->i, 2 * incs, (vDSP_Length)length);
}
// MARK: mul - vv
__attribute__((always_inline, overloadable)) static inline
void vDSP_mul(float32_t const*__nonnull const x, intptr_t const incx,
              float32_t const*__nonnull const y, intptr_t const incy,
              float32_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vmul(x, incx, y, incy, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_mul(float64_t const*__nonnull const x, intptr_t const incx,
              float64_t const*__nonnull const y, intptr_t const incy,
              float64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vmulD(x, incx, y, incy, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_mul(__complex float const*__nonnull const x, intptr_t const incx,
              __complex float const*__nonnull const y, intptr_t const incy,
              __complex float      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_zvmul(&(DSPSplitComplex const) {
        .realp = (float32_t *)x,
        .imagp = (float32_t *)x + 1,
    }, 2 * incx, &(DSPSplitComplex const) {
        .realp = (float32_t *)y,
        .imagp = (float32_t *)y + 1,
    }, 2 * incy, &(DSPSplitComplex const) {
        .realp = (float32_t *)z,
        .imagp = (float32_t *)z + 1,
    }, 2 * incz, (vDSP_Length)length, 1);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_mul(__complex double const*__nonnull const x, intptr_t const incx,
              __complex double const*__nonnull const y, intptr_t const incy,
              __complex double      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_zvmulD(&(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)x,
        .imagp = (float64_t *)x + 1,
    }, 2 * incx, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)y,
        .imagp = (float64_t *)y + 1,
    }, 2 * incy, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)z,
        .imagp = (float64_t *)z + 1,
    }, 2 * incz, (vDSP_Length)length, 1);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_mul(complex64_t const*__nonnull const x, intptr_t const incx,
              complex64_t const*__nonnull const y, intptr_t const incy,
              complex64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_zvmul(&(DSPSplitComplex const) {
        .realp = (float32_t *)&x->r,
        .imagp = (float32_t *)&x->i,
    }, 2 * incx, &(DSPSplitComplex const) {
        .realp = (float32_t *)&y->r,
        .imagp = (float32_t *)&y->i,
    }, 2 * incy, &(DSPSplitComplex const) {
        .realp = (float32_t *)&z->r,
        .imagp = (float32_t *)&z->i,
    }, 2 * incz, (vDSP_Length)length, 1);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_mul(complex128_t const*__nonnull const x, intptr_t const incx,
              complex128_t const*__nonnull const y, intptr_t const incy,
              complex128_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_zvmulD(&(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&x->r,
        .imagp = (float64_t *)&x->i,
    }, 2 * incx, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&y->r,
        .imagp = (float64_t *)&y->i,
    }, 2 * incy, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&z->r,
        .imagp = (float64_t *)&z->i,
    }, 2 * incz, (vDSP_Length)length, 1);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_conjmul(__complex float const*__nonnull const x, intptr_t const incx,
                  __complex float const*__nonnull const y, intptr_t const incy,
                  __complex float      *__nonnull const z, intptr_t const incz,
                  intptr_t const length) {
    vDSP_zvmul(&(DSPSplitComplex const) {
        .realp = (float32_t *)x,
        .imagp = (float32_t *)x + 1,
    }, 2 * incx, &(DSPSplitComplex const) {
        .realp = (float32_t *)y,
        .imagp = (float32_t *)y + 1,
    }, 2 * incy, &(DSPSplitComplex const) {
        .realp = (float32_t *)z,
        .imagp = (float32_t *)z + 1,
    }, 2 * incz, (vDSP_Length)length, -1);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_conjmul(__complex double const*__nonnull const x, intptr_t const incx,
                  __complex double const*__nonnull const y, intptr_t const incy,
                  __complex double      *__nonnull const z, intptr_t const incz,
                  intptr_t const length) {
    vDSP_zvmulD(&(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)x,
        .imagp = (float64_t *)x + 1,
    }, 2 * incx, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)y,
        .imagp = (float64_t *)y + 1,
    }, 2 * incy, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)z,
        .imagp = (float64_t *)z + 1,
    }, 2 * incz, (vDSP_Length)length, -1);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_conjmul(complex64_t const*__nonnull const x, intptr_t const incx,
                  complex64_t const*__nonnull const y, intptr_t const incy,
                  complex64_t      *__nonnull const z, intptr_t const incz,
                  intptr_t const length) {
    vDSP_zvmul(&(DSPSplitComplex const) {
        .realp = (float32_t *)&x->r,
        .imagp = (float32_t *)&x->i,
    }, 2 * incx, &(DSPSplitComplex const) {
        .realp = (float32_t *)&y->r,
        .imagp = (float32_t *)&y->i,
    }, 2 * incy, &(DSPSplitComplex const) {
        .realp = (float32_t *)&z->r,
        .imagp = (float32_t *)&z->i,
    }, 2 * incz, (vDSP_Length)length, -1);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_conjmul(complex128_t const*__nonnull const x, intptr_t const incx,
                  complex128_t const*__nonnull const y, intptr_t const incy,
                  complex128_t      *__nonnull const z, intptr_t const incz,
                  intptr_t const length) {
    vDSP_zvmulD(&(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&x->r,
        .imagp = (float64_t *)&x->i,
    }, 2 * incx, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&y->r,
        .imagp = (float64_t *)&y->i,
    }, 2 * incy, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&z->r,
        .imagp = (float64_t *)&z->i,
    }, 2 * incz, (vDSP_Length)length, -1);
}
// MARK: mul - vs
__attribute__((always_inline, overloadable)) static inline
void vDSP_mul(float32_t const*__nonnull const x, intptr_t const incx,
              float32_t const y,
              float32_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vsmul(x, incx, &y, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_mul(float64_t const*__nonnull const x, intptr_t const incx,
              float64_t const y,
              float64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vsmulD(x, incx, &y, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_mul(__complex float const*__nonnull const x, intptr_t const incx,
              __complex float const y,
              __complex float      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    float32_t yr = __real(y), yi = __imag(y);
    vDSP_zvzsml(&(DSPSplitComplex const) {
        .realp = (float32_t *)x,
        .imagp = (float32_t *)x + 1,
    }, 2 * incx, &(DSPSplitComplex const) {
        .realp = &yr,
        .imagp = &yi,
    }, &(DSPSplitComplex const) {
        .realp = (float32_t *)z,
        .imagp = (float32_t *)z + 1,
    }, 2 * incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_mul(__complex double const*__nonnull const x, intptr_t const incx,
              __complex double const y,
              __complex double      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    float64_t yr = __real(y), yi = __imag(y);
    vDSP_zvzsmlD(&(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)x,
        .imagp = (float64_t *)x + 1,
    }, 2 * incx, &(DSPDoubleSplitComplex const) {
        .realp = &yr,
        .imagp = &yi,
    }, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)z,
        .imagp = (float64_t *)z + 1,
    }, 2 * incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_mul(complex64_t const*__nonnull const x, intptr_t const incx,
              complex64_t const y,
              complex64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_zvzsml(&(DSPSplitComplex const) {
        .realp = (float32_t *)&x->r,
        .imagp = (float32_t *)&x->i,
    }, 2 * incx, &(DSPSplitComplex const) {
        .realp = (float32_t *)&y.r,
        .imagp = (float32_t *)&y.i,
    }, &(DSPSplitComplex const) {
        .realp = (float32_t *)&z->r,
        .imagp = (float32_t *)&z->i,
    }, 2 * incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_mul(complex128_t const*__nonnull const x, intptr_t const incx,
              complex128_t const y,
              complex128_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_zvzsmlD(&(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&x->r,
        .imagp = (float64_t *)&x->i,
    }, 2 * incx, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&y.r,
        .imagp = (float64_t *)&y.i,
    }, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&z->r,
        .imagp = (float64_t *)&z->i,
    }, 2 * incz, (vDSP_Length)length);
}
// MARK: div - vv
__attribute__((always_inline, overloadable)) static inline
void vDSP_div(float32_t const*__nonnull const x, intptr_t const incx,
              float32_t const*__nonnull const y, intptr_t const incy,
              float32_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vdiv(y, incy, x, incx, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_div(float64_t const*__nonnull const x, intptr_t const incx,
              float64_t const*__nonnull const y, intptr_t const incy,
              float64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vdivD(y, incy, x, incx, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_div(complex64_t const*__nonnull const x, intptr_t const incx,
              complex64_t const*__nonnull const y, intptr_t const incy,
              complex64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_zvdiv(&(DSPSplitComplex const) {
        .realp = (float32_t *)&y->r,
        .imagp = (float32_t *)&y->i,
    }, 2 * incy, &(DSPSplitComplex const) {
        .realp = (float32_t *)&x->r,
        .imagp = (float32_t *)&x->i,
    }, 2 * incx, &(DSPSplitComplex const) {
        .realp = (float32_t *)&z->r,
        .imagp = (float32_t *)&z->i,
    }, 2 * incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_div(complex128_t const*__nonnull const x, intptr_t const incx,
              complex128_t const*__nonnull const y, intptr_t const incy,
              complex128_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_zvdivD(&(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&y->r,
        .imagp = (float64_t *)&y->i,
    }, 2 * incy, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&x->r,
        .imagp = (float64_t *)&x->i,
    }, 2 * incx, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&z->r,
        .imagp = (float64_t *)&z->i,
    }, 2 * incz, (vDSP_Length)length);
}
// MARK: div - vs
__attribute__((always_inline, overloadable)) static inline
void vDSP_div(float32_t const*__nonnull const x, intptr_t const incx,
              float32_t const y,
              float32_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vsdiv(x, incx, &y, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_div(float64_t const*__nonnull const x, intptr_t const incx,
              float64_t const y,
              float64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_vsdivD(x, incx, &y, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_div(complex64_t const*__nonnull const x, intptr_t const incx,
              complex64_t const y,
              complex64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    float32_t const s = fmaxf(fabsf(y.r), fabsf(y.i));
    if (s == 0.0f || !isfinite(s)) {
        if (isnan(y.r) || isnan(y.i)) {
            for (intptr_t k = 0; k < length; ++k) {
                float32_t *const zp = (float32_t *)&z[k * incz];
                zp[0] = NAN;
                zp[1] = NAN;
            }
        } else if (s == 0.0f) {
            for (intptr_t k = 0; k < length; ++k) {
                complex64_t const xk = x[k * incx];
                float32_t *const zp = (float32_t *)&z[k * incz];
                zp[0] = xk.r / y.r;
                zp[1] = xk.i / y.r;
            }
        } else {
            float32_t const uyr = isinf(y.r) ? copysignf(1.0f, y.r) : 0.0f;
            float32_t const uyi = isinf(y.i) ? copysignf(1.0f, y.i) : 0.0f;
            for (intptr_t k = 0; k < length; ++k) {
                complex64_t const xk = x[k * incx];
                float32_t *const zp = (float32_t *)&z[k * incz];
                zp[0] = 0.0f * (xk.r * uyr + xk.i * uyi);
                zp[1] = 0.0f * (xk.i * uyr - xk.r * uyi);
            }
        }
        return;
    }
    float32_t const yr = y.r / s;
    float32_t const yi = y.i / s;
    float32_t const denom = fmaf(yr, yr, yi * yi);
    complex64_t const scaled_conj = { .r = yr / denom, .i = -yi / denom };
    vDSP_mul(x, incx, scaled_conj, z, incz, length);
    vDSP_div(&z->r, 2 * incz, s, (float32_t *)&z->r, 2 * incz, length);
    vDSP_div(&z->i, 2 * incz, s, (float32_t *)&z->i, 2 * incz, length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_div(complex128_t const*__nonnull const x, intptr_t const incx,
              complex128_t const y,
              complex128_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    float64_t const s = fmax(fabs(y.r), fabs(y.i));
    if (s == 0.0 || !isfinite(s)) {
        if (isnan(y.r) || isnan(y.i)) {
            for (intptr_t k = 0; k < length; ++k) {
                float64_t *const zp = (float64_t *)&z[k * incz];
                zp[0] = NAN;
                zp[1] = NAN;
            }
        } else if (s == 0.0) {
            for (intptr_t k = 0; k < length; ++k) {
                complex128_t const xk = x[k * incx];
                float64_t *const zp = (float64_t *)&z[k * incz];
                zp[0] = xk.r / y.r;
                zp[1] = xk.i / y.r;
            }
        } else {
            float64_t const uyr = isinf(y.r) ? copysign(1.0, y.r) : 0.0;
            float64_t const uyi = isinf(y.i) ? copysign(1.0, y.i) : 0.0;
            for (intptr_t k = 0; k < length; ++k) {
                complex128_t const xk = x[k * incx];
                float64_t *const zp = (float64_t *)&z[k * incz];
                zp[0] = 0.0 * (xk.r * uyr + xk.i * uyi);
                zp[1] = 0.0 * (xk.i * uyr - xk.r * uyi);
            }
        }
        return;
    }
    float64_t const yr = y.r / s;
    float64_t const yi = y.i / s;
    float64_t const denom = fma(yr, yr, yi * yi);
    complex128_t const scaled_conj = { .r = yr / denom, .i = -yi / denom };
    vDSP_mul(x, incx, scaled_conj, z, incz, length);
    vDSP_div(&z->r, 2 * incz, s, (float64_t *)&z->r, 2 * incz, length);
    vDSP_div(&z->i, 2 * incz, s, (float64_t *)&z->i, 2 * incz, length);
}
// MARK: div - sv
__attribute__((always_inline, overloadable)) static inline
void vDSP_div(float32_t const x,
              float32_t const*__nonnull const y, intptr_t const incy,
              float32_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_svdiv((float32_t const[]){x}, y, incy, z, incz, (vDSP_Length)length);
}
__attribute__((always_inline, overloadable)) static inline
void vDSP_div(float64_t const x,
              float64_t const*__nonnull const y, intptr_t const incy,
              float64_t      *__nonnull const z, intptr_t const incz,
              intptr_t const length) {
    vDSP_svdivD((float64_t const[]){x}, y, incy, z, incz, (vDSP_Length)length);
}
// MARK: complex-related
// MARK: conj
__attribute__((always_inline, __overloadable__)) inline static
void vDSP_conj(complex64_t const*__nonnull const x, intptr_t const incx,
               complex64_t      *__nonnull const y, intptr_t const incy,
               intptr_t const length) {
    vDSP_zvconj(&(DSPSplitComplex const) {
        .realp = (float32_t *)&x->r,
        .imagp = (float32_t *)&x->i
    }, 2 * incx, &(DSPSplitComplex const) {
        .realp = (float32_t *)&y->r,
        .imagp = (float32_t *)&y->i
    }, 2 * incy, (vDSP_Length)length);
}
__attribute__((always_inline, __overloadable__)) inline static
void vDSP_conj(complex128_t const*__nonnull const x, intptr_t const incx,
               complex128_t      *__nonnull const y, intptr_t const incy,
               intptr_t const length) {
    vDSP_zvconjD(&(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&x->r,
        .imagp = (float64_t *)&x->i
    }, 2 * incx, &(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&y->r,
        .imagp = (float64_t *)&y->i
    }, 2 * incy, (vDSP_Length)length);
}
// MARK: phas
__attribute__((always_inline, __overloadable__)) inline static
void vDSP_phas(complex64_t const*__nonnull const z, intptr_t const incc,
               float32_t      *__nonnull const p, intptr_t const incp,
               intptr_t const length) {
    vDSP_zvphas(&(DSPSplitComplex const) {
        .realp = (float32_t *)&z->r,
        .imagp = (float32_t *)&z->i
    }, 2 * incc, p, incp, (vDSP_Length)length);
}
__attribute__((always_inline, __overloadable__)) inline static
void vDSP_phas(complex128_t const*__nonnull const z, intptr_t const incc,
               float64_t      *__nonnull const p, intptr_t const incp,
               intptr_t const length) {
    vDSP_zvphasD(&(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)&z->r,
        .imagp = (float64_t *)&z->i
    }, 2 * incc, p, incp, (vDSP_Length)length);
}
// MARK: ctoz
__attribute__((always_inline, __overloadable__)) inline static
void vDSP_ctoz(complex64_t const*__nonnull const z, intptr_t const incc,
               float32_t        *__nonnull const r,
               float32_t        *__nonnull const i,
               intptr_t const incz,
               intptr_t const length) {
    vDSP_ctoz(&z->DSPComplex, 2 * incc, &(DSPSplitComplex const) {
        .realp = r,
        .imagp = i
    }, incz, (vDSP_Length)length);
}
__attribute__((always_inline, __overloadable__)) inline static
void vDSP_ctoz(complex128_t const*__nonnull const z, intptr_t const incc,
               float64_t         *__nonnull const r,
               float64_t         *__nonnull const i,
               intptr_t const incz,
               intptr_t const length) {
    vDSP_ctozD(&z->DSPComplex, 2 * incc, &(DSPDoubleSplitComplex const) {
        .realp = r,
        .imagp = i
    }, incz, (vDSP_Length)length);
}
// MARK: ztoc
__attribute__((always_inline, __overloadable__)) inline static
void vDSP_ztoc(float32_t const*__nonnull const r,
               float32_t const*__nonnull const i,
               intptr_t const incz,
               complex64_t      *__nonnull const z, intptr_t const incc,
               intptr_t const length) {
    vDSP_ztoc(&(DSPSplitComplex const) {
        .realp = (float32_t *)r,
        .imagp = (float32_t *)i
    }, incz, (DSPComplex *)z, 2 * incc, (vDSP_Length)length);
}
__attribute__((always_inline, __overloadable__)) inline static
void vDSP_ztoc(float64_t const*__nonnull const r,
               float64_t const*__nonnull const i,
               intptr_t const incz,
               complex128_t      *__nonnull const z, intptr_t const incc,
               intptr_t const length) {
    vDSP_ztocD(&(DSPDoubleSplitComplex const) {
        .realp = (float64_t *)r,
        .imagp = (float64_t *)i
    }, incz, (DSPDoubleComplex *)z, 2 * incc, (vDSP_Length)length);
}
// MARK: rect
__attribute__((always_inline, __overloadable__)) inline static
void vDSP_rect(complex64_t const*__nonnull const x, intptr_t const incx,
               complex64_t      *__nonnull const y, intptr_t const incy,
               intptr_t const length) {
    vDSP_rect((float32_t const*__nonnull const)x, 2 * incx,
              (float32_t      *__nonnull const)y, 2 * incy,
              (vDSP_Length)length);
}
__attribute__((always_inline, __overloadable__)) inline static
void vDSP_rect(complex128_t const*__nonnull const x, intptr_t const incx,
               complex128_t      *__nonnull const y, intptr_t const incy,
               intptr_t const length) {
    vDSP_rectD((float64_t const*__nonnull const)x, 2 * incx,
               (float64_t      *__nonnull const)y, 2 * incy,
               (vDSP_Length)length);
}
// MARK: polar
__attribute__((always_inline, __overloadable__)) inline static
void vDSP_polar(complex64_t const*__nonnull const x, intptr_t const incx,
                complex64_t      *__nonnull const y, intptr_t const incy,
                intptr_t const length) {
    vDSP_polar((float32_t const*__nonnull const)x, 2 * incx,
               (float32_t      *__nonnull const)y, 2 * incy,
               (vDSP_Length)length);
}
__attribute__((always_inline, __overloadable__)) inline static
void vDSP_polar(complex128_t const*__nonnull const x, intptr_t const incx,
                complex128_t      *__nonnull const y, intptr_t const incy,
                intptr_t const length) {
    vDSP_polarD((float64_t const*__nonnull const)x, 2 * incx,
                (float64_t      *__nonnull const)y, 2 * incy,
                (vDSP_Length)length);
}
