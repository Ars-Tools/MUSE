//
//  Graph.swift
//  MUSE
//
//  Created by Kota on 9/16/R7.
//
import Testing
import typealias Dense.MatBuf
@testable import Optimise
@Suite
struct GraphTestCases {
	@Test
	func priorityQueue() {
		var queue = Graph.PriorityQueue<Int, String>()
		queue.insert(element: "A", as: 1)
		#expect(queue.popMin().map(\.1) == "A")
		queue.insert(element: "E", as: 5)
		queue.insert(element: "D", as: 4)
		queue.insert(element: "B", as: 2)
		#expect(queue.popMin().map(\.1) == "B")
		queue.insert(element: "C", as: 3)
		#expect(queue.popMin().map(\.1) == "C")
		#expect(queue.popMin().map(\.1) == "D")
		queue.insert(element: "F", as: 6)
		#expect(queue.popMin().map(\.1) == "E")
		#expect(queue.popMin().map(\.1) == "F")
	}
	@Test
	func djikstraST() {
		let graph = [
			0: [(1, 91), (2, 3), (3, 98), (4, 46), (8, 96), (11, 76)],
			1: [(0, 42), (3, 69), (4, 27), (6, 16), (7, 55), (8, 20), (9, 69), (10, 41)],
			2: [(1, 22), (3, 41), (5, 93), (6, 64), (7, 44), (8, 94), (10, 28), (11, 65)],
			3: [(4, 2), (5, 21), (6, 98), (7, 88)],
			4: [(2, 17), (3, 38), (8, 74), (10, 86)],
			5: [(1, 60), (2, 6), (4, 48), (6, 35), (10, 73), (11, 76)],
			6: [(1, 16), (2, 80), (3, 65), (5, 93)],
			7: [(3, 53), (4, 24), (9, 90), (10, 69), (11, 24)],
			8: [(1, 75), (5, 24), (10, 17)],
			9: [(0, 55), (5, 4), (11, 4)],
			10: [(4, 8), (6, 11)],
			11: [(4, 34), (8, 7)]
		]
		#expect(Graph.Djikstra(source: 4, target: 9, weight: graph.mapValues(Dictionary.init(uniqueKeysWithValues:))).1 == [4, 2, 1, 9])
		#expect(Graph.Djikstra(source: 4, target: 9, weight: graph.mapValues(Dictionary.init(uniqueKeysWithValues:))).map(\.0) == [4, 2, 1, 9])
	}
	@Test(arguments: 4..<9)
	func minCostMatch(n: Int) {
		let rows = repeatElement(n, count: n).map {
			repeatElement(1 ... 4096, count: $0).lazy.map(Int.random(in:))
		}
		let m = MatBuf(rows: rows)
		let p = Graph.Match(table: m)
		#expect(p == Graph.bruteforceAssignment(table: m))
	}
	@Test
	func minCostFlow() {
		let e = Graph.SuccessiveShortestPath(source: "s", target: "t", demand: 4, weight: [
//			1: [2: (30, 3), 3: (60, 9)],
//			2: [3: (40, 5), 4: (50, 7)],
//			3: [4: (20, 8), 5: (50, 6)],
//			4: [5: (60, 7)]
			"s": ["a": (2, 2), "c": (7, 4)],
			"a": ["b": (4, 6), "c": (2, 1)],
			"b": ["t": (7, 2)],
			"c": ["b": (1, 6), "d": (6, 2)],
			"d": ["b": (3, 2), "t": (2, 7)]
		])
		#expect(e["s", default: .init()].reduce(0) { $0 + $1.value } == 4)
		#expect(e.reduce(0) { $0 + $1.value.filter { $0.key == "t" }.reduce(0) { $0 + $1.1 } } == 4)
	}
	@Test
	func listReverseMapAndMinCostFlowEdgeCases() {
		let list = Graph.List(1).appending(2).appending(3)
		#expect(list.forward(map: { $0 * 10 }) == [10, 20, 30])
		#expect(list.reverse(map: { $0 * 10 }) == [30, 20, 10])

		// Unreachable target must terminate cleanly with partial/empty flow instead of infinite loop
		let unreachable = Graph.SuccessiveShortestPath(source: 0, target: 3, demand: 5, weight: [
			0: [1: (2, 1)],
			2: [3: (2, 1)],
		])
		#expect(unreachable.isEmpty)

		// Antiparallel arcs (a -> b and b -> a) with distinct costs and capacities
		let anti = Graph.SuccessiveShortestPath(source: "s", target: "t", demand: 3, weight: [
			"s": ["a": (2, 1), "b": (2, 1)],
			"a": ["b": (2, 1), "t": (1, 10)],
			"b": ["a": (2, 5), "t": (3, 1)],
		])
		let totalOut = anti["s", default: [:]].values.reduce(0, +)
		#expect(totalOut == 3)
		// Optimal sends 2 along s->b->t (cost 4) and 1 along s->a->b->t (cost 3) rather than a->t (cost 11)
		#expect(anti["a"]?["b"] == 1)
		#expect(anti["b"]?["t"] == 3)

		// Negative-cost bipartite assignment must match brute-force optimum
		let negTable = MatBuf<Int>(rows: [
			[-10,  -2,   5,  -1],
			[ -3, -20,  -4,   2],
			[  4,  -1, -15,  -8],
			[ -9,   3,  -2, -12],
		])
		let match = Graph.Match(table: negTable)
		let brute = Graph.bruteforceAssignment(table: negTable)
		let matchCost = match.reduce(0) { $0 + negTable[$1.x, $1.y] }
		let bruteCost = brute.reduce(0) { $0 + negTable[$1.x, $1.y] }
		#expect(match.count == 4)
		#expect(matchCost == bruteCost)
	}
    @Test(arguments: [2, 4, 6, 8, 10, 12])
    func minimumWeightPairing(n: Int) {
        for _ in 0..<16 {
            var rows = Array(
                repeating: Array(
                    repeating: 0,
                    count: n
                ),
                count: n
            )

            // 一般無向グラフなので対称コスト行列を作る。
            for row in 0..<n {
                for col in (row + 1)..<n {
                    let cost = Int.random(
                        in: 1...4096
                    )

                    rows[row][col] = cost
                    rows[col][row] = cost
                }
            }

            let table = MatBuf(rows: rows)

            let result = Graph.Pair(
                table: table
            )

            let expected =
                Graph.bruteforcePairing(
                    table: table
                )

            func totalCost(
                _ pairs: Set<SIMD2<Int>>
            ) -> Int {
                pairs.reduce(0) {
                    $0 + table[$1.x, $1.y]
                }
            }

            // 同率解を考慮して総コストを比較
            #expect(
                totalCost(result)
                ==
                totalCost(expected)
            )

            // n個の頂点からn/2組
            #expect(result.count == n / 2)

            // すべての頂点がちょうど1回現れる
            let vertices = result.flatMap {
                [$0.x, $0.y]
            }

            #expect(vertices.count == n)
            #expect(Set(vertices).count == n)
            #expect(Set(vertices) == Set(0..<n))

            // Pairは上三角形式で返す
            #expect(
                result.allSatisfy {
                    $0.x < $0.y
                }
            )
        }
    }
    @Test
    func maximumBottleneckPairingPrefersBestWorstEdge() {
        let table = MatBuf(rows: [
            [0, 10, 6, 2],
            [10, 0, 2, 6],
            [6, 2, 0, 1],
            [2, 6, 1, 0],
        ])

        #expect(
            Graph.maximumBottleneckPairing(table: table)
            == [SIMD2(0, 2), SIMD2(1, 3)]
        )
    }
    @Test(arguments: [2, 4, 6, 8, 10, 12])
    func maximumBottleneckPairing(n: Int) {
        func bruteForce(
            _ indices: Array<Int>,
            _ table: MatBuf<Int>
        ) -> Int? {
            guard let row = indices.first else {
                return nil
            }

            var candidates = Array(indices.dropFirst())
            var bestWeight: Int?

            for offset in candidates.indices {
                let col = candidates.remove(at: offset)
                let tail = bruteForce(candidates, table)
                let weight = tail.map {
                    min(table[row, col], $0)
                } ?? table[row, col]

                if bestWeight.map({ $0 < weight }) ?? true {
                    bestWeight = weight
                }

                candidates.insert(col, at: offset)
            }

            return bestWeight
        }

        for _ in 0..<16 {
            var rows = Array(
                repeating: Array(
                    repeating: 0,
                    count: n
                ),
                count: n
            )

            for row in 0..<n {
                for col in (row + 1)..<n {
                    let weight = Int.random(
                        in: 1...4096
                    )

                    rows[row][col] = weight
                    rows[col][row] = weight
                }
            }

            let table = MatBuf(rows: rows)
            let result = Graph.maximumBottleneckPairing(
                table: table
            )
            let weight = result.map {
                table[$0.x, $0.y]
            }.min()

            #expect(
                weight
                == bruteForce(Array(0..<n), table)
            )
            #expect(result.count == n / 2)

            let vertices = result.flatMap {
                [$0.x, $0.y]
            }

            #expect(Set(vertices) == Set(0..<n))
            #expect(
                result.allSatisfy {
                    $0.x < $0.y
                }
            )
        }
    }
}
