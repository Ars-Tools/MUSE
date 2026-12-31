//
//  Sparse+Protocol.swift
//  MUSE
//
@preconcurrency import Accelerate
import AltVec
import BLAS
import LAPACK
import Dense
import Sparse
import typealias Numerics.Complex64
import typealias Numerics.Complex128

public enum SparseTriangle: Sendable, Equatable {
    case upper
    case lower

    @inlinable@_transparent
    public var rawValue: SparseTriangle_t {
        switch self {
        case .upper: SparseUpperTriangle
        case .lower: SparseLowerTriangle
        }
    }
}

public enum SparseSymmetry: Sendable, Equatable {
    case ordinary
    case symmetric(SparseTriangle)
    case hermitian(SparseTriangle)
}

public struct SparseEigenResult<Element: SparseSolverCompatibleElement>: Sendable {
    /// Converged eigenvalues in ascending algebraic order.
    public let values: Array<Element.Magnitude>
    /// Column-major matrix (`rows = n`, `cols = values.count`, `ldr = 1`, `ldc = n`) of M-orthonormal eigenvectors (`Φ^H M Φ = I`).
    public let vectors: MatBuf<Element>
    /// Number of Krylov/Lanczos steps executed.
    public let iterations: Int

    @inlinable
    public init(values: Array<Element.Magnitude>, vectors: MatBuf<Element>, iterations: Int) {
        self.values = values
        self.vectors = vectors
        self.iterations = iterations
    }
}

public enum SparseSolver<Element: SparseSolverCompatibleElement> {}

