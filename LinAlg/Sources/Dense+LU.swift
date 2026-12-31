//
//  Dense+LU.swift
//  MUSE
//
import AltVec
import Dense
import Sparse
import typealias Layout.MemoryStrategy
import func Layout.capacity
import func Layout.flatten

extension LAPACK {
    public struct LU {
        @usableFromInline let m: Int
        @usableFromInline let n: Int
        @usableFromInline let system: Array<Element>
        public let ipivot: Array<Int>
    }
}

extension LAPACK.LU: Sendable where Element: Sendable {}

extension LAPACK.LU {
    public init(factorize x: some Dense.InstantMatrix<Element>) throws {
        m = x.rows
        n = x.cols
        let totalCapacity = m * n
        let (xs, xm) = try x.evaluation(for: .columnMajor)
        assert(xs.count == 2)
        let (length, stride, offset) = MemoryStrategy.columnMajor.flatten(shape: [m, n], xs: xs, ys: [1, m])
        var a = Dense.withUnsafePointer(xm()) { x in
            Array<Element>(unsafeUninitializedCapacity: totalCapacity) {
                let y = $0.baseAddress.unsafelyUnwrapped
                for offset in offset {
                    Element.Copy(x: x.advanced(by: offset.x), inc: stride.x,
                                 y: y.advanced(by: offset.y), inc: stride.y,
                                 length: length)
                }
                $1 = $0.count
            }
        }
        var p = Array<Int>(repeating: .zero, count: min(m, n))
        switch Element.GETRF(m: m, n: n, a: &a, ld: max(1, m), p: &p) {
        case .zero:
            break
        case let status:
            throw LinAlgError.singularMatrix(operation: "GETRF@\(#function)", status: status)
        }
        system = a
        ipivot = p
    }

    public init(factorize x: some Dense.Matrix<Element>) async throws {
        m = x.rows
        n = x.cols
        let totalCapacity = m * n
        let (xs, xm) = try x.evaluation(for: .columnMajor)
        assert(xs.count == 2)
        let (length, stride, offset) = MemoryStrategy.columnMajor.flatten(shape: [m, n], xs: xs, ys: [1, m])
        var a = await Dense.withUnsafePointer(xm()) { x in
            Array<Element>(unsafeUninitializedCapacity: totalCapacity) {
                let y = $0.baseAddress.unsafelyUnwrapped
                for offset in offset {
                    Element.Copy(x: x.advanced(by: offset.x), inc: stride.x,
                                 y: y.advanced(by: offset.y), inc: stride.y,
                                 length: length)
                }
                $1 = $0.count
            }
        }
        var p = Array<Int>(repeating: .zero, count: min(m, n))
        switch Element.GETRF(m: m, n: n, a: &a, ld: max(1, m), p: &p) {
        case .zero:
            break
        case let status:
            throw LinAlgError.singularMatrix(operation: "GETRF@\(#function)", status: status)
        }
        system = a
        ipivot = p
    }
}

extension LAPACK.LU where Element: SignedNumeric {
    public var det: Element {
        precondition(m == n, "det requires square matrix")
        return ipivot.enumerated().reduce(1 as Element) { acc, entry in
            let (idx, piv1) = entry
            let signAdjusted = (idx == piv1 - 1) ? acc : -acc
            return signAdjusted * system[idx * m + idx]
        }
    }
}

extension LAPACK.LU where Element: MutableScalar<Element> {
    public var l: Buffer<Array<Element>>.Matrix {
        let k = min(m, n)
        var store = Array<Element>(system.prefix(m * k))
        store.withUnsafeMutableBufferPointer { buf in
            guard let dst = buf.baseAddress else { return }
            for c in 0..<k {
                if c > 0 {
                    Element.Zero(x: dst.advanced(by: c * m), inc: 1, length: c)
                }
                dst[c * m + c] = 1
            }
        }
        return .init(rows: m, cols: k, ldr: 1, ldc: m, store: store)
    }

    public var u: Buffer<Array<Element>>.Matrix {
        let k = min(m, n)
        let store = system.withUnsafeBufferPointer { sysBuf in
            Array<Element>(unsafeUninitializedCapacity: k * n) { buf, count in
                if let dst = buf.baseAddress, let src = sysBuf.baseAddress {
                    for c in 0..<n {
                        let upperCount = min(c + 1, k)
                        Element.Copy(x: src.advanced(by: c * m), inc: 1,
                                     y: dst.advanced(by: c * k), inc: 1,
                                     length: upperCount)
                        if upperCount < k {
                            Element.Zero(x: dst.advanced(by: c * k + upperCount), inc: 1, length: k - upperCount)
                        }
                    }
                }
                count = k * n
            }
        }
        return .init(rows: k, cols: n, ldr: 1, ldc: k, store: store)
    }

