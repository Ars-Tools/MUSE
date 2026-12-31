//
//  simd+logic.h
//  MUSE
//
//  C11 <simd/simd.h> vectorized 0/1 comparison and logical mask operations
//  using unaligned-safe simd_packed_float8 / simd_packed_double4 loads & stores.
//
#include"module.h"

#define __AMX_CMP_VV_F32__(NAME, VEC_EXPR, SCALAR_EXPR) \
__attribute__((always_inline, overloadable)) static inline \
void NAME(float32_t const*__nonnull const lhs, intptr_t const incL, \
          float32_t const*__nonnull const rhs, intptr_t const incR, \
          float32_t      *__nonnull const out, intptr_t const incO, \
          intptr_t const length) { \
    if (length <= 0) return; \
    intptr_t idx = 0; \
    if (incL == 1 && incR == 1 && incO == 1) { \
        simd_float8 const zero = 0.0f; \
        simd_float8 const one = 1.0f; \
        while (idx + 8 <= length) { \
            simd_float8 const vl = *(simd_packed_float8 const *)(lhs + idx); \
            simd_float8 const vr = *(simd_packed_float8 const *)(rhs + idx); \
            *(simd_packed_float8 *)(out + idx) = simd_select(zero, one, (VEC_EXPR)); \
            idx += 8; \
        } \
    } \
    while (idx < length) { \
        float32_t const sl = lhs[idx * incL]; \
        float32_t const sr = rhs[idx * incR]; \
        out[idx * incO] = (SCALAR_EXPR) ? 1.0f : 0.0f; \
        ++idx; \
    } \
}

#define __AMX_CMP_VS_F32__(NAME, VEC_EXPR, SCALAR_EXPR) \
__attribute__((always_inline, overloadable)) static inline \
void NAME(float32_t const*__nonnull const lhs, intptr_t const incL, \
          float32_t const scalar, \
          float32_t      *__nonnull const out, intptr_t const incO, \
          intptr_t const length) { \
    if (length <= 0) return; \
    intptr_t idx = 0; \
    if (incL == 1 && incO == 1) { \
        simd_float8 const zero = 0.0f; \
        simd_float8 const one = 1.0f; \
        simd_float8 const vr = scalar; \
        while (idx + 8 <= length) { \
            simd_float8 const vl = *(simd_packed_float8 const *)(lhs + idx); \
            *(simd_packed_float8 *)(out + idx) = simd_select(zero, one, (VEC_EXPR)); \
            idx += 8; \
        } \
    } \
    float32_t const sr = scalar; \
    while (idx < length) { \
        float32_t const sl = lhs[idx * incL]; \
        out[idx * incO] = (SCALAR_EXPR) ? 1.0f : 0.0f; \
        ++idx; \
    } \
}

#define __AMX_CMP_VV_F64__(NAME, VEC_EXPR, SCALAR_EXPR) \
__attribute__((always_inline, overloadable)) static inline \
void NAME(float64_t const*__nonnull const lhs, intptr_t const incL, \
          float64_t const*__nonnull const rhs, intptr_t const incR, \
          float64_t      *__nonnull const out, intptr_t const incO, \
          intptr_t const length) { \
    if (length <= 0) return; \
    intptr_t idx = 0; \
    if (incL == 1 && incR == 1 && incO == 1) { \
        simd_double4 const zero = 0.0; \
        simd_double4 const one = 1.0; \
        while (idx + 4 <= length) { \
            simd_double4 const vl = *(simd_packed_double4 const *)(lhs + idx); \
            simd_double4 const vr = *(simd_packed_double4 const *)(rhs + idx); \
            *(simd_packed_double4 *)(out + idx) = simd_select(zero, one, (VEC_EXPR)); \
            idx += 4; \
        } \
    } \
    while (idx < length) { \
        float64_t const sl = lhs[idx * incL]; \
        float64_t const sr = rhs[idx * incR]; \
        out[idx * incO] = (SCALAR_EXPR) ? 1.0 : 0.0; \
        ++idx; \
    } \
}

#define __AMX_CMP_VS_F64__(NAME, VEC_EXPR, SCALAR_EXPR) \
__attribute__((always_inline, overloadable)) static inline \
void NAME(float64_t const*__nonnull const lhs, intptr_t const incL, \
          float64_t const scalar, \
          float64_t      *__nonnull const out, intptr_t const incO, \
          intptr_t const length) { \
    if (length <= 0) return; \
    intptr_t idx = 0; \
    if (incL == 1 && incO == 1) { \
        simd_double4 const zero = 0.0; \
        simd_double4 const one = 1.0; \
        simd_double4 const vr = scalar; \
        while (idx + 4 <= length) { \
            simd_double4 const vl = *(simd_packed_double4 const *)(lhs + idx); \
            *(simd_packed_double4 *)(out + idx) = simd_select(zero, one, (VEC_EXPR)); \
            idx += 4; \
        } \
    } \
    float64_t const sr = scalar; \
    while (idx < length) { \
        float64_t const sl = lhs[idx * incL]; \
        out[idx * incO] = (SCALAR_EXPR) ? 1.0 : 0.0; \
        ++idx; \
    } \
}

// MARK: Comparisons (VV & VS)

