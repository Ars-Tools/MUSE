//
//  SpecialTests.swift
//  MUSE
//
//  Unit tests for SphericalHarmonics, SHRotation, and SphericalBessel.
//

import Darwin
import simd
import Testing
import Numerics
import Special

@Suite("MUSE.Special Tests")
struct SpecialTests {

    // MARK: - Gauss–Legendre Quadrature Helper on [-1, 1]

    /// Computes N-point Gauss–Legendre nodes and weights on [-1, 1] via Newton–Raphson on P_N(x).
    private static func gaussLegendre(order N: Int) -> (nodes: [Float64], weights: [Float64]) {
        var nodes = [Float64](repeating: 0.0, count: N)
        var weights = [Float64](repeating: 0.0, count: N)
        let half = (N + 1) / 2
        let fn = Float64(N)

        for i in 0..<half {
            var x = Darwin.cos(.pi * (Float64(i) + 0.75) / (fn + 0.5))
            var dp = 0.0
            for _ in 0..<64 {
                var p0 = 1.0
                var p1 = x
                if N >= 2 {
                    for k in 2...N {
                        let fk = Float64(k)
                        let p2 = ((2.0 * fk - 1.0) * x * p1 - (fk - 1.0) * p0) / fk
                        p0 = p1
                        p1 = p2
                    }
                }
                // P_N'(x) = N (x P_N(x) - P_{N-1}(x)) / (x^2 - 1)
                dp = fn * (x * p1 - p0) / (x * x - 1.0)
                let dx = -p1 / dp
                x += dx
                if abs(dx) <= 1e-16 { break }
            }
            let w = 2.0 / ((1.0 - x * x) * dp * dp)
            nodes[i] = -x
            nodes[N - 1 - i] = x
            weights[i] = w
            weights[N - 1 - i] = w
        }
        return (nodes, weights)
    }

    // MARK: - 1. Spherical Harmonics Orthonormality over S^2

    @Test("Orthonormality of real and complex spherical harmonics over S^2 (degrees 0...6)")
    func sphericalHarmonicsOrthonormality() {
        let L = 6
        let count = SphericalHarmonics.componentCount(maxDegree: L)

        // Exact for polynomial degree <= 2*16 - 1 = 31 (we need 2*L = 12) and azimuth <= 27
        let nZ = 16
        let nPhi = 28
        let (zNodes, zWeights) = Self.gaussLegendre(order: nZ)
        let dPhi = (2.0 * Float64.pi) / Float64(nPhi)

        var gramRealNoCS = [Float64](repeating: 0.0, count: count * count)
        var gramRealCS = [Float64](repeating: 0.0, count: count * count)
        var gramComplexCS = [Complex128](repeating: .zero, count: count * count)
        var gramSN3D = [Float64](repeating: 0.0, count: count * count)

        for iz in 0..<nZ {
            let z = zNodes[iz]
            let wz = zWeights[iz]
            let rxy = Darwin.sqrt(max(0.0, 1.0 - z * z))
            for ip in 0..<nPhi {
                let phi = Float64(ip) * dPhi
                let dir = SIMD3<Float64>(rxy * Darwin.cos(phi), rxy * Darwin.sin(phi), z)
                let dOmega = wz * dPhi

                let yRealNoCS = SphericalHarmonics.evaluateReal(
                    maxDegree: L,
                    direction: dir,
                    normalization: .orthonormal,
                    condonShortley: false
                )
                let yRealCS = SphericalHarmonics.evaluateReal(
                    maxDegree: L,
                    direction: dir,
                    normalization: .orthonormal,
                    condonShortley: true
                )
                let ySN3D = SphericalHarmonics.evaluateReal(
                    maxDegree: L,
                    direction: dir,
                    normalization: .sn3d,
                    condonShortley: false
                )
                let yComplex = SphericalHarmonics.evaluateComplex(
                    maxDegree: L,
                    direction: dir,
                    normalization: .orthonormal,
                    condonShortley: true
                )

                for i in 0..<count {
                    for j in 0..<count {
                        let idx = i * count + j
                        gramRealNoCS[idx] += dOmega * yRealNoCS[i] * yRealNoCS[j]
                        gramRealCS[idx] += dOmega * yRealCS[i] * yRealCS[j]
                        gramSN3D[idx] += dOmega * ySN3D[i] * ySN3D[j]
                        gramComplexCS[idx] = gramComplexCS[idx] + (yComplex[i] * yComplex[j].conj) * dOmega
                    }
                }
            }
        }

        for i in 0..<count {
            let (li, _) = SphericalHarmonics.degreeAndOrder(acnIndex: i)
            let expectedSN3DDiag = (4.0 * Float64.pi) / Float64(2 * li + 1)
            for j in 0..<count {
                let idx = i * count + j
                let expected: Float64 = (i == j) ? 1.0 : 0.0
                #expect(abs(gramRealNoCS[idx] - expected) < 1e-12)
                #expect(abs(gramRealCS[idx] - expected) < 1e-12)

                let expectedSN3D: Float64 = (i == j) ? expectedSN3DDiag : 0.0
                #expect(abs(gramSN3D[idx] - expectedSN3D) < 1e-12)

                let expectedC = Complex128(real: expected, imag: 0.0)
                #expect((gramComplexCS[idx] - expectedC).magnitude < 1e-12)
            }
        }
    }

