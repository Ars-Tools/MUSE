//
//  RealElement+DSPTests.swift
//  MUSE
//
//  Unit tests for Polynomial, Chebyshev, Table Lookup, Monotone Cubic Hermite,
//  SIMD Comparison/Logical Masks, Real Special Functions, and PRNG Block Fills.
//

import Darwin
import Testing
import AltVec

@Suite("AltVec RealElement DSP Extensions")
struct RealElementDSPTestCases {

    private static func verifyPolynomialAndChebyshev<T: RealElement>(_: T.Type, tol: Float64) {
        let xsD: [Float64] = [-1.0, -0.75, -0.3, 0.0, 0.15, 0.5, 0.85, 1.0, 0.42, -0.61, 0.99]
        let n = xsD.count
        let xs = xsD.map { T($0) }

        // P(x) = 2*x^3 - 3*x^2 + 0.5*x + 4
        let desc: [T] = [2.0, -3.0, 0.5, 4.0].map { T($0) }
        let asc: [T] = [4.0, 0.5, -3.0, 2.0].map { T($0) }
        var yDesc = [T](repeating: .zero, count: n)
        var yAsc = [T](repeating: .zero, count: n)

        T.EvaluatePolynomial(descendingCoeffs: desc, coeffInc: 1, degree: 3, x: xs, inc: 1, y: &yDesc, inc: 1, length: n)
        T.EvaluatePolynomialAscending(coeffs: asc, coeffInc: 1, degree: 3, x: xs, inc: 1, y: &yAsc, inc: 1, length: n)

        for i in 0..<n {
            let x = xsD[i]
            let ref = ((2.0 * x - 3.0) * x + 0.5) * x + 4.0
            #expect(abs(yDesc[i].float64 - ref) <= tol * max(1.0, abs(ref)))
            #expect(abs(yAsc[i].float64 - ref) <= tol * max(1.0, abs(ref)))
        }

        // Degree 0 edge case
        let c0: [T] = [T(7.25)]
        T.EvaluatePolynomial(descendingCoeffs: c0, coeffInc: 1, degree: 0, x: xs, inc: 1, y: &yDesc, inc: 1, length: n)
        for i in 0..<n {
            #expect(yDesc[i] == T(7.25))
        }

        // Chebyshev Clenshaw: sum_{k=0}^4 c_k T_k(x), tested against exact T_k(cos(theta)) = cos(k * theta)
        let chebCoeffsD: [Float64] = [1.25, -0.75, 0.5, -0.25, 0.125]
        let chebCoeffs = chebCoeffsD.map { T($0) }
        var yCheb = [T](repeating: .zero, count: n)
        T.EvaluateChebyshev(coeffs: chebCoeffs, count: chebCoeffs.count, x: xs, inc: 1, y: &yCheb, inc: 1, length: n)

        for i in 0..<n {
            let x = xs[i].float64
            let theta = Darwin.acos(min(max(x, -1.0), 1.0))
            var ref = 0.0
            for (k, ck) in chebCoeffsD.enumerated() {
                ref += ck * Darwin.cos(Float64(k) * theta)
            }
            #expect(abs(yCheb[i].float64 - ref) <= tol * max(1.0, abs(ref)))
        }

        // Strided Chebyshev check
        var yChebStrided = [T](repeating: T(-99.0), count: n * 2)
        T.EvaluateChebyshev(coeffs: chebCoeffs, count: chebCoeffs.count, x: xs, inc: 1, y: &yChebStrided, inc: 2, length: n)
        for i in 0..<n {
            #expect(abs(yChebStrided[i * 2].float64 - yCheb[i].float64) <= tol)
            #expect(yChebStrided[i * 2 + 1] == T(-99.0))
        }
    }

