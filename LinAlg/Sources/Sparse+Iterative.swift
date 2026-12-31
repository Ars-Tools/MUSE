//
//  Sparse+Iterative.swift
//  MUSE
//
@preconcurrency import Accelerate
import Dense
import Sparse
import typealias Layout.MemoryStrategy
import func Layout.capacity

extension SparseSolver {
    public final class Preconditioner: Sendable {
        public let conditioner: Element.SparseOpaquePreconditioner
        @usableFromInline package let backingCSC: Optional<CSCStorage<Element>>

        @inlinable
        public init(rawValue: Element.SparseOpaquePreconditioner, backingCSC: Optional<CSCStorage<Element>> = .none) {
            self.conditioner = rawValue
            self.backingCSC = backingCSC
        }

        @inlinable
        deinit {
            withExtendedLifetime(backingCSC) {
                Element.Cleanup(preconditioner: conditioner)
            }
        }
    }

    @usableFromInline
    struct Iterative<System: SparseMatrix<Element>, Source: Dense.Tensor<Element>> {
        @usableFromInline typealias S = Self
        @usableFromInline typealias T = Self
        @usableFromInline typealias U = Self
        @usableFromInline typealias V = Self
        @usableFromInline let method: SparseIterativeMethod
        @usableFromInline let symmetry: SparseSymmetry
        @usableFromInline let system: System
        @usableFromInline let source: Source
    }
}

extension SparseSolver.Iterative: Dense.Tensor {
    @usableFromInline typealias Element = Element
    @usableFromInline typealias Storage = Array<Element>

    @inlinable
    var shape: Array<Int> {
        [system.cols] + source.shape.dropFirst()
    }

    @inlinable
    var transpose: Self {
        fatalError("transpose is not supported on lazy Iterative solver node")
    }

    @inlinable
    subscript<P>(position: P) -> Self where P: RandomAccessCollection, P.Element == Int, P.Index: Strideable, P.Index.Stride == Int {
        fatalError("element subscript is not supported on lazy Iterative solver node")
    }

    @inlinable
    subscript<Q>(bounds: Q) -> Self where Q: RandomAccessCollection, Q.Element: RangeExpression<Int>, Q.Index: Strideable, Q.Index.Stride == Int {
        fatalError("slice subscript is not supported on lazy Iterative solver node")
    }

    @usableFromInline
    func evaluation(for strategy: MemoryStrategy) throws -> (Array<Int>, @Sendable () async -> Array<Element>) {
        let bk = source.shape
        precondition((bk.first ?? 1) == system.rows,
                     "SparseSolver.Iterative dimension mismatch: system.rows (\(system.rows)) != source.shape.first (\(bk.first ?? 0))")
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
        let pre = SparseSolver<Element>.Preconditioner(
            rawValue: Element.Preconditioner(type: SparsePreconditionerDiagonal,
                                             m: m, n: n,
                                             colStart: csc.colStart,
                                             rowIndex: csc.rowIndex,
                                             valArray: csc.valArray,
                                             symmetry: symmetry,
                                             op: .N),
            backingCSC: .some(csc)
        )

        let (opY, opX, ldxVal, ldyVal): (Op, Op, Int, Int) = switch (ldb, ldc) {
        case ((1, let lx), (1, let ly)): (.N, .N, max(m, lx), max(n, ly))
        case ((let lx, 1), (1, let ly)): (.T, .N, max(nrhs, lx), max(n, ly))
        case ((let lx, 0), (1, let ly)) where nrhs == 1: (.T, .N, max(1, lx), max(n, ly))
        case ((1, let lx), (let ly, 1)): (.N, .T, max(m, lx), max(nrhs, ly))
        case ((let lx, 1), (let ly, 1)): (.T, .T, max(nrhs, lx), max(nrhs, ly))
        default: fatalError("unsupported stride layout in SparseSolver.Iterative")
        }

        let sym = symmetry
        return (stride, { [method] in
            await bm().withUnsafePointerWithFallback { x in
                Array<Element>(unsafeUninitializedCapacity: zm) { buf, initialized in
                    let y = buf.baseAddress.unsafelyUnwrapped
                    y.initialize(repeating: .zero, count: zm)
                    for off in offset {
                        Element.Solve(method: method,
                                      preconditioner: pre.conditioner,
                                      m: m, n: n, nrhs: nrhs,
                                      colStart: csc.colStart,
                                      rowIndex: csc.rowIndex,
                                      valArray: csc.valArray,
                                      symmetry: sym,
                                      opA: .N,
                                      Y: x.advanced(by: off.x), ldY: ldxVal, opY: opY,
                                      X: y.advanced(by: off.y), ldX: ldyVal, opX: opX)
                    }
                    initialized = buf.count
                }
            }
        })
    }
}

