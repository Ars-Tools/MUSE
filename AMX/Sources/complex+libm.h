//
//  complex+libm.h
//  MUSE
//
//  Created by Kota on 8/18/26.
//
#include"complex+typedef.h"
#include<complex.h>
// MARK: conj
__attribute__((always_inline, overloadable)) inline static
complex64_t libcconj(complex64_t const x) {
    return (complex64_t const) {
        .scalar = conjf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libcconj(complex128_t const x) {
    return (complex128_t const) {
        .scalar = conj(x.scalar)
    };
}
// MARK: proj
__attribute__((always_inline, overloadable)) inline static
complex64_t libcproj(complex64_t const x) {
    return (complex64_t const) {
        .scalar = cprojf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libcproj(complex128_t const x) {
    return (complex128_t const) {
        .scalar = cproj(x.scalar)
    };
}
// MARK: exp
__attribute__((always_inline, overloadable)) inline static
complex64_t libcexp(complex64_t const x) {
    return (complex64_t const) {
        .scalar = cexpf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libcexp(complex128_t const x) {
    return (complex128_t const) {
        .scalar = cexp(x.scalar)
    };
}
// MARK: log
__attribute__((always_inline, overloadable)) inline static
complex64_t libclog(complex64_t const x) {
    return (complex64_t const) {
        .scalar = clogf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libclog(complex128_t const x) {
    return (complex128_t const) {
        .scalar = clog(x.scalar)
    };
}
// MARK: cos
__attribute__((always_inline, overloadable)) inline static
complex64_t libccos(complex64_t const x) {
    return (complex64_t const) {
        .scalar = ccosf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libccos(complex128_t const x) {
    return (complex128_t const) {
        .scalar = ccos(x.scalar)
    };
}
// MARK: sin
__attribute__((always_inline, overloadable)) inline static
complex64_t libcsin(complex64_t const x) {
    return (complex64_t const) {
        .scalar = csinf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libcsin(complex128_t const x) {
    return (complex128_t const) {
        .scalar = csin(x.scalar)
    };
}
// MARK: tan
__attribute__((always_inline, overloadable)) inline static
complex64_t libctan(complex64_t const x) {
    return (complex64_t const) {
        .scalar = ctanf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libctan(complex128_t const x) {
    return (complex128_t const) {
        .scalar = ctan(x.scalar)
    };
}
// MARK: cosh
__attribute__((always_inline, overloadable)) inline static
complex64_t libccosh(complex64_t const x) {
    return (complex64_t const) {
        .scalar = ccoshf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libccosh(complex128_t const x) {
    return (complex128_t const) {
        .scalar = ccosh(x.scalar)
    };
}
// MARK: sinh
__attribute__((always_inline, overloadable)) inline static
complex64_t libcsinh(complex64_t const x) {
    return (complex64_t const) {
        .scalar = csinhf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libcsinh(complex128_t const x) {
    return (complex128_t const) {
        .scalar = csinh(x.scalar)
    };
}
// MARK: tan
__attribute__((always_inline, overloadable)) inline static
complex64_t libctanh(complex64_t const x) {
    return (complex64_t const) {
        .scalar = ctanhf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libctanh(complex128_t const x) {
    return (complex128_t const) {
        .scalar = ctanh(x.scalar)
    };
}
// MARK: acos
__attribute__((always_inline, overloadable)) inline static
complex64_t libcacos(complex64_t const x) {
    return (complex64_t const) {
        .scalar = cacosf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libcacos(complex128_t const x) {
    return (complex128_t const) {
        .scalar = cacos(x.scalar)
    };
}
// MARK: sin
__attribute__((always_inline, overloadable)) inline static
complex64_t libcasin(complex64_t const x) {
    return (complex64_t const) {
        .scalar = casinf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libcasin(complex128_t const x) {
    return (complex128_t const) {
        .scalar = casin(x.scalar)
    };
}
// MARK: tan
__attribute__((always_inline, overloadable)) inline static
complex64_t libcatan(complex64_t const x) {
    return (complex64_t const) {
        .scalar = catanf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libcatan(complex128_t const x) {
    return (complex128_t const) {
        .scalar = catan(x.scalar)
    };
}
// MARK: cosh
__attribute__((always_inline, overloadable)) inline static
complex64_t libcacosh(complex64_t const x) {
    return (complex64_t const) {
        .scalar = cacoshf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libcacosh(complex128_t const x) {
    return (complex128_t const) {
        .scalar = cacosh(x.scalar)
    };
}
// MARK: sinh
__attribute__((always_inline, overloadable)) inline static
complex64_t libcasinh(complex64_t const x) {
    return (complex64_t const) {
        .scalar = casinhf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libcasinh(complex128_t const x) {
    return (complex128_t const) {
        .scalar = casinh(x.scalar)
    };
}
// MARK: tan
__attribute__((always_inline, overloadable)) inline static
complex64_t libcatanh(complex64_t const x) {
    return (complex64_t const) {
        .scalar = catanhf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libcatanh(complex128_t const x) {
    return (complex128_t const) {
        .scalar = catanh(x.scalar)
    };
}
// MARK: sqrt
__attribute__((always_inline, overloadable)) inline static
complex64_t libcsqrt(complex64_t const x) {
    return (complex64_t const) {
        .scalar = csqrtf(x.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libcsqrt(complex128_t const x) {
    return (complex128_t const) {
        .scalar = csqrt(x.scalar)
    };
}
// MARK: pow
__attribute__((always_inline, overloadable)) inline static
complex64_t libcpow(complex64_t const x,
                              complex64_t const y) {
    return (complex64_t const) {
        .scalar = cpowf(x.scalar, y.scalar)
    };
}
__attribute__((always_inline, overloadable)) inline static
complex128_t libcpow(complex128_t const x,
                               complex128_t const y) {
    return (complex128_t const) {
        .scalar = cpow(x.scalar, y.scalar)
    };
}
