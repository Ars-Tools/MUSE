//
//  Sparse+Direct.swift
//  MUSE
//
@preconcurrency import Accelerate
import Dense
import Sparse
import typealias Layout.MemoryStrategy
import func Layout.capacity

extension SparseSolver {
    public final class Factorization: Sendable {
        public let rawValue: Element.SparseOpaqueFactorization
        @usableFromInline package let backingCSC: Optional<CSCStorage<Element>>

        @inlinable
        public init(rawValue factorization: Element.SparseOpaqueFactorization, backingCSC: Optional<CSCStorage<Element>> = .none) {
            self.rawValue = factorization
            self.backingCSC = backingCSC
        }

        @inlinable
        public var status: SparseStatus_t {
            Element.FactorizationStatus(factorization: rawValue)
        }

        @inlinable
        deinit {
            withExtendedLifetime(backingCSC) {
                Element.Cleanup(factorization: rawValue)
            }
        }
    }

    @usableFromInline
    struct Direct<System: SparseMatrix<Element>, Source: Dense.Tensor<Element>> {
        @usableFromInline typealias S = Self
        @usableFromInline typealias T = Self
        @usableFromInline typealias U = Self
        @usableFromInline typealias V = Self
        @usableFromInline let method: SparseFactorization_t
        @usableFromInline let symmetry: SparseSymmetry
        @usableFromInline let system: System
        @usableFromInline let source: Source
    }
}

extension SparseSolver.Direct: Dense.Tensor {
    @usableFromInline typealias Element = Element
    @usableFromInline typealias Storage = Array<Element>

    @inlinable
    var shape: Array<Int> {
        [system.cols] + source.shape.dropFirst()
    }

    @inlinable
    var transpose: Self {
        fatalError("transpose is not supported on lazy Direct solver node")
    }

    @inlinable
    subscript<P>(position: P) -> Self where P: RandomAccessCollection, P.Element == Int, P.Index: Strideable, P.Index.Stride == Int {
        fatalError("element subscript is not supported on lazy Direct solver node")
    }

    @inlinable
    subscript<Q>(bounds: Q) -> Self where Q: RandomAccessCollection, Q.Element: RangeExpression<Int>, Q.Index: Strideable, Q.Index.Stride == Int {
        fatalError("slice subscript is not supported on lazy Direct solver node")
    }

    @usableFromInline
    func evaluation(for strategy: MemoryStrategy) throws -> (Array<Int>, @Sendable () async -> Array<Element>) {
        let bk = source.shape
        precondition((bk.first ?? 1) == system.rows,
                     "SparseSolver.Direct dimension mismatch: system.rows (\(system.rows)) != source.shape.first (\(bk.first ?? 0))")
        let m = max(1, system.rows)
        let n = max(1, system.cols)
        let (bs, bm) = try source.evaluation(for: .columnMajor)
        let ((nrhs, _), ldb, ldc, stride, offset) = MemoryStrategy.columnMajor.contraction(m: n, y: (bk, bs))
        let zk = [n] + bk.dropFirst()
        let zm = capacity(alloc: zk, stride: stride)
        assert(ldc.0 == 1)

        let rawCSC = materializeCSC(system, symmetricOrHermitian: symmetry != .ordinary)
        let csc = switch symmetry {
        case .ordinary:
            rawCSC
        case .symmetric, .hermitian:
            extractUpperTriangle(rawCSC)
        }
        let factorization = SparseSolver<Element>.Factorization(
            rawValue: Element.Factorization(type: method,
                                            m: m, n: n,
                                            colStart: csc.colStart,
                                            rowIndex: csc.rowIndex,
                                            valArray: csc.valArray,
                                            symmetry: symmetry,
                                            opA: .N),
            backingCSC: .some(csc)
        )

        let (opY, opX, ldxVal, ldyVal): (Op, Op, Int, Int) = switch (ldb, ldc) {
        case ((1, let lx), (1, let ly)): (.N, .N, max(m, lx), max(n, ly))
        case ((let lx, 1), (1, let ly)): (.T, .N, max(nrhs, lx), max(n, ly))
        case ((let lx, 0), (1, let ly)) where nrhs == 1: (.T, .N, max(1, lx), max(n, ly))
        case ((1, let lx), (let ly, 1)): (.N, .T, max(m, lx), max(nrhs, ly))
        case ((let lx, 1), (let ly, 1)): (.T, .T, max(nrhs, lx), max(nrhs, ly))
        default: fatalError("unsupported stride layout in SparseSolver.Direct")
        }

        return (stride, {
            await bm().withUnsafePointerWithFallback { x in
                Array<Element>(unsafeUninitializedCapacity: zm) { buf, initialized in
                    let y = buf.baseAddress.unsafelyUnwrapped
                    for off in offset {
                        Element.Solve(factorization: factorization.rawValue,
                                      m: m, n: n, nrhs: nrhs,
                                      Y: x.advanced(by: off.x), ldY: ldxVal, opY: opY,
                                      X: y.advanced(by: off.y), ldX: ldyVal, opX: opX)
                    }
                    initialized = buf.count
                }
            }
        })
    }
}

