//
//  Matrix+CRS.swift
//  MUSE
//
//  Created by Kota on 9/27/25.
//
import typealias Foundation.KeyPathComparator
import protocol Dense.Matrix
import protocol Dense.InstantMatrix
import typealias Layout.MemoryStrategy
extension Matrix where Element: Numeric {
    @frozen public struct CRS {
        public typealias S = CRS
        public typealias T = CCS
        public typealias U = Element
        public typealias V = Vector<Element>.DOK
        public let rows: Int
        public let cols: Int
        @usableFromInline package var _rowStart: Array<Int>
        @usableFromInline package var _colIndex: Array<Int32>
        @usableFromInline package var _valArray: Array<Element>
        @inlinable@inline(__always)
        public var rowStart: Array<Int> {
            _read { yield _rowStart }
        }
        @inlinable@inline(__always)
        public var colIndex: Array<Int32> {
            _read { yield _colIndex }
        }
        @inlinable@inline(__always)
        public var valArray: Array<Element> {
            _read { yield _valArray }
        }
        @inlinable
        public init(rows: Int, cols: Int, rowStart: Array<Int>, colIndex: Array<Int32>, valArray: Array<Element>) {
            precondition(0 <= rows && 0 <= cols, "matrix dimensions must be non-negative")
            precondition(rowStart.count == rows + 1 || (rows == 0 && rowStart.count == 2), "rowStart.count must be rows + 1")
            precondition(rowStart.first == 0, "rowStart.first must be 0")
            precondition(colIndex.count == valArray.count, "colIndex.count must equal valArray.count")
            precondition(rowStart.last == valArray.count, "rowStart.last must equal valArray.count")
            self.rows = rows
            self.cols = cols
            self._rowStart = rowStart
            self._colIndex = colIndex
            self._valArray = valArray
        }
    }
}
extension Matrix.CRS {
    @inlinable
    func coo(at row: Int) -> Zip2Sequence<LazyMapSequence<ArraySlice<Int32>, Int>, ArraySlice<Element>> {
        zip(colIndex[rowStart[row]..<rowStart[row+1]].lazy.map(Int.init), valArray[rowStart[row]..<rowStart[row+1]])
    }
    @inlinable
    mutating func alt(change: (inout Array<Dictionary<Int32, Element>>) throws -> Void) rethrows {
        var lil = (0..<rows).map {
            Dictionary(uniqueKeysWithValues: zip(colIndex[rowStart[$0]..<rowStart[$0+1]], valArray[rowStart[$0]..<rowStart[$0+1]]))
        }
        try change(&lil)
        (_rowStart, _colIndex, _valArray) = lil.reduce(into: (Array<Int>(arrayLiteral: 0), Array<Int32>(), Array<Element>())) {
            for (col, val) in $1 where val != .zero {
                $0.2.append(val)
                $0.1.append(.init(col))
            }
            assert($0.1.count == $0.2.count)
            $0.0.append($0.1.count)
        }
    }
}
extension Matrix.CRS: MutableSparseMatrix {
    public var transpose: T {
        .init(rows: cols, cols: rows, colStart: rowStart, rowIndex: colIndex, valArray: valArray)
    }
    public var diagonal: V {
        get {
            .init(count: min(rows, cols), store: .init(uniqueKeysWithValues: (0..<min(rows, cols)).flatMap { row in
                coo(at: row).filter { $0.0 == row }
            }))
        }
        set {
            alt { [rows, cols] in
                for index in 0..<min(rows, cols) {
                    $0[index].removeValue(forKey: .init(index))
                }
                for (index, value) in newValue.store where value != .zero {
                    $0[index].updateValue(value, forKey: .init(index))
                }
            }
        }
    }
    @inlinable
    public subscript(row: Int, col: Int) -> U {
        get {
            coo(at: row).first { $0.0 == col }.map(\.1) ?? .zero
        }
        set {
            alt {
                $0[row].updateValue(newValue, forKey: .init(col))
            }
        }
    }
    public subscript(row: Int, col: some RangeExpression<Int>) -> V {
        get {
            let col = col.relative(to: 0..<cols)
            return.init(count: col.count, store: .init(uniqueKeysWithValues: coo(at: row).compactMap {
                (col ~= $0) && $1 != .zero ? .some(($0 &- col.lowerBound, $1)) : .none
            }))
        }
        set {
            let col = col.relative(to: 0..<cols)
            alt {
                for col in col {
                    $0[row].removeValue(forKey: .init(col))
                }
                for (idx, val) in newValue.store where val != .zero {
                    $0[row].updateValue(val, forKey: .init(idx &+ col.lowerBound))
                }
            }
        }
    }
    public subscript(row: some RangeExpression<Int>, col: Int) -> V {
        get {
            let row = row.relative(to: 0..<rows)
            return.init(count: row.count, store: .init(uniqueKeysWithValues: row.enumerated().lazy.flatMap { idx, row in
                coo(at: row).lazy.compactMap {
                    $0 == col ? .some((idx, $1)) : .none
                }
            }))
        }
        set {
            let row = row.relative(to: 0..<rows)
            alt {
                for row in row {
                    $0[row].removeValue(forKey: .init(col))
                }
                for (idx, val) in newValue.store {
                    $0[idx &+ row.lowerBound].updateValue(val, forKey: .init(col))
                }
            }
        }
    }
    public subscript(row: some RangeExpression<Int>, col: some RangeExpression<Int>) -> S {
        get {
            let row = row.relative(to: 0..<rows)
            let col = col.relative(to: 0..<cols)
            if row.isEmpty || col.isEmpty {
                return .init(rows: row.count, cols: col.count, rowStart: .init(repeating: 0, count: max(2, row.count + 1)), colIndex: [], valArray: [])
            }
            return.init(shape: (row.count, col.count), row.enumerated().lazy.flatMap { idx, row in
                coo(at: row).lazy.compactMap {
                    (col ~= $0) && $1 != .zero ? .some((SIMD2(idx, $0 - col.lowerBound), $1)) : .none
                }
            })
        }
        set {
            let row = row.relative(to: 0..<rows)
            let col = col.relative(to: 0..<cols)
            alt {
                for row in row {
                    for col in col {
                        $0[row].removeValue(forKey: .init(col))
                    }
                }
                for (idx, row) in row.enumerated() {
                    $0[row].merge(zip((newValue.colIndex[newValue.rowStart[idx]..<newValue.rowStart[idx+1]]).lazy.map { $0 &+ .init(col.lowerBound) },
                                      (newValue.valArray[newValue.rowStart[idx]..<newValue.rowStart[idx+1]])), uniquingKeysWith: +)
                }
            }
        }
    }
}
extension Matrix.CRS {
    public typealias LIL = LazyMapSequence<Range<Int>, Zip2Sequence<LazyMapSequence<ArraySlice<Int32>, Int>, ArraySlice<Element>>>
    @inlinable
    public func lil(for layout: MemoryStrategy) -> (MemoryStrategy, LIL) {
        (.rowMajor, (0..<max(1, rows)).lazy.map(coo(at:)))
    }
    @inlinable
    init(shape: (Int, Int), lil: some Sequence<some Sequence<(Int, Element)>>) {
        (rows, cols) = shape
        (_rowStart, _colIndex, _valArray) = lil.reduce(into: (Array<Int>(arrayLiteral: 0), Array<Int32>(), Array<Element>())) {
            for (idx, val) in $1 where val != .zero {
                $0.2.append(val)
                $0.1.append(.init(idx))
            }
            $0.0.append(max($0.1.count, $0.2.count))
        }
    }
}
extension Matrix.CRS {
    @inlinable
    public init(shape: (Int, Int)) {
        (rows, cols) = shape
        precondition([rows, cols].allSatisfy { .zero < $0 }, "size should be greater than 0")
        _rowStart = .init(repeating: .zero, count: rows &+ 1)
        _colIndex = .init()
        _valArray = .init()
    }
    @inlinable
    public init(shape: (Int, Int), _ source: some Sequence<(SIMD2<Int>, Element)>) {
        (rows, cols) = shape
        (_rowStart, _colIndex, _valArray) = source.reduce(into: Array<Dictionary<Int, Element>>(repeating: .init(), count: max(1, rows))) {
            $0[$1.0.x].updateValue($1.1, forKey: $1.0.y)
        }.reduce(into: (Array<Int>(arrayLiteral: 0), Array<Int32>(), Array<Element>())) {
            for (idx, val) in $1 where val != .zero {
                $0.2.append(val)
                $0.1.append(.init(idx))
            }
            $0.0.append(max($0.1.count, $0.2.count))
        }
    }
    @inlinable
    public init(_ source: some SparseMatrix<Element>) {
        if let crs = source as? Self {
            self = crs
            return
        }
        rows = source.rows
        cols = source.cols
        (_rowStart, _colIndex, _valArray) = switch source.lil(for: .rowMajor) {
        case (.columnMajor, let lil):
            Sparse.transpose(lil: lil, for: rows).reduce(into: (Array<Int>(arrayLiteral: 0), Array<Int32>(), Array<Element>())) {
                for (idx, val) in $1 where val != .zero {
                    $0.2.append(val)
                    $0.1.append(.init(idx))
                }
                $0.0.append(max($0.1.count, $0.2.count))
            }
        case (.rowMajor, let lil):
            lil.reduce(into: (Array<Int>(arrayLiteral: 0), Array<Int32>(), Array<Element>())) {
                for (col, val) in $1 where val != .zero {
                    $0.2.append(val)
                    $0.1.append(.init(col))
                }
                $0.0.append($0.1.count)
            }
        }
    }
    @inlinable
    public init(rows lil: some Collection<some Collection<Element>>, ε: Element.Magnitude = .zero) {
        rows = lil.count
        cols = lil.lazy.map(\.count).min() ?? .zero
        precondition(0 < rows)
        precondition(0 < cols)
        (_rowStart, _colIndex, _valArray) = lil.reduce(into: (Array<Int>(arrayLiteral: 0), Array<Int32>(), Array<Element>())) {
            for (col, val) in $1.enumerated() where ε < val.magnitude {
                $0.2.append(val)
                $0.1.append(.init(col))
            }
            $0.0.append($0.1.count)
        }
    }
}
extension Matrix.CRS: ExpressibleByArrayLiteral {
    @inlinable
    public init(arrayLiteral elements: Array<Element>...) {
        self.init(rows: elements)
    }
}
extension Matrix.CRS {
    @_disfavoredOverload
    @inlinable
    public init(_ source: some Dense.InstantMatrix<Element>, ε: Element.Magnitude) throws {
        rows = source.rows
        cols = source.cols
        let (layout, source) = try source.evaluation(for: .rowMajor)
        let result = source()
        precondition(layout.count == 2)
        let ldr = layout[0]
        let ldc = layout[1]
        (_rowStart, _colIndex, _valArray) = result.withUnsafePointerWithFallback { [rows, cols] buffer in
            (0..<rows).reduce(into: (Array<Int>(arrayLiteral: 0), Array<Int32>(), Array<Element>())) {
                for si in 0..<cols where ε < buffer[$1 * ldr + si * ldc].magnitude {
                    $0.2.append(buffer[$1 * ldr + si * ldc])
                    $0.1.append(.init(si))
                }
                $0.0.append($0.1.count)
            }
        }
    }
    @_disfavoredOverload
    @inlinable
    public init(_ source: some Dense.Matrix<Element>, ε: Element.Magnitude) async throws {
        rows = source.rows
        cols = source.cols
        let (layout, source) = try source.evaluation(for: .rowMajor)
        async let result = source()
        precondition(layout.count == 2)
        let ldr = layout[0]
        let ldc = layout[1]
        (_rowStart, _colIndex, _valArray) = await result.withUnsafePointerWithFallback { [rows, cols] buffer in
            (0..<rows).reduce(into: (Array<Int>(arrayLiteral: 0), Array<Int32>(), Array<Element>())) {
                for si in 0..<cols where ε < buffer[$1 * ldr + si * ldc].magnitude {
                    $0.2.append(buffer[$1 * ldr + si * ldc])
                    $0.1.append(.init(si))
                }
                $0.0.append($0.1.count)
            }
        }
    }
}
extension Matrix.CRS: CustomStringConvertible {}
public typealias CRS<Element: MutableSparseScalar<Element> & Numeric> = Matrix<Element>.CRS
