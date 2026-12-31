//
//  vforce+special.h
//  MUSE
//
//  C11 real special functions (erf, erfc, tgamma, lgamma, cylindrical Bessel J_n / Y_n / I_0)
//  and deterministic SplitMix64 + vForce Box–Muller PRNG block generators.
//
#include"module.h"
#include<math.h>
#include<stdint.h>

// MARK: Unary Special Function Loops

#define __AMX_UNARY_SPECIAL__(NAME, FN32, FN64) \
__attribute__((always_inline, overloadable)) static inline \
void NAME(float32_t const*__nonnull const a, intptr_t const ia, \
          float32_t      *__nonnull const b, intptr_t const ib, \
          intptr_t const n) { \
    if (n <= 0) return; \
    if (ia == 1 && ib == 1) { \
        for (intptr_t i = 0; i < n; ++i) b[i] = (float32_t)FN32(a[i]); \
    } else { \
        for (intptr_t i = 0; i < n; ++i) b[i * ib] = (float32_t)FN32(a[i * ia]); \
    } \
} \
__attribute__((always_inline, overloadable)) static inline \
void NAME(float64_t const*__nonnull const a, intptr_t const ia, \
          float64_t      *__nonnull const b, intptr_t const ib, \
          intptr_t const n) { \
    if (n <= 0) return; \
    if (ia == 1 && ib == 1) { \
        for (intptr_t i = 0; i < n; ++i) b[i] = FN64(a[i]); \
    } else { \
        for (intptr_t i = 0; i < n; ++i) b[i * ib] = FN64(a[i * ia]); \
    } \
}

__AMX_UNARY_SPECIAL__(vverf,    erff,    erf)
__AMX_UNARY_SPECIAL__(vverfc,   erfcf,   erfc)
__AMX_UNARY_SPECIAL__(vvtgamma, tgammaf, tgamma)
__AMX_UNARY_SPECIAL__(vvlgamma, lgammaf, lgamma)
__AMX_UNARY_SPECIAL__(vvj0,     j0,      j0)
__AMX_UNARY_SPECIAL__(vvj1,     j1,      j1)
__AMX_UNARY_SPECIAL__(vvy0,     y0,      y0)
__AMX_UNARY_SPECIAL__(vvy1,     y1,      y1)

#undef __AMX_UNARY_SPECIAL__

__attribute__((always_inline, overloadable)) static inline
void vvjn(intptr_t const order,
          float32_t const*__nonnull const a, intptr_t const ia,
          float32_t      *__nonnull const b, intptr_t const ib,
          intptr_t const n) {
    if (n <= 0) return;
    int const ord = (order > INT32_MAX) ? INT32_MAX : ((order < INT32_MIN) ? INT32_MIN : (int)order);
    if (ia == 1 && ib == 1) {
        for (intptr_t i = 0; i < n; ++i) b[i] = (float32_t)jn(ord, (double)a[i]);
    } else {
        for (intptr_t i = 0; i < n; ++i) b[i * ib] = (float32_t)jn(ord, (double)a[i * ia]);
    }
}

__attribute__((always_inline, overloadable)) static inline
void vvjn(intptr_t const order,
          float64_t const*__nonnull const a, intptr_t const ia,
          float64_t      *__nonnull const b, intptr_t const ib,
          intptr_t const n) {
    if (n <= 0) return;
    int const ord = (order > INT32_MAX) ? INT32_MAX : ((order < INT32_MIN) ? INT32_MIN : (int)order);
    if (ia == 1 && ib == 1) {
        for (intptr_t i = 0; i < n; ++i) b[i] = jn(ord, a[i]);
    } else {
        for (intptr_t i = 0; i < n; ++i) b[i * ib] = jn(ord, a[i * ia]);
    }
}

__attribute__((always_inline, overloadable)) static inline
void vvyn(intptr_t const order,
          float32_t const*__nonnull const a, intptr_t const ia,
          float32_t      *__nonnull const b, intptr_t const ib,
          intptr_t const n) {
    if (n <= 0) return;
    int const ord = (order > INT32_MAX) ? INT32_MAX : ((order < INT32_MIN) ? INT32_MIN : (int)order);
    if (ia == 1 && ib == 1) {
        for (intptr_t i = 0; i < n; ++i) b[i] = (float32_t)yn(ord, (double)a[i]);
    } else {
        for (intptr_t i = 0; i < n; ++i) b[i * ib] = (float32_t)yn(ord, (double)a[i * ia]);
    }
}