    // MARK: - 2. Addition Theorem & High-Degree Stability (L >= 32)

    @Test("Spherical harmonic addition theorem (real & complex) and high-degree stability up to L = 36")
    func additionTheoremAndHighDegreeStability() {
        let L = 36
        let pairs: [(SIMD3<Float64>, SIMD3<Float64>)] = [
            (
                simd_normalize(SIMD3<Float64>(0.37, -0.61, 0.70)),
                simd_normalize(SIMD3<Float64>(-0.52, 0.29, 0.80))
            ),
            (
                simd_normalize(SIMD3<Float64>(0.91, 0.41, -0.05)),
                simd_normalize(SIMD3<Float64>(-0.18, -0.83, -0.53))
            ),
            (
                SIMD3<Float64>(0.0, 0.0, 1.0),
                simd_normalize(SIMD3<Float64>(0.44, -0.77, -0.46))
            )
        ]

        for (u, v) in pairs {
            let cosGamma = min(1.0, max(-1.0, simd_dot(u, v)))
            let pVals = SphericalHarmonics.evaluateLegendreP(maxDegree: L, x: cosGamma)

            let yRealU = SphericalHarmonics.evaluateReal(maxDegree: L, direction: u, normalization: .orthonormal, condonShortley: false)
            let yRealV = SphericalHarmonics.evaluateReal(maxDegree: L, direction: v, normalization: .orthonormal, condonShortley: false)

            let yRealCSU = SphericalHarmonics.evaluateReal(maxDegree: L, direction: u, normalization: .orthonormal, condonShortley: true)
            let yRealCSV = SphericalHarmonics.evaluateReal(maxDegree: L, direction: v, normalization: .orthonormal, condonShortley: true)

            let yCompU = SphericalHarmonics.evaluateComplex(maxDegree: L, direction: u, normalization: .orthonormal, condonShortley: true)
            let yCompV = SphericalHarmonics.evaluateComplex(maxDegree: L, direction: v, normalization: .orthonormal, condonShortley: true)

            // Verify consistency between spherical angle overload and Cartesian direction overload
            let (thetaU, phiU) = SphericalHarmonics.sphericalAngles(direction: u)
            let yRealAnglesU = SphericalHarmonics.evaluateReal(
                maxDegree: L,
                theta: thetaU,
                phi: phiU,
                normalization: .orthonormal,
                condonShortley: false
            )
            let yCompAnglesU = SphericalHarmonics.evaluateComplex(
                maxDegree: L,
                theta: thetaU,
                phi: phiU,
                normalization: .orthonormal,
                condonShortley: true
            )
            for idx in 0..<SphericalHarmonics.componentCount(maxDegree: L) {
                #expect(abs(yRealU[idx] - yRealAnglesU[idx]) < 1e-12)
                #expect((yCompU[idx] - yCompAnglesU[idx]).magnitude < 1e-12)
            }

            for l in 0...L {
                let expected = (Float64(2 * l + 1) / (4.0 * .pi)) * pVals[l]
                var sumReal = 0.0
                var sumRealCS = 0.0
                var sumComplex = Complex128.zero
                var normSquaredU = 0.0

                for m in -l...l {
                    let idx = SphericalHarmonics.acnIndex(degree: l, order: m)
                    sumReal += yRealU[idx] * yRealV[idx]
                    sumRealCS += yRealCSU[idx] * yRealCSV[idx]
                    sumComplex = sumComplex + yCompU[idx] * yCompV[idx].conj
                    normSquaredU += yRealU[idx] * yRealU[idx]
                }

                #expect(abs(sumReal - expected) < 1e-12)
                #expect(abs(sumRealCS - expected) < 1e-12)
                #expect(abs(sumComplex.real - expected) < 1e-12)
                #expect(abs(sumComplex.imag) < 1e-12)
                #expect(normSquaredU.isFinite && abs(normSquaredU - Float64(2 * l + 1) / (4.0 * .pi)) < 1e-12)
            }
        }
    }