    public var inv: Buffer<Array<Element>>.Matrix {
        precondition(m == n, "inv requires square matrix")
        var store = system
        let status = Element.GETRI(n: n, a: &store, ld: max(1, m), p: ipivot)
        assert(status == 0)
        return .init(rows: m, cols: n, ldr: 1, ldc: m, store: store)
    }

    public func solve<R>(b: Buffer<R>.Tensor) -> Buffer<Array<Element>>.Tensor where R.Element == Element {
        precondition(m == n && (b.shape.first ?? 1) == n, "LU.solve requires square matrix matching b.shape.first")
        let ((nrhs, k), ldb, ldc, layout, chunks) = MemoryStrategy.columnMajor.contraction(m: n, y: (b.shape, b.pitch))
        let zk = [n] + b.shape.dropFirst()
        let (length, stride, offset) = MemoryStrategy.columnMajor.flatten(shape: [k, nrhs],
                                                                          xs: [ldb.0, ldb.1],
                                                                          ys: [ldc.0, ldc.1])
        assert(ldc.0 == 1)
        let ldbOut = max(1, max(n, ldc.1))
        return .init(shape: zk, pitch: layout, store: .init(unsafeUninitializedCapacity: capacity(alloc: zk, stride: layout)) {
            let y = $0.baseAddress.unsafelyUnwrapped
            b.store.withUnsafePointerWithFallback { x in
                for chunks in chunks {
                    let x = x.advanced(by: chunks.x)
                    let y = y.advanced(by: chunks.y)
                    for offset in offset {
                        Element.Copy(x: x.advanced(by: offset.x), inc: stride.x,
                                     y: y.advanced(by: offset.y), inc: stride.y, length: length)
                    }
                    Element.GETRS(n: k, nrhs: nrhs,
                                  a: system, ld: max(1, m), op: .N,
                                  p: ipivot,
                                  b: y, ld: ldbOut)
                }
            }
            $1 = $0.count
        })
    }

    public func solve(b: some Dense.InstantTensor<Element>) throws -> Buffer<Array<Element>>.Tensor {
        let bk = b.shape
        precondition(m == n && (bk.first ?? 1) == n, "LU.solve requires square matrix matching b.shape.first")
        let (bs, bm) = try b.evaluation(for: .columnMajor)
        let ((nrhs, k), ldb, ldc, layout, chunks) = MemoryStrategy.columnMajor.contraction(m: n, y: (bk, bs))
        let zk = [n] + bk.dropFirst()
        let (length, stride, offset) = MemoryStrategy.columnMajor.flatten(shape: [k, nrhs],
                                                                          xs: [ldb.0, ldb.1],
                                                                          ys: [ldc.0, ldc.1])
        assert(ldc.0 == 1)
        let ldbOut = max(1, max(n, ldc.1))
        return .init(shape: zk, pitch: layout, store: .init(unsafeUninitializedCapacity: capacity(alloc: zk, stride: layout)) {
            let y = $0.baseAddress.unsafelyUnwrapped
            bm().withUnsafePointerWithFallback { x in
                for chunks in chunks {
                    let x = x.advanced(by: chunks.x)
                    let y = y.advanced(by: chunks.y)
                    for offset in offset {
                        Element.Copy(x: x.advanced(by: offset.x), inc: stride.x,
                                     y: y.advanced(by: offset.y), inc: stride.y, length: length)
                    }
                    Element.GETRS(n: k, nrhs: nrhs,
                                  a: system, ld: max(1, m), op: .N,
                                  p: ipivot,
                                  b: y, ld: ldbOut)
                }
            }
            $1 = $0.count
        })
    }
}

extension LAPACK.LU where Element: MutableSparseScalar<Element> & Numeric {
    public typealias P = CCS<Element>
    /// Sparse permutation matrix `P` satisfying `A = P • L • U`.
    public var p: P {
        let perm = ipivot.enumerated().reduce(into: Array(0..<Int32(m))) { perm, entry in
            perm.swapAt(entry.0, entry.1 - 1)
        }
        return .init(rows: m,
                     cols: m,
                     colStart: Array(0...m),
                     rowIndex: perm,
                     valArray: Array(repeating: 1, count: m))
    }
}