__attribute__((always_inline, overloadable)) static inline
void vvyn(intptr_t const order,
          float64_t const*__nonnull const a, intptr_t const ia,
          float64_t      *__nonnull const b, intptr_t const ib,
          intptr_t const n) {
    if (n <= 0) return;
    int const ord = (order > INT32_MAX) ? INT32_MAX : ((order < INT32_MIN) ? INT32_MIN : (int)order);
    if (ia == 1 && ib == 1) {
        for (intptr_t i = 0; i < n; ++i) b[i] = yn(ord, a[i]);
    } else {
        for (intptr_t i = 0; i < n; ++i) b[i * ib] = yn(ord, a[i * ia]);
    }
}

// MARK: Modified Bessel I_0(x) (Scalar & SIMD/Hankel Vector)

__attribute__((always_inline, overloadable)) static inline
float64_t bessel_i0(float64_t const x) {
    if (isnan(x)) return x;
    float64_t const ax = fabs(x);
    if (ax == 0.0) return 1.0;
    if (isinf(ax)) return INFINITY;

    if (ax <= 24.0) {
        float64_t const t = 0.25 * ax * ax;
        float64_t sum = 1.0;
        float64_t term = 1.0;
        float64_t k = 1.0;
        for (;;) {
            term *= t / (k * k);
            float64_t const next = sum + term;
            if (next == sum) break;
            sum = next;
            k += 1.0;
        }
        return sum;
    } else {
        float64_t const inv8x = 0.125 / ax;
        float64_t sum = 1.0;
        float64_t term = 1.0;
        for (int k = 1; k <= 32; ++k) {
            float64_t const odd = (float64_t)(2 * k - 1);
            float64_t const nextTerm = term * (odd * odd * inv8x / (float64_t)k);
            if (nextTerm > term) break;
            term = nextTerm;
            float64_t const nextSum = sum + term;
            if (nextSum == sum) break;
            sum = nextSum;
        }
        float64_t const scale = 1.0 / sqrt(2.0 * M_PI * ax);
        if (ax <= 700.0) {
            return exp(ax) * (scale * sum);
        } else {
            float64_t const halfExp = exp(0.5 * ax);
            return (halfExp * (scale * sum)) * halfExp;
        }
    }
}

__attribute__((always_inline, overloadable)) static inline
float32_t bessel_i0(float32_t const x) {
    return (float32_t)bessel_i0((float64_t)x);
}

__attribute__((always_inline, overloadable)) static inline
void vvbessel_i0(float32_t const*__nonnull const a, intptr_t const ia,
                 float32_t      *__nonnull const b, intptr_t const ib,
                 intptr_t const n) {
    if (n <= 0) return;
    intptr_t idx = 0;
    if (ia == 1 && ib == 1) {
        simd_float8 const quarter = 0.25f;
        simd_float8 const bound = 16.0f;
        while (idx + 8 <= n) {
            simd_float8 const vx = *(simd_packed_float8 const *)(a + idx);
            if (simd_all(simd_abs(vx) <= bound)) {
                simd_float8 const t = vx * vx * quarter;
                simd_float8 sum = 1.0f;
                simd_float8 term = 1.0f;
                for (int k = 1; k <= 23; ++k) {
                    simd_float8 const invK2 = 1.0f / (float32_t)(k * k);
                    term = term * t * invK2;
                    sum += term;
                }
                *(simd_packed_float8 *)(b + idx) = sum;
            } else {
                simd_float8 outVec = 0.0f;
                for (int lane = 0; lane < 8; ++lane) {
                    outVec[lane] = (float32_t)bessel_i0((float64_t)vx[lane]);
                }
                *(simd_packed_float8 *)(b + idx) = outVec;
            }
            idx += 8;
        }
    }
    while (idx < n) {
        b[idx * ib] = (float32_t)bessel_i0((float64_t)a[idx * ia]);
        ++idx;
    }
}