    // MARK: - 3. Exact 3D Real SH Rotation Covariance

    @Test("Exact 3D SH rotation covariance up to L = 5 across .orthonormal, .n3d, and .sn3d")
    func sphericalHarmonicsRotationCovariance() {
        let L = 5
        let quaternions: [simd_quatd] = [
            simd_quatd(angle: 1.13, axis: simd_normalize(SIMD3<Float64>(0.53, -0.71, 0.46))),
            simd_quatd(angle: -2.41, axis: simd_normalize(SIMD3<Float64>(-0.31, 0.44, -0.84))),
            simd_quatd(angle: 0.79, axis: simd_normalize(SIMD3<Float64>(0.82, 0.39, 0.42)))
        ]
        let directions: [SIMD3<Float64>] = [
            simd_normalize(SIMD3<Float64>(0.29, -0.67, 0.68)),
            simd_normalize(SIMD3<Float64>(-0.76, 0.19, -0.62)),
            simd_normalize(SIMD3<Float64>(0.51, 0.85, -0.12)),
            SIMD3<Float64>(0.0, 0.0, 1.0)
        ]

        for q in quaternions {
            let R = simd_matrix3x3(q)

            for norm in SHNormalization.allCases {
                for cs in [false, true] {
                    let shRot = SHRotation(maxDegree: L, rotation: R, normalization: norm, condonShortley: cs)
                    let shRotQuat = SHRotation(maxDegree: L, quaternion: q, normalization: norm, condonShortley: cs)

                    for u in directions {
                        let ru = R * u
                        let yU = SphericalHarmonics.evaluateReal(
                            maxDegree: L,
                            direction: u,
                            normalization: norm,
                            condonShortley: cs
                        )
                        let yRU = SphericalHarmonics.evaluateReal(
                            maxDegree: L,
                            direction: ru,
                            normalization: norm,
                            condonShortley: cs
                        )

                        let rotatedPrecomputed = shRot.apply(yU)
                        let rotatedQuat = shRotQuat.apply(yU)
                        let rotatedOneShot = SHRotation.rotate(
                            maxDegree: L,
                            rotation: R,
                            normalization: norm,
                            condonShortley: cs,
                            coefficients: yU
                        )
                        let backRotated = shRot.apply(yRU, transpose: true)

                        for i in 0..<yU.count {
                            #expect(abs(rotatedPrecomputed[i] - yRU[i]) < 1e-12)
                            #expect(abs(rotatedQuat[i] - yRU[i]) < 1e-12)
                            #expect(abs(rotatedOneShot[i] - yRU[i]) < 1e-12)
                            #expect(abs(backRotated[i] - yU[i]) < 1e-12)
                        }
                    }
                }
            }
        }

        // Also test group composition M(R2 * R1) == M(R2) * M(R1) and in-place update()
        let q1 = quaternions[0]
        let q2 = quaternions[1]
        let r1 = simd_matrix3x3(q1)
        let r2 = simd_matrix3x3(q2)
        let m1 = SHRotation(maxDegree: L, rotation: r1)
        var m2 = SHRotation(maxDegree: L, rotation: r1)
        m2.update(rotation: r2)
        let m12 = SHRotation(maxDegree: L, rotation: r2 * r1)

        let coeffs = (0..<SphericalHarmonics.componentCount(maxDegree: L)).map { i in
            Darwin.sin(Float64(i + 1) * 1.37)
        }
        let lhs = m12.apply(coeffs)
        let rhs = m2.apply(m1.apply(coeffs))
        for i in 0..<coeffs.count {
            #expect(abs(lhs[i] - rhs[i]) < 1e-12)
        }
    }

    // MARK: - 4. Spherical Bessel, Neumann & Hankel Closed-Form, Wronskian & Small-z Tests