extension SparseSolver.Iterative: Dense.InstantTensor where Source: Dense.InstantTensor {
    @usableFromInline
    func evaluation(for strategy: MemoryStrategy) throws -> (Array<Int>, @Sendable () -> Array<Element>) {
        let bk = source.shape
        precondition((bk.first ?? 1) == system.rows,
                     "SparseSolver.Iterative dimension mismatch: system.rows (\(system.rows)) != source.shape.first (\(bk.first ?? 0))")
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
        let pre = SparseSolver<Element>.Preconditioner(
            rawValue: Element.Preconditioner(type: SparsePreconditionerDiagonal,
                                             m: m, n: n,
                                             colStart: csc.colStart,
                                             rowIndex: csc.rowIndex,
                                             valArray: csc.valArray,
                                             symmetry: symmetry,
                                             op: .N),
            backingCSC: .some(csc)
        )

        let (opY, opX, ldxVal, ldyVal): (Op, Op, Int, Int) = switch (ldb, ldc) {
        case ((1, let lx), (1, let ly)): (.N, .N, max(m, lx), max(n, ly))
        case ((let lx, 1), (1, let ly)): (.T, .N, max(nrhs, lx), max(n, ly))
        case ((let lx, 0), (1, let ly)) where nrhs == 1: (.T, .N, max(1, lx), max(n, ly))
        case ((1, let lx), (let ly, 1)): (.N, .T, max(m, lx), max(nrhs, ly))
        case ((let lx, 1), (let ly, 1)): (.T, .T, max(nrhs, lx), max(nrhs, ly))
        default: fatalError("unsupported stride layout in SparseSolver.Iterative")
        }

        let sym = symmetry
        return (stride, { [method] in
            bm().withUnsafePointerWithFallback { x in
                Array<Element>(unsafeUninitializedCapacity: zm) { buf, initialized in
                    let y = buf.baseAddress.unsafelyUnwrapped
                    y.initialize(repeating: .zero, count: zm)
                    for off in offset {
                        Element.Solve(method: method,
                                      preconditioner: pre.conditioner,
                                      m: m, n: n, nrhs: nrhs,
                                      colStart: csc.colStart,
                                      rowIndex: csc.rowIndex,
                                      valArray: csc.valArray,
                                      symmetry: sym,
                                      opA: .N,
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
    lsmr A: some SparseMatrix<Element>,
    b: some Dense.InstantTensor<Element>
) -> some Dense.InstantTensor<Element> {
    SparseSolver<Element>.Iterative(method: SparseLSMR(), symmetry: .ordinary, system: A, source: b)
}

public func solve<Element: SparseSolverCompatibleElement>(
    gmres A: some SparseMatrix<Element>,
    b: some Dense.InstantTensor<Element>
) -> some Dense.InstantTensor<Element> {
    SparseSolver<Element>.Iterative(method: SparseGMRES(), symmetry: .ordinary, system: A, source: b)
}

public func solve<Element: SparseSolverCompatibleElement>(
    cg A: some SparseMatrix<Element>,
    b: some Dense.InstantTensor<Element>
) -> some Dense.InstantTensor<Element> {
    SparseSolver<Element>.Iterative(method: SparseConjugateGradient(), symmetry: Element.defaultSymmetricKind, system: A, source: b)
}