__attribute__((always_inline, overloadable)) static inline
void vvbessel_i0(float64_t const*__nonnull const a, intptr_t const ia,
                 float64_t      *__nonnull const b, intptr_t const ib,
                 intptr_t const n) {
    if (n <= 0) return;
    intptr_t idx = 0;
    if (ia == 1 && ib == 1) {
        simd_double4 const quarter = 0.25;
        simd_double4 const bound = 16.0;
        while (idx + 4 <= n) {
            simd_double4 const vx = *(simd_packed_double4 const *)(a + idx);
            if (simd_all(simd_abs(vx) <= bound)) {
                simd_double4 const t = vx * vx * quarter;
                simd_double4 sum = 1.0;
                simd_double4 term = 1.0;
                for (int k = 1; k <= 35; ++k) {
                    float64_t const kk = (float64_t)k * (float64_t)k;
                    simd_double4 const invK2 = 1.0 / kk;
                    term = term * t * invK2;
                    sum += term;
                }
                *(simd_packed_double4 *)(b + idx) = sum;
            } else {
                simd_double4 outVec = 0.0;
                for (int lane = 0; lane < 4; ++lane) {
                    outVec[lane] = bessel_i0(vx[lane]);
                }
                *(simd_packed_double4 *)(b + idx) = outVec;
            }
            idx += 4;
        }
    }
    while (idx < n) {
        b[idx * ib] = bessel_i0(a[idx * ia]);
        ++idx;
    }
}

// MARK: Deterministic SplitMix64 + vForce Box–Muller PRNG Block Generators

__attribute__((always_inline)) static inline
uint64_t __amx_splitmix64_next(uint64_t *__nonnull const state) {
    uint64_t z = (*state += 0x9E3779B97F4A7C15ULL);
    z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ULL;
    z = (z ^ (z >> 27)) * 0x94D049BB133111EBULL;
    return z ^ (z >> 31);
}

__attribute__((always_inline, overloadable)) static inline
void vPRNG_uniform01(uint64_t *__nonnull const state,
                     float32_t *__nonnull const result, intptr_t const inc,
                     intptr_t const length) {
    if (length <= 0) return;
    float32_t const scale = 0x1.0p-24f;
    uint64_t s = *state;
    if (inc == 1) {
        for (intptr_t i = 0; i < length; ++i) {
            uint64_t const bits = __amx_splitmix64_next(&s);
            result[i] = (float32_t)((uint32_t)(bits >> 40)) * scale;
        }
    } else {
        for (intptr_t i = 0; i < length; ++i) {
            uint64_t const bits = __amx_splitmix64_next(&s);
            result[i * inc] = (float32_t)((uint32_t)(bits >> 40)) * scale;
        }
    }
    *state = s;
}

__attribute__((always_inline, overloadable)) static inline
void vPRNG_uniform01(uint64_t *__nonnull const state,
                     float64_t *__nonnull const result, intptr_t const inc,
                     intptr_t const length) {
    if (length <= 0) return;
    float64_t const scale = 0x1.0p-53;
    uint64_t s = *state;
    if (inc == 1) {
        for (intptr_t i = 0; i < length; ++i) {
            uint64_t const bits = __amx_splitmix64_next(&s);
            result[i] = (float64_t)(bits >> 11) * scale;
        }
    } else {
        for (intptr_t i = 0; i < length; ++i) {
            uint64_t const bits = __amx_splitmix64_next(&s);
            result[i * inc] = (float64_t)(bits >> 11) * scale;
        }
    }
    *state = s;
}