    /// Exact closed-form spherical Bessel j_l(z) and y_l(z) for l = 0, 1, 2, 3 (complex arithmetic).
    private static func closedFormBesselJY(z: Complex128) -> (j: [Complex128], y: [Complex128]) {
        let one = Complex128(real: 1.0, imag: 0.0)
        let sinZ = Complex128(
            real: Darwin.sin(z.real) * Darwin.cosh(z.imag),
            imag: Darwin.cos(z.real) * Darwin.sinh(z.imag)
        )
        let cosZ = Complex128(
            real: Darwin.cos(z.real) * Darwin.cosh(z.imag),
            imag: -Darwin.sin(z.real) * Darwin.sinh(z.imag)
        )
        let z2 = z * z
        let z3 = z2 * z
        let z4 = z2 * z2

        // l = 0: sin(z)/z, -cos(z)/z
        let j0 = sinZ / z
        let y0 = -(cosZ / z)

        // l = 1: sin(z)/z^2 - cos(z)/z, -cos(z)/z^2 - sin(z)/z
        let j1 = sinZ / z2 - cosZ / z
        let y1 = -(cosZ / z2) - sinZ / z

        // l = 2: (3/z^2 - 1) sin(z)/z - 3 cos(z)/z^2
        let three = Complex128(real: 3.0, imag: 0.0)
        let fifteen = Complex128(real: 15.0, imag: 0.0)
        let six = Complex128(real: 6.0, imag: 0.0)

        let j2 = (three / z2 - one) * (sinZ / z) - (three * cosZ) / z2
        let y2 = -((three / z2 - one) * (cosZ / z)) - (three * sinZ) / z2

        // l = 3: (15/z^3 - 6/z) sin(z)/z - (15/z^2 - 1) cos(z)/z
        let j3 = (fifteen / z4 - six / z2) * sinZ - (fifteen / z3 - one / z) * cosZ
        let y3 = -((fifteen / z4 - six / z2) * cosZ) - (fifteen / z3 - one / z) * sinZ

        return ([j0, j1, j2, j3], [y0, y1, y2, y3])
    }

    @Test("Spherical Bessel, Neumann & Hankel closed-form accuracy for l = 0...3 (real and complex z = 2.3 + 0.7i)")
    func sphericalBesselClosedFormAccuracy() {
        // 1. Real arguments
        for x in [0.65, 2.3, Float64.pi, 6.4] {
            let res = SphericalBessel.evaluate(maxDegree: 3, z: x)
            let zc = Complex128(real: x, imag: 0.0)
            let (jRef, yRef) = Self.closedFormBesselJY(z: zc)

            for l in 0...3 {
                #expect(abs(res.j[l] - jRef[l].real) < 1e-13 * max(1.0, abs(jRef[l].real)))
                #expect(abs(res.y[l] - yRef[l].real) < 1e-13 * max(1.0, abs(yRef[l].real)))

                let h1Ref = Complex128(real: jRef[l].real, imag: yRef[l].real)
                let h2Ref = Complex128(real: jRef[l].real, imag: -yRef[l].real)
                #expect((res.h1[l] - h1Ref).magnitude < 1e-13 * max(1.0, h1Ref.magnitude))
                #expect((res.h2[l] - h2Ref).magnitude < 1e-13 * max(1.0, h2Ref.magnitude))

                // Analytical derivative f_l'(x) = f_{l-1}(x) - (l + 1)/x f_l(x)
                let jpExpected: Float64 = (l == 0)
                    ? -jRef[1].real
                    : (jRef[l - 1].real - Float64(l + 1) / x * jRef[l].real)
                let ypExpected: Float64 = (l == 0)
                    ? -yRef[1].real
                    : (yRef[l - 1].real - Float64(l + 1) / x * yRef[l].real)
                let h1pExpected = Complex128(real: jpExpected, imag: ypExpected)
                let h2pExpected = Complex128(real: jpExpected, imag: -ypExpected)
                #expect(abs(res.jPrime[l] - jpExpected) < 1e-13 * max(1.0, abs(jpExpected)))
                #expect(abs(res.yPrime[l] - ypExpected) < 1e-13 * max(1.0, abs(ypExpected)))
                #expect((res.h1Prime[l] - h1pExpected).magnitude < 1e-13 * max(1.0, h1pExpected.magnitude))
                #expect((res.h2Prime[l] - h2pExpected).magnitude < 1e-13 * max(1.0, h2pExpected.magnitude))
            }
        }

        // 2. Complex arguments (specifically z = 2.3 + 0.7i, plus damped upper/lower half-plane points)
        let complexPoints: [Complex128] = [
            Complex128(real: 2.3, imag: 0.7),
            Complex128(real: 0.45, imag: -0.35),
            Complex128(real: 2.3, imag: 4.5),
            Complex128(real: 2.3, imag: -4.5)
        ]

        for z in complexPoints {
            let res = SphericalBessel.evaluate(maxDegree: 3, z: z)
            let (jRef, yRef) = Self.closedFormBesselJY(z: z)
            let iUnit = Complex128.I

            for l in 0...3 {
                let scaleJ = max(1.0, jRef[l].magnitude)
                let scaleY = max(1.0, yRef[l].magnitude)
                #expect((res.j[l] - jRef[l]).magnitude < 1e-12 * scaleJ)
                #expect((res.y[l] - yRef[l]).magnitude < 1e-12 * scaleY)

                let h1Ref = jRef[l] + iUnit * yRef[l]
                let h2Ref = jRef[l] - iUnit * yRef[l]
                let scaleH1 = max(1.0, h1Ref.magnitude)
                let scaleH2 = max(1.0, h2Ref.magnitude)
                #expect((res.h1[l] - h1Ref).magnitude < 1e-12 * scaleH1)
                #expect((res.h2[l] - h2Ref).magnitude < 1e-12 * scaleH2)

                let jpExpected: Complex128 = (l == 0)
                    ? -jRef[1]
                    : (jRef[l - 1] - (jRef[l] / z) * Float64(l + 1))
                let ypExpected: Complex128 = (l == 0)
                    ? -yRef[1]
                    : (yRef[l - 1] - (yRef[l] / z) * Float64(l + 1))
                let h1pExpected = jpExpected + iUnit * ypExpected
                let h2pExpected = jpExpected - iUnit * ypExpected

                #expect((res.jPrime[l] - jpExpected).magnitude < 1e-12 * max(1.0, jpExpected.magnitude))
                #expect((res.yPrime[l] - ypExpected).magnitude < 1e-12 * max(1.0, ypExpected.magnitude))
                #expect((res.h1Prime[l] - h1pExpected).magnitude < 1e-12 * max(1.0, h1pExpected.magnitude))
                #expect((res.h2Prime[l] - h2pExpected).magnitude < 1e-12 * max(1.0, h2pExpected.magnitude))
            }
        }
    }