extension SparseSolver.Direct: Dense.InstantTensor where Source: Dense.InstantTensor {
    @usableFromInline
    func evaluation(for strategy: MemoryStrategy) throws -> (Array<Int>, @Sendable () -> Array<Element>) {
        let bk = source.shape
        precondition((bk.first ?? 1) == system.rows,
                     "SparseSolver.Direct dimension mismatch: system.rows (\(system.rows)) != source.shape.first (\(bk.first ?? 0))")
        let m = max(1, system.rows)
        let n = max(1, system.cols)
        let (bs, bm) = try source.evaluation(for: .columnMajor)
        let ((nrhs, _), ldb, ldc, stride, offset) = MemoryStrategy.columnMajor.contraction(m: n, y: (bk, bs))
        let zk = [n] + bk.dropFirst()
        let zm = capacity(alloc: zk, stride: stride)
        assert(ldc.0 == 1)

        let rawCSC = materializeCSC(system, symmetricOrHermitian: symmetry != .ordinary)
        let csc = switch symmetry {
        case .ordinary:
            rawCSC
        case .symmetric, .hermitian:
            extractUpperTriangle(rawCSC)
        }
        let factorization = SparseSolver<Element>.Factorization(
            rawValue: Element.Factorization(type: method,
                                            m: m, n: n,
                                            colStart: csc.colStart,
                                            rowIndex: csc.rowIndex,
                                            valArray: csc.valArray,
                                            symmetry: symmetry,
                                            opA: .N),
            backingCSC: .some(csc)
        )

        let (opY, opX, ldxVal, ldyVal): (Op, Op, Int, Int) = switch (ldb, ldc) {
        case ((1, let lx), (1, let ly)): (.N, .N, max(m, lx), max(n, ly))
        case ((let lx, 1), (1, let ly)): (.T, .N, max(nrhs, lx), max(n, ly))
        case ((let lx, 0), (1, let ly)) where nrhs == 1: (.T, .N, max(1, lx), max(n, ly))
        case ((1, let lx), (let ly, 1)): (.N, .T, max(m, lx), max(nrhs, ly))
        case ((let lx, 1), (let ly, 1)): (.T, .T, max(nrhs, lx), max(nrhs, ly))
        default: fatalError("unsupported stride layout in SparseSolver.Direct")
        }

        return (stride, {
            bm().withUnsafePointerWithFallback { x in
                Array<Element>(unsafeUninitializedCapacity: zm) { buf, initialized in
                    let y = buf.baseAddress.unsafelyUnwrapped
                    for off in offset {
                        Element.Solve(factorization: factorization.rawValue,
                                      m: m, n: n, nrhs: nrhs,
                                      Y: x.advanced(by: off.x), ldY: ldxVal, opY: opY,
                                      X: y.advanced(by: off.y), ldX: ldyVal, opX: opX)
                    }
                    initialized = buf.count
                }
            }
        })
    }
}

public func solve<Element: SparseSolverCompatibleElement>(
    qr A: some SparseMatrix<Element>,
    b: some Dense.InstantTensor<Element>
) -> some Dense.InstantTensor<Element> {
    SparseSolver<Element>.Direct(method: SparseFactorizationQR, symmetry: .ordinary, system: A, source: b)
}

public func solve<Element: SparseSolverCompatibleElement>(
    cholesky A: some SparseMatrix<Element>,
    b: some Dense.InstantTensor<Element>
) -> some Dense.InstantTensor<Element> {
    SparseSolver<Element>.Direct(method: SparseFactorizationCholesky, symmetry: Element.defaultSymmetricKind, system: A, source: b)
}

public func solve<Element: SparseSolverCompatibleElement>(
    ldlt A: some SparseMatrix<Element>,
    b: some Dense.InstantTensor<Element>
) -> some Dense.InstantTensor<Element> {
    SparseSolver<Element>.Direct(method: SparseFactorizationLDLT, symmetry: Element.defaultSymmetricKind, system: A, source: b)
}