__attribute__((always_inline, overloadable)) static inline
void vPRNG_normal01(uint64_t *__nonnull const state,
                    float32_t *__nonnull const result, intptr_t const inc,
                    intptr_t const length) {
    if (length <= 0) return;
    float32_t rBuf[256];
    float32_t thBuf[256];
    float32_t sinBuf[256];
    float32_t cosBuf[256];
    float32_t const uScale = 0x1.0p-24f;
    float32_t const thetaScale = (2.0f * (float32_t)M_PI) * 0x1.0p-24f;
    float32_t const negTwo = -2.0f;

    uint64_t s = *state;
    intptr_t written = 0;
    while (written < length) {
        intptr_t const rem = length - written;
        intptr_t const chunkSamples = (rem < 512) ? rem : 512;
        intptr_t const pairCount = (chunkSamples + 1) >> 1;
        int32_t const n32 = (int32_t)pairCount;

        for (intptr_t p = 0; p < pairCount; ++p) {
            uint64_t const b1 = __amx_splitmix64_next(&s);
            uint64_t const b2 = __amx_splitmix64_next(&s);
            rBuf[p] = ((float32_t)((uint32_t)(b1 >> 40)) + 0.5f) * uScale;
            thBuf[p] = (float32_t)((uint32_t)(b2 >> 40)) * thetaScale;
        }

        vvlogf(rBuf, rBuf, &n32);
        vDSP_vsmul(rBuf, 1, &negTwo, rBuf, 1, (vDSP_Length)pairCount);
        vvsqrtf(rBuf, rBuf, &n32);
        vvsincosf(sinBuf, cosBuf, thBuf, &n32);

        intptr_t const fullPairs = chunkSamples >> 1;
        if (inc == 1) {
            float32_t *dst = result + written;
            for (intptr_t p = 0; p < fullPairs; ++p) {
                float32_t const rad = rBuf[p];
                dst[2 * p] = rad * cosBuf[p];
                dst[2 * p + 1] = rad * sinBuf[p];
            }
            if ((chunkSamples & 1) != 0) {
                intptr_t const last = pairCount - 1;
                dst[chunkSamples - 1] = rBuf[last] * cosBuf[last];
            }
        } else {
            for (intptr_t p = 0; p < fullPairs; ++p) {
                float32_t const rad = rBuf[p];
                result[(written + 2 * p) * inc] = rad * cosBuf[p];
                result[(written + 2 * p + 1) * inc] = rad * sinBuf[p];
            }
            if ((chunkSamples & 1) != 0) {
                intptr_t const last = pairCount - 1;
                result[(written + chunkSamples - 1) * inc] = rBuf[last] * cosBuf[last];
            }
        }
        written += chunkSamples;
    }
    *state = s;
}

__attribute__((always_inline, overloadable)) static inline
void vPRNG_normal01(uint64_t *__nonnull const state,
                    float64_t *__nonnull const result, intptr_t const inc,
                    intptr_t const length) {
    if (length <= 0) return;
    float64_t rBuf[256];
    float64_t thBuf[256];
    float64_t sinBuf[256];
    float64_t cosBuf[256];
    float64_t const uScale = 0x1.0p-53;
    float64_t const thetaScale = (2.0 * M_PI) * 0x1.0p-53;
    float64_t const negTwo = -2.0;

    uint64_t s = *state;
    intptr_t written = 0;
    while (written < length) {
        intptr_t const rem = length - written;
        intptr_t const chunkSamples = (rem < 512) ? rem : 512;
        intptr_t const pairCount = (chunkSamples + 1) >> 1;
        int32_t const n32 = (int32_t)pairCount;

        for (intptr_t p = 0; p < pairCount; ++p) {
            uint64_t const b1 = __amx_splitmix64_next(&s);
            uint64_t const b2 = __amx_splitmix64_next(&s);
            rBuf[p] = ((float64_t)(b1 >> 11) + 0.5) * uScale;
            thBuf[p] = (float64_t)(b2 >> 11) * thetaScale;
        }

        vvlog(rBuf, rBuf, &n32);
        vDSP_vsmulD(rBuf, 1, &negTwo, rBuf, 1, (vDSP_Length)pairCount);
        vvsqrt(rBuf, rBuf, &n32);
        vvsincos(sinBuf, cosBuf, thBuf, &n32);

        intptr_t const fullPairs = chunkSamples >> 1;
        if (inc == 1) {
            float64_t *dst = result + written;
            for (intptr_t p = 0; p < fullPairs; ++p) {
                float64_t const rad = rBuf[p];
                dst[2 * p] = rad * cosBuf[p];
                dst[2 * p + 1] = rad * sinBuf[p];
            }
            if ((chunkSamples & 1) != 0) {
                intptr_t const last = pairCount - 1;
                dst[chunkSamples - 1] = rBuf[last] * cosBuf[last];
            }
        } else {
            for (intptr_t p = 0; p < fullPairs; ++p) {
                float64_t const rad = rBuf[p];
                result[(written + 2 * p) * inc] = rad * cosBuf[p];
                result[(written + 2 * p + 1) * inc] = rad * sinBuf[p];
            }
            if ((chunkSamples & 1) != 0) {
                intptr_t const last = pairCount - 1;
                result[(written + chunkSamples - 1) * inc] = rBuf[last] * cosBuf[last];
            }
        }
        written += chunkSamples;
    }
    *state = s;
}