    @Test("Spherical Bessel Wronskian identity j_l y_l' - j_l' y_l = 1/z^2 up to high degree (Miller downward regime)")
    func sphericalBesselWronskianAndMillerStability() {
        let maxDegree = 18

        // Real arguments (both small |z| <= 1 and moderate |z| < maxDegree so l > |z| enters deep evanescent Miller regime)
        for x in [0.4, 1.7, 2.3, 5.2] {
            let res = SphericalBessel.evaluate(maxDegree: maxDegree, z: x)
            let expectedWronskian = 1.0 / (x * x)
            for l in 0...maxDegree {
                let wronskian = res.j[l] * res.yPrime[l] - res.jPrime[l] * res.y[l]
                // Relative error check (since individual terms have |j_l| ~ x^l/(2l+1)!! and |y_l'| ~ (2l+1)!!/x^{l+2},
                // their product is O(1/x^2) WITHOUT cancellation when Miller j_l is accurate!)
                let relErr = abs(wronskian - expectedWronskian) / abs(expectedWronskian)
                #expect(relErr < 1e-12)
            }
        }

        // Complex arguments (z = 2.3 + 0.7i, 2.3 - 0.7i, 0.4 + 0.25i)
        let complexZs: [Complex128] = [
            Complex128(real: 0.4, imag: 0.25),
            Complex128(real: 2.3, imag: 0.7),
            Complex128(real: 2.3, imag: -0.7)
        ]
        let one = Complex128(real: 1.0, imag: 0.0)
        for z in complexZs {
            let res = SphericalBessel.evaluate(maxDegree: maxDegree, z: z)
            let expectedW = one / (z * z)
            let expectedH1W = Complex128.I / (z * z)
            let expectedH2W = -expectedH1W
            for l in 0...maxDegree {
                let wJY = res.j[l] * res.yPrime[l] - res.jPrime[l] * res.y[l]
                let relErrJY = (wJY - expectedW).magnitude / expectedW.magnitude
                #expect(relErrJY < 1e-12)

                let wJH1 = res.j[l] * res.h1Prime[l] - res.jPrime[l] * res.h1[l]
                let relErrJH1 = (wJH1 - expectedH1W).magnitude / expectedH1W.magnitude
                #expect(relErrJH1 < 1e-12)

                let wJH2 = res.j[l] * res.h2Prime[l] - res.jPrime[l] * res.h2[l]
                let relErrJH2 = (wJH2 - expectedH2W).magnitude / expectedH2W.magnitude
                #expect(relErrJH2 < 1e-12)
            }
        }

        // Strongly Laplace-damped half-planes: decaying Hankel branch has O(1) Wronskian conditioning
        let zUpper = Complex128(real: 2.3, imag: 6.0)
        let resUpper = SphericalBessel.evaluate(maxDegree: maxDegree, z: zUpper)
        let expectedUpperW = Complex128.I / (zUpper * zUpper)
        for l in 0...maxDegree {
            let wJH1 = resUpper.j[l] * resUpper.h1Prime[l] - resUpper.jPrime[l] * resUpper.h1[l]
            #expect((wJH1 - expectedUpperW).magnitude / expectedUpperW.magnitude < 1e-12)
        }

        let zLower = Complex128(real: 2.3, imag: -6.0)
        let resLower = SphericalBessel.evaluate(maxDegree: maxDegree, z: zLower)
        let expectedLowerW = -(Complex128.I / (zLower * zLower))
        for l in 0...maxDegree {
            let wJH2 = resLower.j[l] * resLower.h2Prime[l] - resLower.jPrime[l] * resLower.h2[l]
            #expect((wJH2 - expectedLowerW).magnitude / expectedLowerW.magnitude < 1e-12)
        }
    }

