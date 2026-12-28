//
//  IntegrateTests.swift
//  MUSE — Verification of 1D Orthogonal/Spectral/DE Quadrature, 2D/3D Simplex Cubature,
//         and BEM Singular/Near-Singular (`Duffy` & `JohnstonSinh`) Transformations
//
import Darwin
import Geometry
import Integrate
import Numerics
import Special
import Testing
import simd

@Suite("MUSE.Integrate Tests")
struct IntegrateTestCases {

    // MARK: - 1. Gauss-Legendre (1D/2D/3D, Real & Complex, Float64 & Float32, Golub-Welsch + Polish)

    @Test("Gauss-Legendre exactness up to degree 2n - 1 across table & Golub-Welsch orders")
    func gaussLegendrePolynomialExactness() {
        for n in [1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 16, 21, 33] {
            let gl = GaussLegendre(order: n)
            #expect(gl.nodes.count == n)
            #expect(gl.weights.count == n)
            // Strictly increasing nodes in (-1, 1) and symmetric positive weights summing to 2
            for i in 0..<n {
                #expect(gl.nodes[i] > -1.0 && gl.nodes[i] < 1.0)
                #expect(gl.weights[i] > 0.0)
                if i > 0 { #expect(gl.nodes[i - 1] < gl.nodes[i]) }
            }
            let maxDeg = 2 * n - 1
            for p in stride(from: 0, through: maxDeg, by: max(1, maxDeg / 9)) {
                let exact = p.isMultiple(of: 2) ? (2.0 / Float64(p + 1)) : 0.0
                let approx = gl.integrate { x in Darwin.pow(x, Float64(p)) }
                #expect(abs(approx - exact) < 1e-13 * max(1.0, abs(exact)),
                        "GL(n=\(n)) failed on x^\(p): got \(approx), expected \(exact)")
            }
        }

        // Mapped interval [1, 4], Complex128, batch pointer closure, Float32, and 2D/3D tensor integrals
        let gl8 = GaussLegendre(count: 8)
        let cIntegral = gl8.integrate(over: 1.0...3.0) { x in
            Complex128(real: Darwin.exp(x), imag: Darwin.cos(x))
        }
        let exactRe = Darwin.exp(3.0) - Darwin.exp(1.0)
        let exactIm = Darwin.sin(3.0) - Darwin.sin(1.0)
        #expect(abs(cIntegral.real - exactRe) < 1e-13)
        #expect(abs(cIntegral.imag - exactIm) < 1e-13)

        let batchComplex = gl8.integrate(over: 1.0...3.0) { xBuf, zOut in
            for i in 0..<xBuf.count {
                zOut[i] = Complex128(real: Darwin.exp(xBuf[i]), imag: Darwin.cos(xBuf[i]))
            }
        }
        #expect((batchComplex - cIntegral).magnitude < 1e-15)

        let gl8f = GaussLegendre.rule(order: 8, as: Float32.self)
        let fVal = gl8f.integrate(over: Float32(0)...Float32.pi) { Darwin.sinf($0) }
        #expect(abs(fVal - 2.0) < 1e-6)

        // 2D & 3D tensor integrals: ∫_0^1 ∫_0^2 (3 x^2 y + y^3) dx dy = [x^3 y]_0^1|_0^2?
        // ∫_0^1 3x^2 dx * ∫_0^2 y dy + ∫_0^1 1 dx * ∫_0^2 y^3 dy = 1 * 2 + 1 * 4 = 6
        let val2D = gl8.integrate2D(x: 0...1, y: 0...2) { pt in
            3.0 * pt.x * pt.x * pt.y + pt.y * pt.y * pt.y
        }
        #expect(abs(val2D - 6.0) < 1e-14)

        let val3D = GaussLegendre(order: 4).integrate3D(x: 0...1, y: 0...2, z: 0...3) { p in
            p.x * p.y * p.z // (1/2) * (4/2) * (9/2) = 4.5
        }
        #expect(abs(val3D - 4.5) < 1e-14)

        // Curve arc-length integration along Geometry2D.Arc
        let semiCircle = Geometry2D.Arc(x: 0, y: 0, r: 2.5, θ: 0...0.5)
        let arcLen = gl8.integrate(over: semiCircle) { _ in 1.0 }
        #expect(abs(arcLen - 2.5 * .pi) < 1e-13)
    }