/// Scalar trait dispatching sparse direct, iterative, and symmetric/Hermitian shift-invert Lanczos eigensolvers
/// to concrete Accelerate/BLAS/LAPACK routines for `Float32`, `Float64`, `Complex64`, and `Complex128`.
public protocol SparseSolverCompatibleElement: SparseMultiplyElement, LAPACKElement, ArithmeticElement, MutableSparseScalar<Self>, BitwiseCopyable, Sendable
where Element == Self, Magnitude: BinaryFloatingPoint & BLASElement & LAPACKElement & ArithmeticElement & Sendable {
    associatedtype SparseOpaqueFactorization: Sendable
    associatedtype SparseOpaquePreconditioner: Sendable

    @inlinable static var isHermitianComplex: Bool { get }
    @inlinable static var defaultSymmetricKind: SparseSymmetry { get }
    @inlinable static var blasConjTransposeOp: op_t { get }
    @inlinable static var defaultEigenTolerance: Magnitude { get }
    @inlinable static var shiftRegularizationBase: Magnitude { get }

    @inlinable static func conjugate(_ x: Self) -> Self
    @inlinable static func realPart(_ x: Self) -> Magnitude
    @inlinable static func fromReal(_ r: Magnitude) -> Self
    @inlinable static func randomUnit(state: inout UInt64) -> Self
    @inlinable static func fillRandomUnit(state: inout UInt64, dst: UnsafeMutablePointer<Self>, count: Int)

    @inlinable static func hermitianInner(n: Int, x: UnsafePointer<Self>, y: UnsafePointer<Self>) -> Self
    @inlinable static func AXPY(n: Int, alpha: Self, x: UnsafePointer<Self>, y: UnsafeMutablePointer<Self>)
    @inlinable static func scaleReal(n: Int, alpha: Magnitude, x: UnsafeMutablePointer<Self>)
    @inlinable static func ritzVectors(n: Int, m: Int, k: Int,
                                       V: UnsafePointer<Self>,
                                       S: UnsafePointer<Magnitude>,
                                       out: UnsafeMutablePointer<Self>)
    @discardableResult
    @inlinable static func denseHermitianEigen(m: Int,
                                               a: UnsafeMutablePointer<Self>,
                                               ldA: Int,
                                               w: UnsafeMutablePointer<Magnitude>,
                                               computeVectors: Bool) -> Int

    @discardableResult
    @inlinable static func bandedHermitianEigen(m: Int,
                                                kd: Int,
                                                ab: UnsafeMutablePointer<Self>,
                                                ldAB: Int,
                                                w: UnsafeMutablePointer<Magnitude>,
                                                z: UnsafeMutablePointer<Self>,
                                                ldZ: Int,
                                                computeVectors: Bool) -> Int

    @inlinable static func MultiplySymmetricMatrix(n: Int,
                                                   nrhs: Int,
                                                   colStart: UnsafePointer<Int>,
                                                   rowIndex: UnsafePointer<Int32>,
                                                   valArray: UnsafePointer<Self>,
                                                   triangle: SparseTriangle,
                                                   X: UnsafePointer<Self>, ldX: Int,
                                                   Y: UnsafeMutablePointer<Self>, ldY: Int)

    @inlinable static func Factorization(type: SparseFactorization_t,
                                         m: Int, n: Int,
                                         colStart: UnsafePointer<Int>,
                                         rowIndex: UnsafePointer<Int32>,
                                         valArray: UnsafePointer<Self>,
                                         symmetry: SparseSymmetry,
                                         opA: Op) -> SparseOpaqueFactorization
    @inlinable static func FactorizationStatus(factorization: SparseOpaqueFactorization) -> SparseStatus_t
    @inlinable static func SymbolicFactorization(factorization: SparseOpaqueFactorization) -> SparseOpaqueSymbolicFactorization
    @inlinable static func Solve(factorization: SparseOpaqueFactorization,
                                 m: Int, n: Int, nrhs: Int,
                                 Y: UnsafePointer<Self>, ldY: Int, opY: Op,
                                 X: UnsafeMutablePointer<Self>, ldX: Int, opX: Op)
    @inlinable static func SolveVector(factorization: SparseOpaqueFactorization,
                                       n: Int,
                                       b: UnsafePointer<Self>,
                                       x: UnsafeMutablePointer<Self>)
    @inlinable static func MultiplySymmetricVector(n: Int,
                                                   colStart: UnsafePointer<Int>,
                                                   rowIndex: UnsafePointer<Int32>,
                                                   valArray: UnsafePointer<Self>,
                                                   triangle: SparseTriangle,
                                                   x: UnsafePointer<Self>,
                                                   y: UnsafeMutablePointer<Self>)
    @inlinable static func Cleanup(factorization: SparseOpaqueFactorization)

    @inlinable static func Preconditioner(type: SparsePreconditioner_t,
                                          m: Int, n: Int,
                                          colStart: UnsafePointer<Int>,
                                          rowIndex: UnsafePointer<Int32>,
                                          valArray: UnsafePointer<Self>,
                                          symmetry: SparseSymmetry,
                                          op: Op) -> SparseOpaquePreconditioner
    @discardableResult
    @inlinable static func Solve(method: SparseIterativeMethod,
                                 preconditioner: SparseOpaquePreconditioner,
                                 m: Int, n: Int, nrhs k: Int,
                                 colStart: UnsafePointer<Int>,
                                 rowIndex: UnsafePointer<Int32>,
                                 valArray: UnsafePointer<Self>,
                                 symmetry: SparseSymmetry,
                                 opA: Op,
                                 Y: UnsafePointer<Self>, ldY: Int, opY: Op,
                                 X: UnsafeMutablePointer<Self>, ldX: Int, opX: Op) -> SparseIterativeStatus_t
    @inlinable static func Cleanup(preconditioner: SparseOpaquePreconditioner)

    static func solveSymmetricEigen(
        n: Int,
        triuK: CSCStorage<Self>,
        triuM: Optional<CSCStorage<Self>>,
        count: Int,
        sigma: Magnitude,
        maxEigenvalue: Optional<Magnitude>,
        tolerance: Optional<Magnitude>,
        maxSubspace: Optional<Int>,
        seed: UInt64
    ) throws -> SparseEigenResult<Self>
}

public extension SparseSolverCompatibleElement {
    @discardableResult
    @inlinable@_transparent
    static func denseHermitianEigen(m: Int,
                                    a: UnsafeMutablePointer<Self>,
                                    ldA: Int,
                                    w: UnsafeMutablePointer<Magnitude>) -> Int {
        denseHermitianEigen(m: m, a: a, ldA: ldA, w: w, computeVectors: true)
    }
}

public typealias SolverElement = SparseSolverCompatibleElement

@inlinable@inline(__always)
package func splitMix64Next(_ state: inout UInt64) -> Double {
    state &+= 0x9E3779B97F4A7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
    z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
    z = z ^ (z >> 31)
    let unit = Double(z >> 11) * (1.0 / 9007199254740992.0)
    return unit * 2.0 - 1.0
}
