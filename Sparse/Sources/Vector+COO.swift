//
//  Vector+COO.swift
//  MUSE
//
//  Created by Kota on 9/27/25.
//
extension Vector where Element: Numeric {
    @dynamicMemberLookup
    @usableFromInline@frozen package struct COV<COO: Sequence<(Int, Element)> & Sendable> {
        @usableFromInline package typealias U = Element
        @usableFromInline package typealias V = Self
        @usableFromInline package let count: Int
        @usableFromInline package let coo: COO
        @inlinable@usableFromInline
        package init(count: Int, coo: COO) {
            self.count = count
            self.coo = coo
        }
    }
}
extension Vector.COV {
    @inlinable@inline(__always)
    public subscript<R>(dynamicMember lookup: KeyPath<COO, R>) -> R {
        coo[keyPath: lookup]
    }
    @inlinable@inline(__always)
    public subscript<R>(dynamicMember lookup: ReferenceWritableKeyPath<COO, R>) -> R {
        _read {
            yield coo[keyPath: lookup]
        }
        _modify {
            yield &coo[keyPath: lookup]
        }
    }
}
extension Vector.COV: SparseVector {
    @usableFromInline package typealias Element = Element
    @inlinable
    package subscript(position: Int) -> Element {
        coo.first {
            $0 == position && $1 != .zero
        }.map(\.1) ?? .zero
    }
    @usableFromInline
    package subscript(bounds: some RangeExpression<Int>) -> Vector.COV<LazyMapSequence<LazyFilterSequence<LazyMapSequence<COO, Optional<(Int, Element)>>>, (Int, Element)>> {
        let bounds = bounds.relative(to: 0..<count)
        return.init(count: bounds.count, coo: coo.lazy.compactMap {
            switch ($0, $1) {
            case (bounds, .zero):
                    .none
            case (bounds, let v):
                    .some(($0 &- bounds.lowerBound, v))
            default:
                    .none
            }
        })
    }
}