__AMX_CMP_VV_F32__(vSIMD_cmp_eq, (vl == vr), (sl == sr))
__AMX_CMP_VV_F64__(vSIMD_cmp_eq, (vl == vr), (sl == sr))
__AMX_CMP_VS_F32__(vSIMD_cmp_eq, (vl == vr), (sl == sr))
__AMX_CMP_VS_F64__(vSIMD_cmp_eq, (vl == vr), (sl == sr))

__AMX_CMP_VV_F32__(vSIMD_cmp_ne, ~(vl == vr), (sl != sr))
__AMX_CMP_VV_F64__(vSIMD_cmp_ne, ~(vl == vr), (sl != sr))
__AMX_CMP_VS_F32__(vSIMD_cmp_ne, ~(vl == vr), (sl != sr))
__AMX_CMP_VS_F64__(vSIMD_cmp_ne, ~(vl == vr), (sl != sr))

__AMX_CMP_VV_F32__(vSIMD_cmp_lt, (vl < vr), (sl < sr))
__AMX_CMP_VV_F64__(vSIMD_cmp_lt, (vl < vr), (sl < sr))
__AMX_CMP_VS_F32__(vSIMD_cmp_lt, (vl < vr), (sl < sr))
__AMX_CMP_VS_F64__(vSIMD_cmp_lt, (vl < vr), (sl < sr))

__AMX_CMP_VV_F32__(vSIMD_cmp_le, (vl <= vr), (sl <= sr))
__AMX_CMP_VV_F64__(vSIMD_cmp_le, (vl <= vr), (sl <= sr))
__AMX_CMP_VS_F32__(vSIMD_cmp_le, (vl <= vr), (sl <= sr))
__AMX_CMP_VS_F64__(vSIMD_cmp_le, (vl <= vr), (sl <= sr))

__AMX_CMP_VV_F32__(vSIMD_cmp_gt, (vl > vr), (sl > sr))
__AMX_CMP_VV_F64__(vSIMD_cmp_gt, (vl > vr), (sl > sr))
__AMX_CMP_VS_F32__(vSIMD_cmp_gt, (vl > vr), (sl > sr))
__AMX_CMP_VS_F64__(vSIMD_cmp_gt, (vl > vr), (sl > sr))

__AMX_CMP_VV_F32__(vSIMD_cmp_ge, (vl >= vr), (sl >= sr))
__AMX_CMP_VV_F64__(vSIMD_cmp_ge, (vl >= vr), (sl >= sr))
__AMX_CMP_VS_F32__(vSIMD_cmp_ge, (vl >= vr), (sl >= sr))
__AMX_CMP_VS_F64__(vSIMD_cmp_ge, (vl >= vr), (sl >= sr))

// MARK: Logical Mask Operations (treating != 0 as true)

__AMX_CMP_VV_F32__(vSIMD_and, (~(vl == zero) & ~(vr == zero)), ((sl != 0.0f) && (sr != 0.0f)))
__AMX_CMP_VV_F64__(vSIMD_and, (~(vl == zero) & ~(vr == zero)), ((sl != 0.0) && (sr != 0.0)))

__AMX_CMP_VV_F32__(vSIMD_or, (~(vl == zero) | ~(vr == zero)), ((sl != 0.0f) || (sr != 0.0f)))
__AMX_CMP_VV_F64__(vSIMD_or, (~(vl == zero) | ~(vr == zero)), ((sl != 0.0) || (sr != 0.0)))

__AMX_CMP_VV_F32__(vSIMD_xor, (~(vl == zero) ^ ~(vr == zero)), ((sl != 0.0f) != (sr != 0.0f)))
__AMX_CMP_VV_F64__(vSIMD_xor, (~(vl == zero) ^ ~(vr == zero)), ((sl != 0.0) != (sr != 0.0)))

__attribute__((always_inline, overloadable)) static inline
void vSIMD_not(float32_t const*__nonnull const x, intptr_t const incX,
               float32_t      *__nonnull const out, intptr_t const incO,
               intptr_t const length) {
    if (length <= 0) return;
    intptr_t idx = 0;
    if (incX == 1 && incO == 1) {
        simd_float8 const zero = 0.0f;
        simd_float8 const one = 1.0f;
        while (idx + 8 <= length) {
            simd_float8 const vx = *(simd_packed_float8 const *)(x + idx);
            *(simd_packed_float8 *)(out + idx) = simd_select(zero, one, vx == zero);
            idx += 8;
        }
    }
    while (idx < length) {
        out[idx * incO] = (x[idx * incX] == 0.0f) ? 1.0f : 0.0f;
        ++idx;
    }
}

__attribute__((always_inline, overloadable)) static inline
void vSIMD_not(float64_t const*__nonnull const x, intptr_t const incX,
               float64_t      *__nonnull const out, intptr_t const incO,
               intptr_t const length) {
    if (length <= 0) return;
    intptr_t idx = 0;
    if (incX == 1 && incO == 1) {
        simd_double4 const zero = 0.0;
        simd_double4 const one = 1.0;
        while (idx + 4 <= length) {
            simd_double4 const vx = *(simd_packed_double4 const *)(x + idx);
            *(simd_packed_double4 *)(out + idx) = simd_select(zero, one, vx == zero);
            idx += 4;
        }
    }
    while (idx < length) {
        out[idx * incO] = (x[idx * incX] == 0.0) ? 1.0 : 0.0;
        ++idx;
    }
}

#undef __AMX_CMP_VV_F32__
#undef __AMX_CMP_VS_F32__
#undef __AMX_CMP_VV_F64__
#undef __AMX_CMP_VS_F64__