    @Test("Spherical Bessel small-z limit z -> 0 (exact z = 0 and asymptotic z -> 0)")
    func sphericalBesselSmallZLimit() {
        let L = 10

        // Exact z = 0 (real)
        let zeroReal = SphericalBessel.evaluate(maxDegree: L, z: 0.0)
        #expect(zeroReal.j[0] == 1.0)
        #expect(zeroReal.jPrime[0] == 0.0)
        #expect(abs(zeroReal.jPrime[1] - (1.0 / 3.0)) < 1e-15)
        for l in 1...L {
            #expect(zeroReal.j[l] == 0.0)
            if l >= 2 {
                #expect(zeroReal.jPrime[l] == 0.0)
            }
        }

        // Exact z = 0 (complex)
        let zeroComplex = SphericalBessel.evaluate(maxDegree: L, z: Complex128.zero)
        #expect(zeroComplex.j[0] == Complex128(real: 1.0, imag: 0.0))
        #expect(zeroComplex.jPrime[0] == Complex128.zero)
        #expect((zeroComplex.jPrime[1] - Complex128(real: 1.0 / 3.0, imag: 0.0)).magnitude < 1e-15)
        for l in 1...L {
            #expect(zeroComplex.j[l] == Complex128.zero)
            if l >= 2 {
                #expect(zeroComplex.jPrime[l] == Complex128.zero)
            }
        }

        // Asymptotic small z = 1e-7 (real and complex)
        let eps = 1e-7
        let tinyReal = SphericalBessel.evaluate(maxDegree: L, z: eps)
        #expect(abs(tinyReal.j[0] - (1.0 - eps * eps / 6.0)) < 1e-15)
        #expect(abs(tinyReal.jPrime[0] - (-eps / 3.0)) < 1e-15)
        #expect(abs(tinyReal.jPrime[1] - (1.0 / 3.0)) < 1e-13)

        var doubleFact = 1.0 // (2l + 1)!!
        var epsPow = 1.0
        for l in 1...L {
            doubleFact *= Float64(2 * l + 1)
            epsPow *= eps
            let leading = epsPow / doubleFact
            let relErr = abs(tinyReal.j[l] - leading) / leading
            #expect(relErr < 1e-12)
        }

        let zTiny = Complex128(real: 3e-7, imag: -2e-7)
        let tinyComp = SphericalBessel.evaluate(maxDegree: 4, z: zTiny)
        #expect((tinyComp.j[0] - (Complex128(real: 1.0, imag: 0.0) - (zTiny * zTiny) / 6.0)).magnitude < 1e-15)
        #expect((tinyComp.jPrime[1] - Complex128(real: 1.0 / 3.0, imag: 0.0)).magnitude < 1e-12)
    }

