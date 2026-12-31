//
//  Graph+MinCostFlow.swift
//  MUSE
//
//  Created by Kota on 9/16/R7.
//
import protocol Accelerate.AccelerateBuffer
import typealias Foundation.KeyPathComparator
import typealias Dense.MatBuf
extension Graph {
    @inlinable
	public static func SuccessiveShortestPath<K: Hashable, F: Numeric & Comparable, C: Numeric & Comparable>(source: K,
																											 target: K,
																											 demand d: F,
																											 weight g: Dictionary<K, Dictionary<K, (F, C)>>) -> Dictionary<K, Dictionary<K, F>> {
		guard .zero < d && source != target else { return .init() }
		var edges = Array<(from: K, to: K, cap: F, cost: C)>()
		var vertices = Set<K>([source, target])
		var hasNegativeCost = false
		for (s, adj) in g {
			vertices.insert(s)
			for (t, (u, v)) in adj where .zero < u {
				vertices.insert(t)
				edges.append((from: s, to: t, cap: u, cost: v))
				if v < .zero {
					hasNegativeCost = true
				}
			}
		}
		guard !edges.isEmpty else { return .init() }

		var flow = Array<F>(repeating: .zero, count: edges.count)
		var pi = Dictionary<K, C>(uniqueKeysWithValues: vertices.lazy.map { ($0, .zero) })

		if hasNegativeCost && vertices.count > 1 {
			for _ in 0..<(vertices.count - 1) {
				var updated = false
				for edge in edges {
					let cand = pi[edge.from, default: .zero] + edge.cost
					if cand < pi[edge.to, default: .zero] {
						pi[edge.to] = cand
						updated = true
					}
				}
				if !updated { break }
			}
		}

		var q = d
		while .zero < q {
			var rCost = Dictionary<K, Dictionary<K, C>>()
			var bestArc = Dictionary<K, Dictionary<K, (id: Int, isForward: Bool, cap: F)>>()

			for (idx, edge) in edges.enumerated() {
				let curFlow = flow[idx]
				let piFrom = pi[edge.from, default: .zero]
				let piTo = pi[edge.to, default: .zero]

				if curFlow < edge.cap {
					let resCap = edge.cap - curFlow
					let lhs = edge.cost + piFrom
					let rc: C = lhs >= piTo ? (lhs - piTo) : .zero
					if let existing = rCost[edge.from]?[edge.to], existing <= rc {
						// Keep lower-cost arc
					} else {
						rCost[edge.from, default: .init()][edge.to] = rc
						bestArc[edge.from, default: .init()][edge.to] = (id: idx, isForward: true, cap: resCap)
					}
				}

				if .zero < curFlow {
					let rhs = piFrom + edge.cost
					let rc: C = piTo >= rhs ? (piTo - rhs) : .zero
					if let existing = rCost[edge.to]?[edge.from], existing <= rc {
						// Keep lower-cost arc
					} else {
						rCost[edge.to, default: .init()][edge.from] = rc
						bestArc[edge.to, default: .init()][edge.from] = (id: idx, isForward: false, cap: curFlow)
					}
				}
			}

			let (score, route) = Graph.Djikstra(source: source, target: target, weight: rCost)
			guard route.count >= 2 else { break }

			let maxDist = score.values.max() ?? .zero
			for v in vertices {
				if let dist = score[v] {
					pi[v, default: .zero] += dist
				} else {
					pi[v, default: .zero] += maxDist
				}
			}

			let limit = zip(route.dropLast(), route.dropFirst()).reduce(q) { acc, step in
				guard let arc = bestArc[step.0]?[step.1] else { return .zero }
				return min(acc, arc.cap)
			}
			guard .zero < limit else { break }

			for (s, t) in zip(route.dropLast(), route.dropFirst()) {
				guard let arc = bestArc[s]?[t] else { continue }
				if arc.isForward {
					flow[arc.id] += limit
				} else {
					flow[arc.id] -= limit
				}
			}
			q -= limit
		}

		var result = Dictionary<K, Dictionary<K, F>>()
		for (idx, edge) in edges.enumerated() where flow[idx] != .zero {
			result[edge.from, default: .init()][edge.to] = flow[idx]
		}
		return result
	}
}
extension Graph {
    @inlinable
	public static func Match<Element: Numeric & Comparable>(table: MatBuf<Element>) -> Set<SIMD2<Int>> {
		precondition(table.rows == table.cols, "table should be square")
		let n = max(table.rows, table.cols)
		let s = 2 * n + 0
		let t = 2 * n + 1
		let e = (0..<n).reduce(into: [s: Dictionary<Int, (Int, Element)>(uniqueKeysWithValues: repeatElement(Element.zero, count: n).enumerated().lazy.map { ($0, (1, $1)) })]) {
			$0[$1] = .init(uniqueKeysWithValues: table[$1, 0...].enumerated().lazy.map { ($0 + n, (1, $1)) })
			$0[$1+n] = .init(dictionaryLiteral: (t, (1, .zero)))
		}
		let f = SuccessiveShortestPath(source: s,
									   target: t,
									   demand: n,
									   weight: e)
		return.init((0..<n).compactMap { k in
			f[k].flatMap { $0.sorted(using: KeyPathComparator(\.value)).first }.map { .init(k, $0.key - n) }
		})
	}
}
extension Graph {
	@inlinable@inline(__always)@_transparent
	public static func bruteforceAssignment<Element: Numeric & Comparable>(table: MatBuf<Element>) -> Set<SIMD2<Int>> {
		func permutation(head: Array<Int>, tail: Set<Int>) -> Array<Int> {
			tail.lazy.map {
				permutation(head: head + [$0], tail: tail.subtracting([$0]))
			}.min {
				$0.enumerated().reduce(Element.zero) {
					$0 + table[$1.0, $1.1]
				}
				<
				$1.enumerated().reduce(Element.zero) {
					$0 + table[$1.0, $1.1]
				}
			} ?? head
		}
		precondition(table.rows == table.cols, "table should be square")
		let n = max(table.rows, table.cols)
		return.init(permutation(head: .init(), tail: .init(0..<n)).enumerated().lazy.map(SIMD2<Int>.init(x:y:)))
	}

}
