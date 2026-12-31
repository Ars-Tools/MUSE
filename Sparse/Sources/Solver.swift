//
//  Solver.swift
//  MUSE
//
//  Created by Kota on 9/28/25.
//
@preconcurrency import Accelerate
import BLAS
import Dense
import Layout
import AltVec
import typealias Numerics.Complex64
import typealias Numerics.Complex128
public enum Op: Sendable {
    case N
    case T
    case C
}
public enum Solver<Element: SparseMultiplyElement> {}
public protocol SparseMultiplyElement: BLASElement {
    @inlinable static func Inner(nz: Int,
                                 xm: UnsafePointer<Self>, xi: UnsafePointer<Int64>,
                                 ym: UnsafePointer<Self>, ys: Int) -> Self
    @inlinable static func SPMV(m: Int, n: Int,
                                colStart: UnsafePointer<Int>,
                                rowIndex: UnsafePointer<Int32>,
                                valArray: UnsafePointer<Self>,
                                opA: Op,
                                x: UnsafePointer<Self>,
                                y: UnsafePointer<Self>)
    @inlinable static func Multiply(m: Int, n: Int, k: Int,
                                    colStart: UnsafePointer<Int>,
                                    rowIndex: UnsafePointer<Int32>,
                                    valArray: UnsafePointer<Self>,
                                    opA: Op,
                                    X: UnsafePointer<Self>, ldX: Int, opX: Op,
                                    Y: UnsafePointer<Self>, ldY: Int, opY: Op)
}
extension SparseAttributes_t {
    @inlinable@_transparent
    package var t: Self {
        .init(transpose: !transpose,
              triangle: triangle, kind: kind,
              _reserved: _reserved, _allocatedBySparse: _allocatedBySparse)
    }
}
extension SparseAttributesComplex_t {
    @inlinable@_transparent
    package var t: Self {
        .init(transpose: !transpose,
              triangle: triangle, kind: kind,
              conjugate_transpose: conjugate_transpose,
              _reserved: _reserved, _allocatedBySparse: _allocatedBySparse)
    }
    @inlinable@_transparent
    package var c: Self {
        .init(transpose: !transpose,
              triangle: triangle, kind: kind,
              conjugate_transpose: !conjugate_transpose,
              _reserved: _reserved, _allocatedBySparse: _allocatedBySparse)
    }
}
// MARK: Float32
extension Float32: SparseMultiplyElement {
    @inlinable@_transparent
    public static func Inner(nz: Int,
                             xm: UnsafePointer<Self>, xi: UnsafePointer<Int64>,
                             ym: UnsafePointer<Self>, ys: Int) -> Self {
        sparse_gather_dot(nz, xm, xi, ym, ys)
    }
    @inlinable@_transparent
    public static func SPMV(m: Int, n: Int,
                            colStart: UnsafePointer<Int>,
                            rowIndex: UnsafePointer<Int32>,
                            valArray: UnsafePointer<Self>,
                            opA: Op,
                            x: UnsafePointer<Self>,
                            y: UnsafePointer<Self>) {
        let structure = switch opA {
        case .T, .C:
            SparseMatrixStructure(rowCount: .init(n), columnCount: .init(m),
                                  columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                  attributes: .init().t,
                                  blockSize: 1)
        case .N:
            SparseMatrixStructure(rowCount: .init(m), columnCount: .init(n),
                                  columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                  attributes: .init(),
                                  blockSize: 1)
        }
        SparseMultiply(.init(structure: structure, data: .init(mutating: valArray)),
                       .init(count: .init(n), data: .init(mutating: x)),
                       .init(count: .init(m), data: .init(mutating: y)))
    }
    @inlinable@_transparent
    public static func Multiply(m: Int, n: Int, k: Int,
                                colStart: UnsafePointer<Int>,
                                rowIndex: UnsafePointer<Int32>,
                                valArray: UnsafePointer<Self>,
                                opA: Op,
                                X: UnsafePointer<Self>, ldX: Int, opX: Op,
                                Y: UnsafePointer<Self>, ldY: Int, opY: Op) {
        let structure = switch opA {
        case .T, .C:
            SparseMatrixStructure(rowCount: .init(k), columnCount: .init(m),
                                  columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                  attributes: .init().t,
                                  blockSize: 1)
        case .N:
            SparseMatrixStructure(rowCount: .init(m), columnCount: .init(k),
                                  columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                  attributes: .init(),
                                  blockSize: 1)
        }
        let x = switch opX {
        case .T, .C:
            DenseMatrix_Float(rowCount: .init(n), columnCount: .init(k), columnStride: .init(ldX),
                              attributes: .init().t, data: .init(mutating: X))
        case .N:
            DenseMatrix_Float(rowCount: .init(k), columnCount: .init(n), columnStride: .init(ldX),
                              attributes: .init(), data: .init(mutating: X))
        }
        let y = switch opY {
        case .T, .C:
            DenseMatrix_Float(rowCount: .init(n), columnCount: .init(m), columnStride: .init(ldY),
                              attributes: .init().t, data: .init(mutating: Y))
        case .N:
            DenseMatrix_Float(rowCount: .init(m), columnCount: .init(n), columnStride: .init(ldY),
                              attributes: .init(), data: .init(mutating: Y))
        }
        SparseMultiply(.init(structure: structure, data: .init(mutating: valArray)), x, y)
    }
}
// MARK: Float64
extension Float64: SparseMultiplyElement {
    @inlinable@_transparent
    public static func Inner(nz: Int,
                             xm: UnsafePointer<Self>, xi: UnsafePointer<Int64>,
                             ym: UnsafePointer<Self>, ys: Int) -> Self {
        sparse_gather_dot(nz, xm, xi, ym, ys)
    }
    @inlinable@_transparent
    public static func SPMV(m: Int, n: Int,
                            colStart: UnsafePointer<Int>,
                            rowIndex: UnsafePointer<Int32>,
                            valArray: UnsafePointer<Self>,
                            opA: Op,
                            x: UnsafePointer<Self>,
                            y: UnsafePointer<Self>) {
        let structure = switch opA {
        case .T, .C:
            SparseMatrixStructure(rowCount: .init(n), columnCount: .init(m),
                                  columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                  attributes: .init().t,
                                  blockSize: 1)
        case .N:
            SparseMatrixStructure(rowCount: .init(m), columnCount: .init(n),
                                  columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                  attributes: .init(),
                                  blockSize: 1)
        }
        SparseMultiply(.init(structure: structure, data: .init(mutating: valArray)),
                       .init(count: .init(n), data: .init(mutating: x)),
                       .init(count: .init(m), data: .init(mutating: y)))
    }
    @inlinable@_transparent
    public static func Multiply(m: Int, n: Int, k: Int,
                                colStart: UnsafePointer<Int>,
                                rowIndex: UnsafePointer<Int32>,
                                valArray: UnsafePointer<Self>,
                                opA: Op,
                                X: UnsafePointer<Self>, ldX: Int, opX: Op,
                                Y: UnsafePointer<Self>, ldY: Int, opY: Op) {
        let structure = switch opA {
        case .T, .C:
            SparseMatrixStructure(rowCount: .init(k), columnCount: .init(m),
                                  columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                  attributes: .init().t,
                                  blockSize: 1)
        case .N:
            SparseMatrixStructure(rowCount: .init(m), columnCount: .init(k),
                                  columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                  attributes: .init(),
                                  blockSize: 1)
        }
        let x = switch opX {
        case .T, .C:
            DenseMatrix_Double(rowCount: .init(n), columnCount: .init(k), columnStride: .init(ldX),
                               attributes: .init().t, data: .init(mutating: X))
        case .N:
            DenseMatrix_Double(rowCount: .init(k), columnCount: .init(n), columnStride: .init(ldX),
                               attributes: .init(), data: .init(mutating: X))
        }
        let y = switch opY {
        case .T, .C:
            DenseMatrix_Double(rowCount: .init(n), columnCount: .init(m), columnStride: .init(ldY),
                               attributes: .init().t, data: .init(mutating: Y))
        case .N:
            DenseMatrix_Double(rowCount: .init(m), columnCount: .init(n), columnStride: .init(ldY),
                               attributes: .init(), data: .init(mutating: Y))
        }
        SparseMultiply(.init(structure: structure, data: .init(mutating: valArray)), x, y)
    }
}
// MARK: Complex64
extension Complex64: SparseMultiplyElement {
    @inlinable@_transparent
    public static func Inner(nz: Int,
                             xm: UnsafePointer<Self>, xi: UnsafePointer<Int64>,
                             ym: UnsafePointer<Self>, ys: Int) -> Self {
        .init(rawValue: sparse_gather_dot(nz,
                                          xm.pointer(to: \.rawValue).unsafelyUnwrapped, xi,
                                          ym.pointer(to: \.rawValue).unsafelyUnwrapped, ys))
    }
    @inlinable@_transparent
    public static func SPMV(m: Int, n: Int,
                            colStart: UnsafePointer<Int>,
                            rowIndex: UnsafePointer<Int32>,
                            valArray: UnsafePointer<Self>,
                            opA: Op,
                            x: UnsafePointer<Self>,
                            y: UnsafePointer<Self>) {
        let structure = switch opA {
        case .T:
            SparseMatrixStructureComplex(rowCount: .init(n), columnCount: .init(m),
                                         columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                         attributes: .init().t,
                                         blockSize: 1)
        case .C:
            SparseMatrixStructureComplex(rowCount: .init(n), columnCount: .init(m),
                                         columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                         attributes: .init().c,
                                         blockSize: 1)
        case .N:
            SparseMatrixStructureComplex(rowCount: .init(m), columnCount: .init(n),
                                         columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                         attributes: .init(),
                                         blockSize: 1)
        }
        SparseMultiply(SparseMatrix_Complex_Float(structure: structure, data: .init(valArray)),
                       .init(count: .init(n), data: .init(x)),
                       .init(count: .init(m), data: .init(y)))
    }
    @inlinable@_transparent
    public static func Multiply(m: Int, n: Int, k: Int,
                                colStart: UnsafePointer<Int>,
                                rowIndex: UnsafePointer<Int32>,
                                valArray: UnsafePointer<Self>,
                                opA: Op,
                                X: UnsafePointer<Self>, ldX: Int, opX: Op,
                                Y: UnsafePointer<Self>, ldY: Int, opY: Op) {
        let structure = switch opA {
        case .T:
            SparseMatrixStructureComplex(rowCount: .init(k), columnCount: .init(m),
                                         columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                         attributes: .init().t,
                                         blockSize: 1)
        case .C:
            SparseMatrixStructureComplex(rowCount: .init(k), columnCount: .init(m),
                                         columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                         attributes: .init().c,
                                         blockSize: 1)
        case .N:
            SparseMatrixStructureComplex(rowCount: .init(m), columnCount: .init(k),
                                         columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                         attributes: .init(),
                                         blockSize: 1)
        }
        let x = switch opX {
        case .T:
            DenseMatrix_Complex_Float(rowCount: .init(n), columnCount: .init(k), columnStride: .init(ldX),
                                      attributes: .init().t, data: .init(X))
        case .C:
            DenseMatrix_Complex_Float(rowCount: .init(n), columnCount: .init(k), columnStride: .init(ldX),
                                      attributes: .init().c, data: .init(X))
        case .N:
            DenseMatrix_Complex_Float(rowCount: .init(k), columnCount: .init(n), columnStride: .init(ldX),
                                      attributes: .init(), data: .init(X))
        }
        let y = switch opY {
        case .T:
            DenseMatrix_Complex_Float(rowCount: .init(n), columnCount: .init(m), columnStride: .init(ldY),
                                      attributes: .init().t, data: .init(Y))
        case .C:
            DenseMatrix_Complex_Float(rowCount: .init(n), columnCount: .init(m), columnStride: .init(ldY),
                                      attributes: .init().c, data: .init(Y))
        case .N:
            DenseMatrix_Complex_Float(rowCount: .init(m), columnCount: .init(n), columnStride: .init(ldY),
                                      attributes: .init(), data: .init(Y))
        }
        SparseMultiply(.init(structure: structure, data: .init(valArray)), x, y)
    }
}
// MARK: Complex128
extension Complex128: SparseMultiplyElement {
    @inlinable@_transparent
    public static func Inner(nz: Int,
                             xm: UnsafePointer<Self>, xi: UnsafePointer<Int64>,
                             ym: UnsafePointer<Self>, ys: Int) -> Self {
        .init(rawValue: sparse_gather_dot(nz,
                                          xm.pointer(to: \.rawValue).unsafelyUnwrapped, xi,
                                          ym.pointer(to: \.rawValue).unsafelyUnwrapped, ys))
    }
    @inlinable@_transparent
    public static func SPMV(m: Int, n: Int,
                            colStart: UnsafePointer<Int>,
                            rowIndex: UnsafePointer<Int32>,
                            valArray: UnsafePointer<Self>,
                            opA: Op,
                            x: UnsafePointer<Self>,
                            y: UnsafePointer<Self>) {
        let structure = switch opA {
        case .T:
            SparseMatrixStructureComplex(rowCount: .init(n), columnCount: .init(m),
                                         columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                         attributes: .init().t,
                                         blockSize: 1)
        case .C:
            SparseMatrixStructureComplex(rowCount: .init(n), columnCount: .init(m),
                                         columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                         attributes: .init().c,
                                         blockSize: 1)
        case .N:
            SparseMatrixStructureComplex(rowCount: .init(m), columnCount: .init(n),
                                         columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                         attributes: .init(),
                                         blockSize: 1)
        }
        SparseMultiply(SparseMatrix_Complex_Double(structure: structure, data: .init(valArray)),
                       .init(count: .init(n), data: .init(x)),
                       .init(count: .init(m), data: .init(y)))
    }
    @inlinable@_transparent
    public static func Multiply(m: Int, n: Int, k: Int,
                                colStart: UnsafePointer<Int>,
                                rowIndex: UnsafePointer<Int32>,
                                valArray: UnsafePointer<Self>,
                                opA: Op,
                                X: UnsafePointer<Self>, ldX: Int, opX: Op,
                                Y: UnsafePointer<Self>, ldY: Int, opY: Op) {
        let structure = switch opA {
        case .T:
            SparseMatrixStructureComplex(rowCount: .init(k), columnCount: .init(m),
                                         columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                         attributes: .init().t,
                                         blockSize: 1)
        case .C:
            SparseMatrixStructureComplex(rowCount: .init(k), columnCount: .init(m),
                                         columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                         attributes: .init().c,
                                         blockSize: 1)
        case .N:
            SparseMatrixStructureComplex(rowCount: .init(m), columnCount: .init(k),
                                         columnStarts: .init(mutating: colStart), rowIndices: .init(mutating: rowIndex),
                                         attributes: .init(),
                                         blockSize: 1)
        }
        let x = switch opX {
        case .T:
            DenseMatrix_Complex_Double(rowCount: .init(n), columnCount: .init(k), columnStride: .init(ldX),
                                       attributes: .init().t, data: .init(X))
        case .C:
            DenseMatrix_Complex_Double(rowCount: .init(n), columnCount: .init(k), columnStride: .init(ldX),
                                       attributes: .init().c, data: .init(X))
        case .N:
            DenseMatrix_Complex_Double(rowCount: .init(k), columnCount: .init(n), columnStride: .init(ldX),
                                       attributes: .init(), data: .init(X))
        }
        let y = switch opY {
        case .T:
            DenseMatrix_Complex_Double(rowCount: .init(n), columnCount: .init(m), columnStride: .init(ldY),
                                       attributes: .init().t, data: .init(Y))
        case .C:
            DenseMatrix_Complex_Double(rowCount: .init(n), columnCount: .init(m), columnStride: .init(ldY),
                                       attributes: .init().c, data: .init(Y))
        case .N:
            DenseMatrix_Complex_Double(rowCount: .init(m), columnCount: .init(n), columnStride: .init(ldY),
                                       attributes: .init(), data: .init(Y))
        }
        SparseMultiply(.init(structure: structure, data: .init(valArray)), x, y)
    }
}