    @Test("AmbiX ACN/SN3D channel polarity, scalar Bessel helpers, and in-place pointer rotation")
    func ambixConventionsAndPointerAPIs() {
        let dir = simd_normalize(SIMD3<Float64>(0.42, -0.58, 0.697))
        let sn3d = SphericalHarmonics.evaluateReal(maxDegree: 1, direction: dir, normalization: .sn3d, condonShortley: false)
        // AmbiX FOA: ACN 0 = W = 1, ACN 1 = Y = y, ACN 2 = Z = z, ACN 3 = X = x
        #expect(abs(sn3d[0] - 1.0) < 1e-15)
        #expect(abs(sn3d[1] - dir.y) < 1e-15)
        #expect(abs(sn3d[2] - dir.z) < 1e-15)
        #expect(abs(sn3d[3] - dir.x) < 1e-15)

        // Check standalone Legendre P_l(x)
        let x = -0.37
        let pBatch = SphericalHarmonics.evaluateLegendreP(maxDegree: 8, x: x)
        for l in 0...8 {
            #expect(abs(SphericalHarmonics.legendreP(degree: l, x: x) - pBatch[l]) < 1e-15)
        }

        // Check in-place pointer rotation (input == output)
        let L = 4
        let q = simd_quatd(angle: 0.93, axis: simd_normalize(SIMD3<Float64>(-0.4, 0.7, 0.59)))
        var inPlaceA = SphericalHarmonics.evaluateReal(maxDegree: L, direction: dir, normalization: .n3d)
        var inPlaceB = inPlaceA
        let expected = SHRotation.rotate(maxDegree: L, quaternion: q, normalization: .n3d, coefficients: inPlaceA)

        let rot = SHRotation(maxDegree: L, quaternion: q, normalization: .n3d)
        inPlaceA.withUnsafeMutableBufferPointer { buf in
            rot.apply(input: buf.baseAddress!, output: buf.baseAddress!)
        }
        inPlaceB.withUnsafeMutableBufferPointer { buf in
            SHRotation.rotate(
                maxDegree: L,
                quaternion: q,
                normalization: .n3d,
                input: buf.baseAddress!,
                output: buf.baseAddress!
            )
        }
        for i in 0..<expected.count {
            #expect(abs(inPlaceA[i] - expected[i]) < 1e-14)
            #expect(abs(inPlaceB[i] - expected[i]) < 1e-14)
        }

        // Check scalar Bessel helpers match batch evaluate
        let zr = 3.1
        let batchR = SphericalBessel.evaluate(maxDegree: 5, z: zr)
        #expect(abs(SphericalBessel.j(degree: 5, z: zr) - batchR.j[5]) < 1e-15)
        #expect(abs(SphericalBessel.y(degree: 5, z: zr) - batchR.y[5]) < 1e-15)
        #expect((SphericalBessel.h1(degree: 5, z: zr) - batchR.h1[5]).magnitude < 1e-15)
        #expect((SphericalBessel.h2(degree: 5, z: zr) - batchR.h2[5]).magnitude < 1e-15)

        let zc = Complex128(real: 2.3, imag: 0.7)
        let batchC = SphericalBessel.evaluate(maxDegree: 5, z: zc)
        #expect((SphericalBessel.j(degree: 5, z: zc) - batchC.j[5]).magnitude < 1e-15)
        #expect((SphericalBessel.y(degree: 5, z: zc) - batchC.y[5]).magnitude < 1e-15)
        #expect((SphericalBessel.h1(degree: 5, z: zc) - batchC.h1[5]).magnitude < 1e-15)
        #expect((SphericalBessel.h2(degree: 5, z: zc) - batchC.h2[5]).magnitude < 1e-15)
    }