    private static func verifyTableLookupAndHermiteSpline<T: RealElement>(_: T.Type, tol: Float64) {
        // LinearInterpolate & QuadraticInterpolate on exact quadratic f(k) = k^2
        let tableCount = 16
        let quadTable: [T] = (0..<tableCount).map { T(Float64($0 * $0)) }
        let idxD: [Float64] = [1.0, 1.5, 2.25, 4.75, 8.5, 12.125]
        let idxVec = idxD.map { T($0) }
        var linOut = [T](repeating: .zero, count: idxVec.count)
        var quadOut = [T](repeating: .zero, count: idxVec.count)

        T.LinearInterpolate(table: quadTable, tableLength: tableCount, indices: idxVec, inc: 1, result: &linOut, inc: 1, length: idxVec.count)
        T.QuadraticInterpolate(table: quadTable, tableLength: tableCount, indices: idxVec, inc: 1, result: &quadOut, inc: 1, length: idxVec.count)

        for (i, u) in idxD.enumerated() {
            let k = Int(u)
            let frac = u - Float64(k)
            let linRef = Float64(k * k) + frac * Float64((k + 1) * (k + 1) - k * k)
            #expect(abs(linOut[i].float64 - linRef) <= tol * max(1.0, linRef))
            // Quadratic interpolation is exact on f(u) = u^2 for 1 <= u < M-1!
            #expect(abs(quadOut[i].float64 - (u * u)) <= tol * max(1.0, u * u))
        }

        // LookupPeriodicLinear: 4-sample periodic table [0, 10, 20, 10], testing negative, >1, and wrap-around [0.75, 1.0)
        let wave: [T] = [0.0, 10.0, 20.0, 10.0].map { T($0) }
        let phasesD: [Float64] = [0.0, 0.125, 0.25, 0.5, 0.875, 1.0, -0.125, 2.375, -3.5, -1e-12]
        let phases = phasesD.map { T($0) }
        var waveOut = [T](repeating: .zero, count: phases.count)
        T.LookupPeriodicLinear(table: wave, tableLength: wave.count, phase01: phases, inc: 1, result: &waveOut, inc: 1, length: phases.count)

        for i in 0..<phases.count {
            let p = phases[i].float64
            var u = p - Darwin.floor(p)
            if u >= 1.0 || u < 0.0 { u = 0.0 }
            let pos = u * 4.0
            let i0 = Int(pos) % 4
            let i1 = (i0 + 1) % 4
            let frac = pos - Darwin.floor(pos)
            let w0 = wave[i0].float64
            let w1 = wave[i1].float64
            let ref = w0 + frac * (w1 - w0)
            #expect(abs(waveOut[i].float64 - ref) <= tol * 20.0)
        }

        // Monotone Cubic Hermite (Fritsch–Carlson): monotone step data [0, 0, 1, 1, 3, 3] must NEVER overshoot!
        let stepX: [T] = [0.0, 1.0, 2.0, 3.0, 4.5, 6.0].map { T($0) }
        let stepY: [T] = [0.0, 0.0, 1.0, 1.0, 3.0, 3.0].map { T($0) }
        var slopes = [T](repeating: .zero, count: stepX.count)
        T.ComputeMonotoneCubicSlopes(xs: stepX, ys: stepY, slopes: &slopes, count: stepX.count)

        let queryCount = 65
        let queryX: [T] = (0..<queryCount).map { T(-0.5 + 7.0 * Float64($0) / Float64(queryCount - 1)) }
        var splineY = [T](repeating: .zero, count: queryCount)
        T.EvaluateCubicHermite(xs: stepX, ys: stepY, slopes: slopes, knotCount: stepX.count, x: queryX, inc: 1, y: &splineY, inc: 1, length: queryCount)

        for i in 0..<queryCount {
            let val = splineY[i].float64
            #expect(val >= -tol && val <= 3.0 + tol)
            if i > 0 {
                // Non-decreasing monotonicity across entire domain!
                #expect(splineY[i].float64 + tol >= splineY[i - 1].float64)
            }
        }
        // Exact knot reproduction
        var knotEval = [T](repeating: .zero, count: stepX.count)
        T.EvaluateCubicHermite(xs: stepX, ys: stepY, slopes: slopes, knotCount: stepX.count, x: stepX, inc: 1, y: &knotEval, inc: 1, length: stepX.count)
        for k in 0..<stepX.count {
            #expect(abs(knotEval[k].float64 - stepY[k].float64) <= tol)
        }
    }

