//
//  BLAS+DOT+Instant.swift
//  MUSE
//
//  Created by Kota on 9/27/25.
//
import AltVec
import typealias Layout.MemoryStrategy
import func Layout.capacity
import func Layout.broadcast
import os.log

extension BLAS.DOT: InstantTensor where X: InstantTensor, Y: InstantTensor {
    public func evaluation(for strategy: MemoryStrategy) throws -> (Array<Int>, @Sendable () -> Array<Element>) {
        let xk = x.shape
        let yk = y.shape
        let (xs, xm) = try x.evaluation(for: .rowMajor)
        let (ys, ym) = try y.evaluation(for: .columnMajor)
        let ((m, n, k), lda, ldb, ldc, stride, offset) = order.contraction(x: (xk, xs),
                                                                           y: (yk, ys), order: width)
        let length = k.1
        // MARK: Inner dot
        switch (m, n, k.0, lda, ldb, ldc) {
        case(1, 1, let n, (0, let incx), (let incy, 0), _):
            return (stride, {
                withUnsafePointer(xm(), ym()) { x, y in
                        .init(arrayLiteral: length.reduce(0 as Element) {
                            $0 + Element.Inner(n: n,
                                               x: x.advanced(by: $1.x), inc: max(1, incx),
                                               y: y.advanced(by: $1.y), inc: max(1, incy))
                        })
                }
            })
        // MARK: Outer dot
        case (let m, let n, 1, (let incx, 0), (0, let incy), (1, let ldc)): // Col-Major
            let capacity = capacity(alloc: shape, stride: stride)
            return (stride, {
                withUnsafePointer(xm(), ym()) { x, y in
                        .init(unsafeUninitializedCapacity: capacity) {
                            let z = $0.baseAddress.unsafelyUnwrapped
                            for offset in offset {
                                let x = x.advanced(by: offset.x)
                                let y = y.advanced(by: offset.y)
                                let z = z.advanced(by: offset.z)
                                Element.Outer(m: m, n: n,
                                              α: 1,
                                              x: x, inc: max(1, incx),
                                              y: y, inc: max(1, incy),
                                              β: 0,
                                              a: z, ld: ldc)
                                for offset in length.dropFirst() {
                                    Element.Outer(m: m, n: n,
                                                  α: 1,
                                                  x: x.advanced(by: offset.x), inc: max(1, incx),
                                                  y: y.advanced(by: offset.y), inc: max(1, incy),
                                                  β: 1,
                                                  a: z, ld: ldc)
                                }
                            }
                            $1 = $0.count
                        }
                }
            })
        case (let m, let n, 1, (let incx, 0), (0, let incy), (let ldc, 1)): // Row-Major
            let capacity = capacity(alloc: shape, stride: stride)
            return (stride, {
                withUnsafePointer(xm(), ym()) { x, y in
                        .init(unsafeUninitializedCapacity: capacity) {
                            let z = $0.baseAddress.unsafelyUnwrapped
                            for offset in offset {
                                let x = x.advanced(by: offset.x)
                                let y = y.advanced(by: offset.y)
                                let z = z.advanced(by: offset.z)
                                Element.Outer(m: n, n: m,
                                              α: 1,
                                              x: y, inc: max(1, incy),
                                              y: x, inc: max(1, incx),
                                              β: 0,
                                              a: z, ld: ldc)
                                for offset in length.dropFirst() {
                                    Element.Outer(m: n, n: m,
                                                  α: 1,
                                                  x: y.advanced(by: offset.y), inc: max(1, incy),
                                                  y: x.advanced(by: offset.x), inc: max(1, incx),
                                                  β: 1,
                                                  a: z, ld: ldc)
                                }
                            }
                            $1 = $0.count
                        }
                }
            })
        // MARK: LHS GEMV routines
        case(let m, 1, let k, (1, let lda), (let incx, _), (let incy, _)): // Col-Major Col-Vector
            let capacity = capacity(alloc: shape, stride: stride)
            let lda = max(m, lda)
            return (stride, {
                withUnsafePointer(xm(), ym()) { x, y in
                        .init(unsafeUninitializedCapacity: capacity) {
                            let z = $0.baseAddress.unsafelyUnwrapped
                            for offset in offset {
                                let x = x.advanced(by: offset.x)
                                let y = y.advanced(by: offset.y)
                                let z = z.advanced(by: offset.z)
                                Element.GEMV(m: m, n: k,
                                             α: 1,
                                             a: x, ld: lda, op: .N,
                                             x: y, inc: max(1, incx),
                                             β: 0,
                                             y: z, inc: max(1, incy))
                                for offset in length.dropFirst() {
                                    Element.GEMV(m: m, n: k,
                                                 α: 1,
                                                 a: x.advanced(by: offset.x), ld: lda, op: .N,
                                                 x: y.advanced(by: offset.y), inc: max(1, incx),
                                                 β: 1,
                                                 y: z, inc: max(1, incy))
                                }
                            }
                            $1 = $0.count
                        }
                }
            })
        case(let m, 1, let k, (let lda, 1), (let incx, _), (let incy, _)): // Row-Major Col-Vector
            let capacity = capacity(alloc: shape, stride: stride)
            let lda = max(k, lda)
            return (stride, {
                withUnsafePointer(xm(), ym()) { x, y in
                        .init(unsafeUninitializedCapacity: capacity) {
                            let z = $0.baseAddress.unsafelyUnwrapped
                            for offset in offset {
                                let x = x.advanced(by: offset.x)
                                let y = y.advanced(by: offset.y)
                                let z = z.advanced(by: offset.z)
                                Element.GEMV(m: k, n: m,
                                             α: 1,
                                             a: x, ld: lda, op: .T,
                                             x: y, inc: max(1, incx),
                                             β: 0,
                                             y: z, inc: max(1, incy))
                                for offset in length.dropFirst() {
                                    Element.GEMV(m: k, n: m,
                                                 α: 1,
                                                 a: x.advanced(by: offset.x), ld: lda, op: .T,
                                                 x: y.advanced(by: offset.y), inc: max(1, incx),
                                                 β: 1,
                                                 y: z, inc: max(1, incy))
                                }
                            }
                            $1 = $0.count
                        }
                }
            })
        // MARK: RHS GEMV routines
        case(1, let n, let k, (_, let incx), (1, let ldb), (_, let incy)): // Row-Vector Col-Major
            let capacity = capacity(alloc: shape, stride: stride)
            let ldb = max(k, ldb)
            return (stride, {
                withUnsafePointer(xm(), ym()) { x, y in
                        .init(unsafeUninitializedCapacity: capacity) {
                            let z = $0.baseAddress.unsafelyUnwrapped
                            for offset in offset {
                                let x = x.advanced(by: offset.x)
                                let y = y.advanced(by: offset.y)
                                let z = z.advanced(by: offset.z)
                                Element.GEMV(m: k, n: n,
                                             α: 1,
                                             a: y, ld: ldb, op: .T,
                                             x: x, inc: max(1, incx),
                                             β: 0,
                                             y: z, inc: max(1, incy))
                                for offset in length.dropFirst() {
                                    Element.GEMV(m: k, n: n,
                                                 α: 1,
                                                 a: y.advanced(by: offset.y), ld: ldb, op: .T,
                                                 x: x.advanced(by: offset.x), inc: max(1, incx),
                                                 β: 1,
                                                 y: z, inc: max(1, incy))
                                }
                            }
                            $1 = $0.count
                        }
                }
            })
        case(1, let n, let k, (_, let incx), (let ldb, 1), (_, let incy)): // Row-Vector Row-Major
            let capacity = capacity(alloc: shape, stride: stride)
            let ldb = max(n, ldb)
            return (stride, {
                withUnsafePointer(xm(), ym()) { x, y in
                        .init(unsafeUninitializedCapacity: capacity) {
                            let z = $0.baseAddress.unsafelyUnwrapped
                            for offset in offset {
                                let x = x.advanced(by: offset.x)
                                let y = y.advanced(by: offset.y)
                                let z = z.advanced(by: offset.z)
                                Element.GEMV(m: n, n: k,
                                             α: 1,
                                             a: y, ld: ldb, op: .N,
                                             x: x, inc: max(1, incx),
                                             β: 0,
                                             y: z, inc: max(1, incy))
                                for offset in length.dropFirst() {
                                    Element.GEMV(m: n, n: k,
                                                 α: 1,
                                                 a: y.advanced(by: offset.y), ld: ldb, op: .N,
                                                 x: x.advanced(by: offset.x), inc: max(1, incx),
                                                 β: 1,
                                                 y: z, inc: max(1, incy))
                                }
                            }
                            $1 = $0.count
                        }
                }
            })
        // MARK: GEMM routines
        case (let m, let n, let k, (1, let lda), (1, let ldb), (1, let ldc)): // Col-Major, Col-Major, Col-Major
            let capacity = capacity(alloc: shape, stride: stride)
            return (stride, {
                withUnsafePointer(xm(), ym()) { x, y in
                        .init(unsafeUninitializedCapacity: capacity) {
                            let z = $0.baseAddress.unsafelyUnwrapped
                            for offset in offset {
                                let x = x.advanced(by: offset.x)
                                let y = y.advanced(by: offset.y)
                                let z = z.advanced(by: offset.z)
                                Element.GEMM(m: m, n: n, k: k,
                                             α: 1,
                                             a: x, ld: lda, op: .N,
                                             b: y, ld: ldb, op: .N,
                                             β: 0,
                                             c: z, ld: ldc)
                                for offset in length.dropFirst() {
                                    Element.GEMM(m: m, n: n, k: k,
                                                 α: 1,
                                                 a: x.advanced(by: offset.x), ld: lda, op: .N,
                                                 b: y.advanced(by: offset.y), ld: ldb, op: .N,
                                                 β: 1,
                                                 c: z, ld: ldc)
                                }
                            }
                            $1 = $0.count
                        }
                }
            })
        case (let m, let n, let k, (1, let lda), (let ldb, 1), (1, let ldc)): // Col-Major, Row-Major, Col-Major
            let capacity = capacity(alloc: shape, stride: stride)
            return (stride, {
                withUnsafePointer(xm(), ym()) { x, y in
                        .init(unsafeUninitializedCapacity: capacity) {
                            let z = $0.baseAddress.unsafelyUnwrapped
                            for offset in offset {
                                let x = x.advanced(by: offset.x)
                                let y = y.advanced(by: offset.y)
                                let z = z.advanced(by: offset.z)
                                Element.GEMM(m: m, n: n, k: k,
                                             α: 1,
                                             a: x, ld: lda, op: .N,
                                             b: y, ld: ldb, op: .T,
                                             β: 0,
                                             c: z, ld: ldc)
                                for offset in length.dropFirst() {
                                    Element.GEMM(m: m, n: n, k: k,
                                                 α: 1,
                                                 a: x.advanced(by: offset.x), ld: lda, op: .N,
                                                 b: y.advanced(by: offset.y), ld: ldb, op: .T,
                                                 β: 1,
                                                 c: z, ld: ldc)
                                }
                            }
                            $1 = $0.count
                        }
                }
            })
        case (let m, let n, let k, (let lda, 1), (1, let ldb), (1, let ldc)): // Row-Major, Col-Major, Col-Major
            let capacity = capacity(alloc: shape, stride: stride)
            return (stride, {
                withUnsafePointer(xm(), ym()) { x, y in
                        .init(unsafeUninitializedCapacity: capacity) {
                            let z = $0.baseAddress.unsafelyUnwrapped
                            for offset in offset {
                                let x = x.advanced(by: offset.x)
                                let y = y.advanced(by: offset.y)
                                let z = z.advanced(by: offset.z)
                                Element.GEMM(m: m, n: n, k: k,
                                             α: 1,
                                             a: x, ld: lda, op: .T,
                                             b: y, ld: ldb, op: .N,
                                             β: 0,
                                             c: z, ld: ldc)
                                for offset in length.dropFirst() {
                                    Element.GEMM(m: m, n: n, k: k,
                                                 α: 1,
                                                 a: x.advanced(by: offset.x), ld: lda, op: .T,
                                                 b: y.advanced(by: offset.y), ld: ldb, op: .N,
                                                 β: 1,
                                                 c: z, ld: ldc)
                                }
                            }
                            $1 = $0.count
                        }
                }
            })
        case (let m, let n, let k, (let lda, 1), (let ldb, 1), (1, let ldc)): // Row-Major, Row-Major, Col-Major
            let capacity = capacity(alloc: shape, stride: stride)
            return (stride, {
                withUnsafePointer(xm(), ym()) { x, y in
                        .init(unsafeUninitializedCapacity: capacity) {
                            let z = $0.baseAddress.unsafelyUnwrapped
                            for offset in offset {
                                let x = x.advanced(by: offset.x)
                                let y = y.advanced(by: offset.y)
                                let z = z.advanced(by: offset.z)
                                Element.GEMM(m: m, n: n, k: k,
                                             α: 1,
                                             a: x, ld: lda, op: .T,
                                             b: y, ld: ldb, op: .T,
                                             β: 0,
                                             c: z, ld: ldc)
                                for offset in length.dropFirst() {
                                    Element.GEMM(m: m, n: n, k: k,
                                                 α: 1,
                                                 a: x.advanced(by: offset.x), ld: lda, op: .T,
                                                 b: y.advanced(by: offset.y), ld: ldb, op: .T,
                                                 β: 1,
                                                 c: z, ld: ldc)
                                }
                            }
                            $1 = $0.count
                        }
                }
            })
        case (let m, let n, let k, (1, let lda), (1, let ldb), (let ldc, 1)): // Col-Major, Col-Major, Row-Major
            let capacity = capacity(alloc: shape, stride: stride)
            return (stride, {
                withUnsafePointer(xm(), ym()) { x, y in
                        .init(unsafeUninitializedCapacity: capacity) {
                            let z = $0.baseAddress.unsafelyUnwrapped
                            for offset in offset {
                                let x = x.advanced(by: offset.x)
                                let y = y.advanced(by: offset.y)
                                let z = z.advanced(by: offset.z)
                                Element.GEMM(m: n, n: m, k: k,
                                             α: 1,
                                             a: y, ld: ldb, op: .T,
                                             b: x, ld: lda, op: .T,
                                             β: 0,
                                             c: z, ld: ldc)
                                for offset in length.dropFirst() {
                                    Element.GEMM(m: n, n: m, k: k,
                                                 α: 1,
                                                 a: y.advanced(by: offset.y), ld: ldb, op: .T,
                                                 b: x.advanced(by: offset.x), ld: lda, op: .T,
                                                 β: 1,
                                                 c: z, ld: ldc)
                                }
                            }
                            $1 = $0.count
                        }
                }
            })
        case (let m, let n, let k, (1, let lda), (let ldb, 1), (let ldc, 1)): // Col-Major, Row-Major, Row-Major
            let capacity = capacity(alloc: shape, stride: stride)
            return (stride, {
                withUnsafePointer(xm(), ym()) { x, y in
                        .init(unsafeUninitializedCapacity: capacity) {
                            let z = $0.baseAddress.unsafelyUnwrapped
                            for offset in offset {
                                let x = x.advanced(by: offset.x)
                                let y = y.advanced(by: offset.y)
                                let z = z.advanced(by: offset.z)
                                Element.GEMM(m: n, n: m, k: k,
                                             α: 1,
                                             a: y, ld: ldb, op: .N,
                                             b: x, ld: lda, op: .T,
                                             β: 0,
                                             c: z, ld: ldc)
                                for offset in length.dropFirst() {
                                    Element.GEMM(m: n, n: m, k: k,
                                                 α: 1,
                                                 a: y.advanced(by: offset.y), ld: ldb, op: .N,
                                                 b: x.advanced(by: offset.x), ld: lda, op: .T,
                                                 β: 1,
                                                 c: z, ld: ldc)
                                }
                            }
                            $1 = $0.count
                        }
                }
            })
        case (let m, let n, let k, (let lda, 1), (1, let ldb), (let ldc, 1)): // Row-Major, Col-Major, Row-Major
            let capacity = capacity(alloc: shape, stride: stride)
            return (stride, {
                withUnsafePointer(xm(), ym()) { x, y in
                        .init(unsafeUninitializedCapacity: capacity) {
                            let z = $0.baseAddress.unsafelyUnwrapped
                            for offset in offset {
                                let x = x.advanced(by: offset.x)
                                let y = y.advanced(by: offset.y)
                                let z = z.advanced(by: offset.z)
                                Element.GEMM(m: n, n: m, k: k,
                                             α: 1,
                                             a: y, ld: ldb, op: .T,
                                             b: x, ld: lda, op: .N,
                                             β: 0,
                                             c: z, ld: ldc)
                                for offset in length.dropFirst() {
                                    Element.GEMM(m: n, n: m, k: k,
                                                 α: 1,
                                                 a: y.advanced(by: offset.y), ld: ldb, op: .T,
                                                 b: x.advanced(by: offset.x), ld: lda, op: .N,
                                                 β: 1,
                                                 c: z, ld: ldc)
                                }
                            }
                            $1 = $0.count
                        }
                }
            })
        case (let m, let n, let k, (let lda, 1), (let ldb, 1), (let ldc, 1)): // Row-Major, Row-Major, Row-Major
            let capacity = capacity(alloc: shape, stride: stride)
            return (stride, {
                withUnsafePointer(xm(), ym()) { x, y in
                        .init(unsafeUninitializedCapacity: capacity) {
                            let z = $0.baseAddress.unsafelyUnwrapped
                            for offset in offset {
                                let x = x.advanced(by: offset.x)
                                let y = y.advanced(by: offset.y)
                                let z = z.advanced(by: offset.z)
                                Element.GEMM(m: n, n: m, k: k,
                                             α: 1,
                                             a: y, ld: ldb, op: .N,
                                             b: x, ld: lda, op: .N,
                                             β: 0,
                                             c: z, ld: ldc)
                                for offset in length.dropFirst() {
                                    Element.GEMM(m: n, n: m, k: k,
                                                 α: 1,
                                                 a: y.advanced(by: offset.y), ld: ldb, op: .N,
                                                 b: x.advanced(by: offset.x), ld: lda, op: .N,
                                                 β: 1,
                                                 c: z, ld: ldc)
                                }
                            }
                            $1 = $0.count
                        }
                }
            })
        default:
            os_log(.debug, log: .default, "try to specialize production for m=(%d, %d), n=(%d, %d), k=(%d, %d), lda=(%d, %d), ldb=(%d, %d), ldc=(%d, %d)", m, n, k.0, lda.0, lda.1, ldb.0, ldb.1, ldc.0, ldc.1)
            let xk = x.shape
            let yk = y.shape
            let xr = xk.dropLast(width)
            let xc = xk.suffix(width)
            let yr = yk.prefix(width)
            let yc = yk.dropFirst(width)
            let zk = xr + yc
            let xt = MemoryStrategy.rowMajor.stride(for: xk)
            let yt = MemoryStrategy.columnMajor.stride(for: yk)
            let xo = MemoryStrategy.rowMajor.flatten(shape: xk, xs: xs, ys: xt)
            let yo = MemoryStrategy.columnMajor.flatten(shape: yk, xs: ys, ys: yt)
            let xb = capacity(alloc: xk, stride: xt)
            let yb = capacity(alloc: yk, stride: yt)
            let zr = MemoryStrategy.rowMajor.stride(for: xr)
            let zc = MemoryStrategy.columnMajor.stride(for: yc)
            let m = xr.reduce(1, &*)
            let n = yc.reduce(1, &*)
            switch strategy {
            case.columnMajor:
                let k = zip(xc, yr.reversed()).lazy.map(broadcast).reduce(1, &*) as Int
                let zs = capacity(alloc: xr, stride: zr)
                let zt = zr + zc.lazy.map { $0 * zs }
                let zb = capacity(alloc: zk, stride: zt)
                return (zt, {
                    withUnsafePointer(xm(), ym()) { x, y in
                            .init(unsafeUninitializedCapacity: zb + xb + yb) {
                                let c = $0.baseAddress.unsafelyUnwrapped
                                let b = c.advanced(by: zb)
                                let a = b.advanced(by: yb)
                                for offset in xo.2 {
                                    Element.Copy(x: x.advanced(by: offset.x), inc: xo.1.x,
                                                 y: a.advanced(by: offset.y), inc: xo.1.y,
                                                 length: xo.0)
                                }
                                for offset in yo.2 {
                                    Element.Copy(x: y.advanced(by: offset.x), inc: yo.1.x,
                                                 y: b.advanced(by: offset.y), inc: yo.1.y,
                                                 length: yo.0)
                                }
                                Element.GEMM(m: m, n: n, k: k,
                                             α: 1,
                                             a: a, ld: k, op: .T,
                                             b: b, ld: k, op: .N,
                                             β: 0,
                                             c: c, ld: m)
                                $1 = zb
                            }
                    }
                })
            case.rowMajor:
                let k = zip(xc.reversed(), yr).lazy.map(broadcast).reduce(1, &*) as Int
                let zs = capacity(alloc: yc, stride: zc)
                let zt = zr.lazy.map { $0 &* zs } + zc
                let zb = capacity(alloc: zk, stride: zt)
                return (zt, {
                    withUnsafePointer(xm(), ym()) { x, y in
                            .init(unsafeUninitializedCapacity: zb + xb + yb) {
                                let c = $0.baseAddress.unsafelyUnwrapped
                                let b = c.advanced(by: zb)
                                let a = b.advanced(by: yb)
                                for offset in xo.2 {
                                    Element.Copy(x: x.advanced(by: offset.x), inc: xo.1.x,
                                                 y: a.advanced(by: offset.y), inc: xo.1.y,
                                                 length: xo.0)
                                }
                                for offset in yo.2 {
                                    Element.Copy(x: y.advanced(by: offset.x), inc: yo.1.x,
                                                 y: b.advanced(by: offset.y), inc: yo.1.y,
                                                 length: yo.0)
                                }
                                Element.GEMM(m: n, n: m, k: k,
                                             α: 1,
                                             a: b, ld: k, op: .T,
                                             b: a, ld: k, op: .N,
                                             β: 0,
                                             c: c, ld: n)
                                $1 = zb
                            }
                    }
                })
            }
        }
    }
}
extension BLAS.DOT: InstantScalar where X: InstantTensor, Y: InstantTensor {}
extension BLAS.DOT: InstantVector where X: InstantTensor, Y: InstantTensor {}
extension BLAS.DOT: InstantMatrix where X: InstantTensor, Y: InstantTensor {}