    @Test("Surface gradients realBasisAndGradient, direction(from:), fromQuaternion, and fromEulerZYZ")
    func surfaceGradientsAndRotationBuilders() {
        // 1. Verify direction(from:)
        let raw = SIMD3<Float64>(3.0, -4.0, 12.0) // length = 13
        let unit = SphericalHarmonics.direction(from: raw)
        #expect(simd_length(unit - raw / 13.0) < 1e-15)
        #expect(SphericalHarmonics.direction(from: .zero) == SIMD3<Float64>(0.0, 0.0, 1.0))

        // 2. Verify realBasisAndGradient tangentiality, gradient addition theorem, and pole regularity
        let L = 8
        let testDirs: [SIMD3<Float64>] = [
            SphericalHarmonics.direction(from: SIMD3<Float64>(0.37, -0.61, 0.70)),
            SphericalHarmonics.direction(from: SIMD3<Float64>(-0.82, 0.25, -0.51)),
            SIMD3<Float64>(0.0, 0.0, 1.0),
            SIMD3<Float64>(0.0, 0.0, -1.0)
        ]

        for u in testDirs {
            let expectedVals = SphericalHarmonics.evaluateReal(
                maxDegree: L,
                direction: u,
                normalization: .orthonormal,
                condonShortley: false
            )
            let (vals, grads) = SphericalHarmonics.realBasisAndGradient(
                maxDegree: L,
                direction: u,
                normalization: .orthonormal,
                condonShortley: false
            )
            for idx in 0..<vals.count {
                #expect(abs(vals[idx] - expectedVals[idx]) < 1e-13)
                // Tangentiality: u . grad_{S^2} Y = 0
                #expect(abs(simd_dot(u, grads[idx])) < 1e-13)
            }

            // Gradient addition theorem: \sum_{m=-l}^l ||\nabla_{S^2} Y_{l,m}(u)||^2 = l(l + 1)(2l + 1) / (4 pi)
            for l in 0...L {
                var gradNormSum = 0.0
                for m in -l...l {
                    let g = grads[SphericalHarmonics.acnIndex(degree: l, order: m)]
                    gradNormSum += simd_length_squared(g)
                }
                let expected = Float64(l * (l + 1)) * Float64(2 * l + 1) / (4.0 * .pi)
                #expect(abs(gradNormSum - expected) < 1e-12 * max(1.0, expected))
            }
        }

        // Directional central finite-difference check at non-polar direction
        let u0 = testDirs[0]
        let tangent = SphericalHarmonics.direction(from: simd_cross(u0, SIMD3<Float64>(0.2, 0.9, -0.3)))
        let h = 1e-6
        let uPlus = SphericalHarmonics.direction(from: u0 + h * tangent)
        let uMinus = SphericalHarmonics.direction(from: u0 - h * tangent)
        let yPlus = SphericalHarmonics.evaluateReal(maxDegree: 5, direction: uPlus, normalization: .sn3d)
        let yMinus = SphericalHarmonics.evaluateReal(maxDegree: 5, direction: uMinus, normalization: .sn3d)
        let (_, grads0) = SphericalHarmonics.realBasisAndGradient(maxDegree: 5, direction: u0, normalization: .sn3d)
        for idx in 0..<yPlus.count {
            let fd = (yPlus[idx] - yMinus[idx]) / (2.0 * h)
            let exact = simd_dot(grads0[idx], tangent)
            #expect(abs(fd - exact) < 1e-8)
        }

        // 3. Verify SHRotation.fromQuaternion & fromEulerZYZ
        let q = simd_quatd(angle: 1.27, axis: SphericalHarmonics.direction(from: SIMD3<Float64>(-0.5, 0.8, 0.33)))
        let rQuat = SHRotation.fromQuaternion(q)
        let rRef = simd_matrix3x3(q.normalized)
        for col in 0..<3 {
            #expect(simd_length(rQuat[col] - rRef[col]) < 1e-14)
        }

        let alpha = 0.73, beta = 1.19, gamma = -0.64
        let rEuler = SHRotation.fromEulerZYZ(alpha: alpha, beta: beta, gamma: gamma)
        let qEuler = simd_quatd(angle: alpha, axis: SIMD3<Float64>(0, 0, 1))
            * simd_quatd(angle: beta, axis: SIMD3<Float64>(0, 1, 0))
            * simd_quatd(angle: gamma, axis: SIMD3<Float64>(0, 0, 1))
        let rEulerRef = simd_matrix3x3(qEuler)
        for col in 0..<3 {
            #expect(simd_length(rEuler[col] - rEulerRef[col]) < 1e-14)
        }

        let shEuler = SHRotation(maxDegree: 5, alpha: alpha, beta: beta, gamma: gamma, normalization: .n3d)
        let yIn = SphericalHarmonics.evaluateReal(maxDegree: 5, direction: u0, normalization: .n3d)
        let yOut = shEuler.apply(yIn)
        let yExpected = SphericalHarmonics.evaluateReal(maxDegree: 5, direction: rEuler * u0, normalization: .n3d)
        for idx in 0..<yIn.count {
            #expect(abs(yOut[idx] - yExpected[idx]) < 1e-12)
        }
    }
}