    private static func verifySIMDComparisonsAndLogic<T: RealElement>(_: T.Type) {
        // Include > 8 elements + unaligned slice offset + NaN + 0 + negative zero
        let rawA: [Float64] = [99.0, -3.0, -1.0, 0.0, -0.0, 1.5, 2.0, 2.0, 5.0, .nan, -4.0, 7.0, 0.0]
        let rawB: [Float64] = [99.0, -2.0, -1.0, 0.0,  1.0, 1.5, 3.0, 1.0, 5.0, 2.0, -5.0, 7.0, 0.0]
        let aFull = rawA.map { T($0) }
        let bFull = rawB.map { T($0) }
        let len = rawA.count - 1 // 12 elements starting at index 1 (unaligned!)
        var outFull = [T](repeating: T(-1.0), count: rawA.count)

        func checkVV(
            _ op: (UnsafePointer<T>, Int, UnsafePointer<T>, Int, UnsafeMutablePointer<T>, Int, Int) -> Void,
            _ ref: (T, T) -> Bool
        ) {
            aFull.withUnsafeBufferPointer { aBuf in
                bFull.withUnsafeBufferPointer { bBuf in
                    outFull.withUnsafeMutableBufferPointer { oBuf in
                        op(aBuf.baseAddress!.advanced(by: 1), 1,
                           bBuf.baseAddress!.advanced(by: 1), 1,
                           oBuf.baseAddress!.advanced(by: 1), 1,
                           len)
                    }
                }
            }
            #expect(outFull[0] == T(-1.0))
            for i in 1...len {
                let expected: T = ref(aFull[i], bFull[i]) ? T(1.0) : T(0.0)
                #expect(outFull[i] == expected)
            }
        }

        checkVV(T.CompareEQ, ==)
        checkVV(T.CompareNE, !=)
        checkVV(T.CompareLT, <)
        checkVV(T.CompareLE, <=)
        checkVV(T.CompareGT, >)
        checkVV(T.CompareGE, >=)
        checkVV(T.LogicalAnd) { ($0 != .zero) && ($1 != .zero) }
        checkVV(T.LogicalOr)  { ($0 != .zero) || ($1 != .zero) }
        checkVV(T.LogicalXor) { ($0 != .zero) != ($1 != .zero) }

        // Scalar comparisons
        let s = T(1.5)
        var sOut = [T](repeating: .zero, count: aFull.count)
        T.CompareLE(lhs: aFull, inc: 1, scalar: s, out: &sOut, inc: 1, length: aFull.count)
        for i in 0..<aFull.count {
            #expect(sOut[i] == ((aFull[i] <= s) ? T(1.0) : T(0.0)))
        }
        T.CompareGT(lhs: aFull, inc: 1, scalar: s, out: &sOut, inc: 1, length: aFull.count)
        for i in 0..<aFull.count {
            #expect(sOut[i] == ((aFull[i] > s) ? T(1.0) : T(0.0)))
        }
        T.CompareEQ(lhs: aFull, inc: 1, scalar: s, out: &sOut, inc: 1, length: aFull.count)
        for i in 0..<aFull.count {
            #expect(sOut[i] == ((aFull[i] == s) ? T(1.0) : T(0.0)))
        }
        T.CompareNE(lhs: aFull, inc: 1, scalar: s, out: &sOut, inc: 1, length: aFull.count)
        for i in 0..<aFull.count {
            #expect(sOut[i] == ((aFull[i] != s) ? T(1.0) : T(0.0)))
        }
        T.CompareLT(lhs: aFull, inc: 1, scalar: s, out: &sOut, inc: 1, length: aFull.count)
        for i in 0..<aFull.count {
            #expect(sOut[i] == ((aFull[i] < s) ? T(1.0) : T(0.0)))
        }
        T.CompareGE(lhs: aFull, inc: 1, scalar: s, out: &sOut, inc: 1, length: aFull.count)
        for i in 0..<aFull.count {
            #expect(sOut[i] == ((aFull[i] >= s) ? T(1.0) : T(0.0)))
        }

        // LogicalNot
        T.LogicalNot(x: aFull, inc: 1, out: &sOut, inc: 1, length: aFull.count)
        for i in 0..<aFull.count {
            #expect(sOut[i] == ((aFull[i] == .zero) ? T(1.0) : T(0.0)))
        }
    }