    // MARK: - 2. Gauss-Lobatto & Gauss-Jacobi / Chebyshev

    @Test("Gauss-Lobatto exactness up to degree 2n - 3 with exact ±1 endpoints")
    func gaussLobattoExactness() {
        for n in [2, 3, 4, 5, 6, 9, 12] {
            let gll = GaussLobatto(order: n)
            #expect(gll.nodes.first == -1.0)
            #expect(gll.nodes.last == 1.0)
            let maxDeg = 2 * n - 3
            for p in 0...maxDeg {
                let exact = p.isMultiple(of: 2) ? (2.0 / Float64(p + 1)) : 0.0
                let approx = gll.integrate { Darwin.pow($0, Float64(p)) }
                #expect(abs(approx - exact) < 1e-13, "GLL(n=\(n)) failed on x^\(p)")
            }
        }
    }

    @Test("Gauss-Jacobi exactness across general (α, β), singular α+β=-1 line, and Chebyshev 1st/2nd kind")
    func gaussJacobiExactness() {
        // Exact Beta-function integral on [-1, 1]:
        // ∫_{-1}^1 (1 - x)^α (1 + x)^β ((1 - x)/2)^p dx = 2^{α + β + 1} B(α + p + 1, β + 1)
        let cases: [(Double, Double)] = [
            (0.0, 0.0),
            (-0.5, -0.5),   // Chebyshev 1st kind
            (0.5, 0.5),     // Chebyshev 2nd kind
            (1.0, 0.0),     // Simplex conical weight
            (2.0, 0.0),     // 3D simplex conical weight
            (-0.3, -0.7),   // α + β = -1 removable singularity test!
            (0.75, 1.35),   // General asymmetric Jacobi
        ]
        let n = 7
        for (alpha, beta) in cases {
            let gj = GaussJacobi(order: n, alpha: alpha, beta: beta)
            #expect(gj.nodes.count == n)
            for p in 0...(2 * n - 1) {
                let fp = Float64(p)
                let logExact = (alpha + beta + 1.0) * Darwin.log(2.0)
                    + Darwin.lgamma(alpha + fp + 1.0).0
                    + Darwin.lgamma(beta + 1.0).0
                    - Darwin.lgamma(alpha + beta + fp + 2.0).0
                let exact = Darwin.exp(logExact)
                let approx = gj.integrate { x in Darwin.pow(0.5 * (1.0 - x), fp) }
                #expect(abs(approx - exact) < 1e-13 * max(1.0, abs(exact)),
                        "GaussJacobi(α=\(alpha), β=\(beta)) failed at p=\(p): \(approx) vs \(exact)")
            }
        }
    }

    // MARK: - 3. Clenshaw-Curtis & Tanh-Sinh Endpoint-Singular Quadrature

    @Test("Clenshaw-Curtis spectral exactness and Tanh-Sinh endpoint singularity convergence")
    func clenshawCurtisAndTanhSinh() {
        for n in [1, 2, 3, 5, 9, 17] {
            let cc = ClenshawCurtis(order: n)
            #expect(cc.weights.allSatisfy { $0 > 0 })
            for p in 0...(n - 1) {
                let exact = p.isMultiple(of: 2) ? (2.0 / Float64(p + 1)) : 0.0
                let approx = cc.integrate { Darwin.pow($0, Float64(p)) }
                #expect(abs(approx - exact) < 1e-14)
            }
        }

        // Endpoint-singular integrals via Tanh-Sinh:
        // 1) ∫_{-1}^{1} 1 / sqrt(1 - x^2) dx = π (blows up at BOTH endpoints ±1!)
        let ts = TanhSinh(level: 7, maxAbscissa: 5.2)
        let piApprox = ts.integrateEndpointSingular(over: -1.0...1.0) { _, dLo, dHi in
            1.0 / (dLo * dHi).squareRoot()
        }
        #expect(abs(piApprox - .pi) < 1e-13, "TanhSinh 1/sqrt(1-x^2): \(piApprox)")

        // 2) ∫_0^1 x^{-0.8} dx = 5.0 (strong algebraic blow-up at x = 0!)
        let algApprox = ts.integrateEndpointSingular(over: 0.0...1.0) { _, dLo, _ in
            Darwin.pow(dLo, -0.8)
        }
        #expect(abs(algApprox - 5.0) < 1e-11, "TanhSinh x^{-0.8}: \(algApprox)")

        // 3) Adaptive ∫_0^1 log(x) / sqrt(x) dx = -4.0
        let logSqrt = TanhSinh.integrateAdaptive(over: 0.0...1.0, tolerance: 1e-12) { x in
            Darwin.log(x) / x.squareRoot()
        }
        #expect(abs(logSqrt - (-4.0)) < 1e-11, "Adaptive TanhSinh log(x)/sqrt(x): \(logSqrt)")
    }

    // MARK: - 4. Simplex Cubature (`Dunavant` 2D/3D Triangles & `Keast` 3D Tetrahedra)

    @Test("Dunavant 2D triangle cubature exactness on all monomials up to degree 1..10 and Geometry meshes")
    func dunavantSimplexAndMeshIntegration() {
        func fact(_ k: Int) -> Float64 { k <= 1 ? 1.0 : (2...k).reduce(1.0) { $0 * Float64($1) } }

        for deg in [1, 2, 3, 4, 5, 6, 8, 10] {
            let rule = Dunavant(degree: deg)
            #expect(rule.degree >= deg)
            for p in 0...deg {
                for q in 0...(deg - p) {
                    // Exact ∬_{T_ref} u^p v^q du dv = p! q! / (2 + p + q)!
                    let exact = fact(p) * fact(q) / fact(2 + p + q)
                    let approx = rule.integrateReference { uv in
                        Darwin.pow(uv.x, Float64(p)) * Darwin.pow(uv.y, Float64(q))
                    }
                    #expect(abs(approx - exact) < 1e-14,
                            "Dunavant(deg=\(deg)) failed on u^\(p) v^\(q): \(approx) vs \(exact)")
                }
            }
        }

        // Integrate over Geometry2D.Triangulation (holed square) & Geometry3D.Mesh (closed box)
        let outer = [SIMD2<Float64>(-1, -1), SIMD2(1, -1), SIMD2(1, 1), SIMD2(-1, 1)]
        let hole  = [SIMD2<Float64>(-0.5, -0.5), SIMD2(0.5, -0.5), SIMD2(0.5, 0.5), SIMD2(-0.5, 0.5)]
        let mesh2D = Geometry2D.Triangulation.polygon(outer, holes: [hole], maxEdgeLength: 0.25)
        let dun4 = Dunavant(degree: 4)
        // Polar moment ∬ (x^2 + y^2) dx dy on [-1,1]^2 \ [-0.5,0.5]^2:
        // On [-a, a]^2: 2 * (2a) * (2 a^3 / 3) = (8/3) a^4 => (8/3)*(1 - 1/16) = 2.5
        let polarMoment = dun4.integrate(over: mesh2D) { p in simd.length_squared(p) }
        #expect(abs(polarMoment - 2.5) < 1e-11)

        let box3D = Geometry3D.Mesh.box(center: SIMD3(1, -2, 0.5), size: SIMD3(2, 3, 4), maxEdgeLength: 1.0)
        let surfArea = Dunavant(degree: 2).integrate(over: box3D) { _ in 1.0 }
        #expect(abs(surfArea - 52.0) < 1e-12)
    }

    @Test("Keast 3D tetrahedral cubature exactness on all monomials up to degree 1..7 and TetrahedralMesh moments")
    func keastSimplexAndTetMeshIntegration() {
        func fact(_ k: Int) -> Float64 { k <= 1 ? 1.0 : (2...k).reduce(1.0) { $0 * Float64($1) } }

        for deg in [1, 2, 3, 4, 5, 7] {
            let rule = Keast(degree: deg)
            #expect(rule.degree >= deg)
            for p in 0...deg {
                for q in 0...(deg - p) {
                    for r in 0...(deg - p - q) {
                        // Exact ∭_{K_ref} u^p v^q w^r du dv dw = p! q! r! / (3 + p + q + r)!
                        let exact = fact(p) * fact(q) * fact(r) / fact(3 + p + q + r)
                        let approx = rule.integrateReference { uvw in
                            Darwin.pow(uvw.x, Float64(p))
                                * Darwin.pow(uvw.y, Float64(q))
                                * Darwin.pow(uvw.z, Float64(r))
                        }
                        #expect(abs(approx - exact) < 1e-14,
                                "Keast(deg=\(deg)) failed on u^\(p) v^\(q) w^\(r): \(approx) vs \(exact)")
                    }
                }
            }
        }

        // Integrate polynomial density ρ(x,y,z) = x^4 + 2 y^2 z^2 over [0, 2] × [0, 1] × [0, 3] tetrahedral mesh!
        // Exact = (32/5)*1*3 + 2 * 2 * (1/3) * (27/3) = 19.2 + 12.0 = 31.2
        let tetBox = Geometry3D.TetrahedralMesh.box(min: SIMD3(0, 0, 0), max: SIMD3(2, 1, 3), nx: 2, ny: 2, nz: 2)
        let mass = Keast(degree: 5).integrate(over: tetBox) { p in
            let x2 = p.x * p.x
            return x2 * x2 + 2.0 * (p.y * p.y) * (p.z * p.z)
        }
        #expect(abs(mass - 31.2) < 1e-12)
    }

    // MARK: - 5. BEM Singular (`Duffy`) & Near-Singular (`JohnstonSinh`) Quadrature

    @Test("Duffy collapsed-coordinate 1/R singular quadrature beats standard Gauss-Legendre by >10^10x")
    func duffySingularPanelAndTriangle() {
        // 1) Exact self-potential of [-1, 1]^2 at origin (0, 0):
        //    ∬_{[-1, 1]^2} 1 / sqrt(u^2 + v^2) du dv = 8 * ln(1 + sqrt(2))
        let exactPanel = 8.0 * Darwin.log(1.0 + 2.0.squareRoot())
        let duffyVal = Duffy.integratePanel2D(order: 18, singularPoint: .zero) { pt in
            1.0 / simd.length(pt)
        }
        let naiveGL = GaussLegendre(order: 18).integrate2D(x: -1...1, y: -1...1) { pt in
            1.0 / simd.length(pt)
        }
        let duffyErr = abs(duffyVal - exactPanel) / exactPanel
        let glErr = abs(naiveGL - exactPanel) / exactPanel
        #expect(duffyErr < 1e-14, "Duffy panel 1/R relative error: \(duffyErr)")
        #expect(glErr > 5e-3 && duffyErr < glErr * 1e-11)

        // 2) 3D Right triangle T = {(0,0,0), (1,0,0), (0,1,0)} with 1/R singularity at vertex 0:
        //    In polar coords r ∈ [0, 1/(cos θ + sin θ)], θ ∈ [0, π/2]:
        //    ∬_T (1 / r) r dr dθ = ∫_0^{π/2} dθ / (cos θ + sin θ) = √2 * ln(1 + √2)!
        let tri = Geometry3D.Triangle(v0: .zero, v1: SIMD3(1, 0, 0), v2: SIMD3(0, 1, 0))
        let exactTriVertex = 2.0.squareRoot() * Darwin.log(1.0 + 2.0.squareRoot())
        let duffyTriVertex = Duffy.integrateTriangleVertex(order: 18, triangle: tri, singularVertex: 0) { x in
            1.0 / simd.length(x)
        }
        #expect(abs(duffyTriVertex - exactTriVertex) < 1e-14)

        // 3) Same triangle via interior/general `Duffy.integrateTriangle` at centroid & complex Helmholtz self-term
        let c0 = tri.centroid
        let k = 3.5
        let helm14 = Duffy.integrateTriangle(order: 14, triangle: tri, singularPoint: c0) { x in
            let r = simd.distance(x, c0)
            return Complex128(real: Darwin.cos(k * r), imag: Darwin.sin(k * r)) / Complex128(real: 4.0 * .pi * r, imag: 0)
        }
        let helm20 = Duffy.integrateTriangle(order: 20, triangle: tri, singularPoint: c0) { x in
            let r = simd.distance(x, c0)
            return Complex128(real: Darwin.cos(k * r), imag: Darwin.sin(k * r)) / Complex128(real: 4.0 * .pi * r, imag: 0)
        }
        #expect((helm14 - helm20).magnitude < 1e-11)
        #expect(helm20.real > 0.05)
    }

    @Test("JohnstonSinh near-singular 1/R and b/R^3 solid-angle integrals at standoff b = 1e-4..1e-8")
    func johnstonSinhNearSingularConvergence() {
        // 1) Exact 1D near-singular logarithmic potential at extreme standoff b = 1e-8:
        //    ∫_{-1}^{1} 1 / sqrt((u - u0)^2 + b^2) du = asinh((1 - u0)/b) - asinh((-1 - u0)/b)
        let b1D = 1.0e-8
        let u01D = 0.23
        let exact1D = Darwin.asinh((1.0 - u01D) / b1D) - Darwin.asinh((-1.0 - u01D) / b1D)
        let sinh1D = JohnstonSinh.integrate1D(order: 8, over: -1.0...1.0, projection: u01D, standoff: b1D) { u in
            let du = u - u01D
            return 1.0 / (du * du + b1D * b1D).squareRoot()
        }
        let sinh1DOffset = JohnstonSinh.integrate1D(order: 8, over: -1.0...1.0, projection: u01D, standoff: b1D) { _, du in
            1.0 / (du * du + b1D * b1D).squareRoot()
        }
        let naive1D = GaussLegendre(order: 8).integrate(over: -1.0...1.0) { u in
            let du = u - u01D
            return 1.0 / (du * du + b1D * b1D).squareRoot()
        }
        #expect(abs(sinh1D - exact1D) / exact1D < 1e-10)
        #expect(abs(sinh1DOffset - exact1D) / exact1D < 1e-15)
        #expect(abs(naive1D - exact1D) / exact1D > 0.5)

        // 2) 2D Solid angle subtended by rectangle [-1, 1]^2 at target (0, 0, b) with b = 1e-4:
        //    Ω(b) = ∬_{[-1, 1]^2} b / (u^2 + v^2 + b^2)^{3/2} du dv = 4 * atan(1 / (b * sqrt(2 + b^2)))
        let b = 1.0e-4
        let exactSolidAngle = 4.0 * Darwin.atan(1.0 / (b * (2.0 + b * b).squareRoot()))
        let u0 = SIMD2<Float64>(0.0, 0.0)

        let sinhVal = JohnstonSinh.integratePanelPolar2D(order: 24,
                                                         lower: SIMD2(-1, -1),
                                                         upper: SIMD2( 1,  1),
                                                         projection: u0,
                                                         standoff: b) { pt in
            let r2 = simd.length_squared(pt) + b * b
            return b / (r2 * r2.squareRoot())
        }
        let naiveVal = GaussLegendre(order: 24).integrate2D(x: -1...1, y: -1...1) { pt in
            let r2 = simd.length_squared(pt) + b * b
            return b / (r2 * r2.squareRoot())
        }

        let sinhRelErr = abs(sinhVal - exactSolidAngle) / exactSolidAngle
        let naiveRelErr = abs(naiveVal - exactSolidAngle) / exactSolidAngle
        #expect(sinhRelErr < 1e-9, "JohnstonSinh polar solid angle error at b=1e-4: \(sinhRelErr)")
        #expect(naiveRelErr > 0.9, "Naive GL should miss the b=1e-4 spike, got err=\(naiveRelErr)")

        // 3) Tensor-product `JohnstonSinh.integrate2D` vs naive GL on complex Helmholtz kernel
        let projOff = SIMD2<Float64>(0.37, -0.24)
        let bSep = 2.0e-2
        let k = 4.0
        let cTensor16 = JohnstonSinh.integrate2D(order: 16, projection: projOff, standoff: bSep) { pt in
            let r = (simd.distance_squared(pt, projOff) + bSep * bSep).squareRoot()
            return Complex128(real: Darwin.cos(k * r), imag: Darwin.sin(k * r)) / Complex128(real: r, imag: 0)
        }
        let cPolarRef = JohnstonSinh.integratePanelPolar2D(order: 20, projection: projOff, standoff: bSep) { pt in
            let r = (simd.distance_squared(pt, projOff) + bSep * bSep).squareRoot()
            return Complex128(real: Darwin.cos(k * r), imag: Darwin.sin(k * r)) / Complex128(real: r, imag: 0)
        }
        let cNaive16 = GaussLegendre(order: 16).integrate2D(x: -1...1, y: -1...1) { pt in
            let r = (simd.distance_squared(pt, projOff) + bSep * bSep).squareRoot()
            return Complex128(real: Darwin.cos(k * r), imag: Darwin.sin(k * r)) / Complex128(real: r, imag: 0)
        }
        let tensorErr = (cTensor16 - cPolarRef).magnitude / cPolarRef.magnitude
        let naiveSepErr = (cNaive16 - cPolarRef).magnitude / cPolarRef.magnitude
        #expect(tensorErr < 2e-4 && tensorErr < naiveSepErr * 1e-2,
                "Separable JohnstonSinh tensor err=\(tensorErr) vs naive=\(naiveSepErr)")

        // 4) 3D Triangle near-singular Van Oosterom & Strackee (1983) exact solid angle at z = 1e-3
        let tri = Geometry3D.Triangle(v0: SIMD3(-0.6, -0.4, 0),
                                      v1: SIMD3( 0.7, -0.3, 0),
                                      v2: SIMD3( 0.1,  0.8, 0))
        let zStandoff = 1.0e-3
        let target = tri.centroid + SIMD3(0, 0, zStandoff)
        let ra = tri.v0 - target, rb = tri.v1 - target, rc = tri.v2 - target
        let la = simd.length(ra), lb = simd.length(rb), lc = simd.length(rc)
        let num = abs(simd.dot(ra, simd.cross(rb, rc)))
        let den = la * lb * lc + simd.dot(ra, rb) * lc + simd.dot(rb, rc) * la + simd.dot(rc, ra) * lb
        let exactTriSolidAngle = 2.0 * Darwin.atan2(num, den)

        let triSinhAngle = JohnstonSinh.integrateTriangle(order: 20, triangle: tri, target: target) { y in
            let d = y - target
            let r2 = simd.length_squared(d)
            return zStandoff / (r2 * r2.squareRoot())
        }
        #expect(abs(triSinhAngle - exactTriSolidAngle) / exactTriSolidAngle < 1e-9,
                "3D triangle near-singular Van Oosterom solid angle mismatch: \(triSinhAngle) vs \(exactTriSolidAngle)")
    }

    // MARK: - 6. Spherical Harmonics S^2 Cubature Cross-Check (`Integrate` + `Special`)

    @Test("Product Gauss-Legendre × Trapezoidal cubature on S^2 integrates Y_lm exactly")
    func sphericalHarmonicsCubatureCrossCheck() {
        let gl = GaussLegendre(order: 10)
        let nPhi = 20
        let dPhi = (2.0 * .pi) / Float64(nPhi)
        // ∫_{S^2} |Y_3^2(u)|^2 dΩ == 1 (orthonormal real spherical harmonic at index l(l+1)+m = 12+2 = 14)
        var normSq = 0.0
        for iz in 0..<gl.count {
            let z = gl.nodes[iz]
            let wz = gl.weights[iz]
            let rxy = max(0.0, 1.0 - z * z).squareRoot()
            for ip in 0..<nPhi {
                let phi = Float64(ip) * dPhi
                let dir = SIMD3<Float64>(rxy * Darwin.cos(phi), rxy * Darwin.sin(phi), z)
                let y = SphericalHarmonics.evaluateReal(maxDegree: 3, direction: dir, normalization: .orthonormal)
                normSq = fma(wz * dPhi, y[14] * y[14], normSq)
            }
        }
        #expect(abs(normSq - 1.0) < 1e-14)
    }
}
