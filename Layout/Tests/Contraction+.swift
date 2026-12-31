//
//  Concat+.swift
//  MUSE
//
//  Created by Kota on 5/16/R7.
//
import Testing
@testable import Layout
@Suite
struct ContractionTests {
    @Test
    func vecLHS() {
        let ((n, k), ldb, ldc, layout, offset) = MemoryStrategy.rowMajor.contraction(m: 4, y: ([4,5], [1,4]))
        #expect(n == 5)
        #expect(k == 4)
        #expect(ldb == (1, 4))
        #expect(ldc == (5, 1))
        #expect(layout == [5, 1])
        #expect(offset == [.zero])
    }
    @Test
    func vecRHS() {
        let ((m, k), ldb, ldc, layout, offset) = MemoryStrategy.rowMajor.contraction(x: ([4,5], [1,4]), n: 5)
        #expect(m == 4)
        #expect(k == 5)
        #expect(ldb == (1, 4))
        #expect(ldc == (5, 1))
        #expect(layout == [5, 1])
        #expect(offset == [.zero])
    }
    @Test
    func dot1() {
        let ((m, n, k), ldA, ldB, ldC, layout, offset) = MemoryStrategy.columnMajor.contraction(x: ([2,10], [1, 2]),
                                                                                                y: ([10,3], [3, 1]),
                                                                                                order: 1)
        #expect(m == 2)
        #expect(n == 3)
        #expect(k.0 == 10)
        #expect(k.1 == [.zero])
        #expect(ldA == (1, 2))
        #expect(ldB == (3, 1))
        #expect(ldC == (1, 2))
        #expect(layout == [1, 2])
        #expect(offset == [.zero])
    }
    @Test
    func dot2() {
        let ((m, n, k), ldA, ldB, ldC, layout, offset) = MemoryStrategy.columnMajor.contraction(x: ([5,3,10], [1,50, 5]),
                                                                                                y: ([10,3,7], [1,10,30]),
                                                                                                order: 2)
        #expect((m, n) == (5, 7))
        #expect(k.0 * k.1.count == 30)
        #expect(ldA == (1,  5))
        #expect(ldB == (1, 30))
        #expect(ldC == (1,  5))
        #expect(layout == [1, 5])
        #expect(offset == [.zero])
    }
    @Test
    func outer() {
        let ((m, n, k), ldA, ldB, ldC, layout, offset) = MemoryStrategy.columnMajor.contraction(x: ([5], [1]),
                                                                                                y: ([7], [1]),
                                                                                                order: 0)
        #expect(m == 5)
        #expect(n == 7)
        #expect(k.0 == 1)
        #expect(k.1 == [.zero])
        #expect(ldA == (1, 0))
        #expect(ldB == (0, 1))
        #expect(ldC == (1, 5))
        #expect(layout == [1, 5])
        #expect(offset == [.zero])
    }
    @Test
    func duplicateStridesAndSliceStartIndex() {
        // Shape [3, 1, 4] in column-major has strides [1, 3, 3] (duplicate stride 3 on axes 1 and 2!)
        let (sortedPairs, shifts, cap) = shuffle(shape: [3, 1, 4], stride: [1, 3, 3])
        #expect(sortedPairs.map(\.0) == [3, 1, 4])
        #expect(shifts == [1, 3, 3])
        #expect(cap == 12)

        // Broadcast stride [0, 0, 1] and non-zero startIndex ArraySlice
        let fullShape = [99, 2, 1, 5]
        let fullStride = [99, 0, 0, 1]
        let (_, sliceShifts, sliceCap) = shuffle(shape: fullShape.dropFirst(), stride: fullStride.dropFirst())
        #expect(sliceShifts == [1, 2, 2])
        #expect(sliceCap == 10)
    }
}