    /// Reference integral $I_0(x) = \frac{1}{\pi} \int_0^\pi e^{x \cos\theta} d\theta$ via midpoint rule (spectrally accurate for periodic analytic integrands!).
    private static func referenceBesselI0(_ x: Float64) -> Float64 {
        let M = 128
        let dTheta = Float64.pi / Float64(M)
        var acc = 0.0
        for m in 0..<M {
            let theta = (Float64(m) + 0.5) * dTheta
            acc += Darwin.exp(x * Darwin.cos(theta))
        }
        return acc / Float64(M)
    }

    private static func verifySpecialAndRandom<T: RealElement>(_: T.Type, tol: Float64) {
        let posD: [Float64] = [0.25, 0.5, 1.0, 1.75, 2.5, 4.0, 6.5, 10.0, 14.5]
        let pos = posD.map { T($0) }
        let n = pos.count
        var out1 = [T](repeating: .zero, count: n)
        var out2 = [T](repeating: .zero, count: n)

        // erf + erfc == 1
        T.erf(pos, 1, &out1, 1, n)
        T.erfc(pos, 1, &out2, 1, n)
        for i in 0..<n {
            #expect(abs((out1[i].float64 + out2[i].float64) - 1.0) <= tol)
            #expect(abs(out1[i].float64 - Darwin.erf(pos[i].float64)) <= tol)
        }

        // tgamma & lgamma
        T.tgamma(pos, 1, &out1, 1, n)
        T.lgamma(pos, 1, &out2, 1, n)
        for i in 0..<n {
            let gRef: Float64 = Darwin.tgamma(pos[i].float64)
            let lgRef: Float64 = Darwin.lgamma(pos[i].float64)
            #expect(abs(out1[i].float64 - gRef) <= tol * max(1.0, abs(gRef)))
            #expect(abs(out2[i].float64 - lgRef) <= tol * max(1.0, abs(lgRef)))
        }

        // Cylindrical Bessel J_0, J_1, J_2, Y_0, Y_1, Y_2 (and Wronskian J_1(x)*Y_0(x) - J_0(x)*Y_1(x) = 2 / (pi * x))
        var j0v = [T](repeating: .zero, count: n)
        var j1v = [T](repeating: .zero, count: n)
        var j2v = [T](repeating: .zero, count: n)
        var y0v = [T](repeating: .zero, count: n)
        var y1v = [T](repeating: .zero, count: n)
        var y2v = [T](repeating: .zero, count: n)
        T.j0(pos, 1, &j0v, 1, n)
        T.j1(pos, 1, &j1v, 1, n)
        T.jn(2, pos, 1, &j2v, 1, n)
        T.y0(pos, 1, &y0v, 1, n)
        T.y1(pos, 1, &y1v, 1, n)
        T.yn(2, pos, 1, &y2v, 1, n)
        for i in 0..<n {
            let x = pos[i].float64
            let wronskian = j1v[i].float64 * y0v[i].float64 - j0v[i].float64 * y1v[i].float64
            let expectedWronskian = 2.0 / (Float64.pi * x)
            #expect(abs(wronskian - expectedWronskian) <= tol * 10.0)
            // Recurrence J_2(x) = (2/x)*J_1(x) - J_0(x) and Y_2(x) = (2/x)*Y_1(x) - Y_0(x)
            let j2Rec = (2.0 / x) * j1v[i].float64 - j0v[i].float64
            let y2Rec = (2.0 / x) * y1v[i].float64 - y0v[i].float64
            #expect(abs(j2v[i].float64 - j2Rec) <= tol * 10.0 * max(1.0, abs(j2Rec)))
            #expect(abs(y2v[i].float64 - y2Rec) <= tol * 10.0 * max(1.0, abs(y2Rec)))
        }

        // besselI0 across small, Kaiser (|x| <= 16 SIMD path), transition (20, 24), and asymptotic (30, 50) regimes
        let i0ArgsD: [Float64] = [0.0, -0.5, 1.0, 3.5, -8.6, 12.25, 15.5, 16.0, 20.0, 24.0, 30.0, 50.0]
        let i0Args = i0ArgsD.map { T($0) }
        var i0Out = [T](repeating: .zero, count: i0Args.count)
        T.besselI0(i0Args, 1, &i0Out, 1, i0Args.count)
        for i in 0..<i0Args.count {
            let x = i0Args[i].float64
            let ref = Self.referenceBesselI0(x)
            let relErr = abs(i0Out[i].float64 - ref) / ref
            #expect(relErr <= tol * 4.0)
            #expect(abs(T.besselI0(i0Args[i]).float64 - ref) / ref <= tol * 4.0)
        }

        // PRNG FillUniform01 & FillStandardNormal determinism + moments
        let sampleCount = 2049 // odd count > 512 to exercise multi-chunk + odd tail!
        var uA = [T](repeating: .zero, count: sampleCount)
        var uB = [T](repeating: .zero, count: sampleCount)
        var seed1: UInt64 = 0x1234_5678_9ABC_DEF0
        var seed2: UInt64 = 0x1234_5678_9ABC_DEF0
        T.FillUniform01(state: &seed1, result: &uA, inc: 1, length: sampleCount)
        T.FillUniform01(state: &seed2, result: &uB, inc: 1, length: sampleCount)
        #expect(seed1 == seed2)
        #expect(uA == uB)
        for v in uA {
            #expect(v >= .zero && v < T(1.0))
        }
        let uMean = T.Sum(x: uA, inc: 1, length: sampleCount).float64 / Float64(sampleCount)
        #expect(abs(uMean - 0.5) < 0.03)

        var zA = [T](repeating: .zero, count: sampleCount)
        var zB = [T](repeating: .zero, count: sampleCount)
        var nSeed1: UInt64 = 0xCAFE_BABE_DEAD_BEEF
        var nSeed2: UInt64 = 0xCAFE_BABE_DEAD_BEEF
        T.FillStandardNormal(state: &nSeed1, result: &zA, inc: 1, length: sampleCount)
        T.FillStandardNormal(state: &nSeed2, result: &zB, inc: 1, length: sampleCount)
        #expect(nSeed1 == nSeed2)
        #expect(zA == zB)
        let zMean = T.Sum(x: zA, inc: 1, length: sampleCount).float64 / Float64(sampleCount)
        let zMeanSq = T.SumOfSquares(x: zA, inc: 1, length: sampleCount).float64 / Float64(sampleCount)
        #expect(abs(zMean) < 0.08)
        #expect(abs(zMeanSq - 1.0) < 0.12)
    }

    @Test("Float32 DSP extensions (Polynomial, Chebyshev, Lookup, Hermite, Logic, Special, PRNG)")
    func float32DSPExtensions() {
        Self.verifyPolynomialAndChebyshev(Float32.self, tol: 2e-5)
        Self.verifyTableLookupAndHermiteSpline(Float32.self, tol: 2e-5)
        Self.verifySIMDComparisonsAndLogic(Float32.self)
        Self.verifySpecialAndRandom(Float32.self, tol: 2e-6)
    }

    @Test("Float64 DSP extensions (Polynomial, Chebyshev, Lookup, Hermite, Logic, Special, PRNG)")
    func float64DSPExtensions() {
        Self.verifyPolynomialAndChebyshev(Float64.self, tol: 1e-13)
        Self.verifyTableLookupAndHermiteSpline(Float64.self, tol: 1e-13)
        Self.verifySIMDComparisonsAndLogic(Float64.self)
        Self.verifySpecialAndRandom(Float64.self, tol: 1e-14)
    }
}
