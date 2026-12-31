//
//  vFORCE.swift
//  MUSE
//
//  Created by Kota on 8/18/26.
//
import MKL
import vFORCE
public protocol vFORCEElement: Numeric {
    static func fabs(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Magnitude>, _ IB: Int, _ N: Int)
    static func mags(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Magnitude>, _ IB: Int, _ N: Int)
    static func floor(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func round(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func ceil(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func sqrt(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func cbrt(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func exp(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func log(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func exp2(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func log2(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func exp10(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func log10(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func expm1(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func log1p(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func sinπ(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func cosπ(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func tanπ(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func sin(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func cos(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func tan(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func sinh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func cosh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func tanh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func asin(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func acos(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func atan(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func asinh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func acosh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func atanh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int)
    static func atan2(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int)
    static func fmod(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int)
    static func pow(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int)
}
extension vFORCEElement where Self: ArithmeticElement & ExpressibleByFloatLiteral, FloatLiteralType: BinaryFloatingPoint {
    @inlinable@inline(__always)@_transparent
    public static func sinπ(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        Scale(x: A, inc: IA, y: .init(floatLiteral: .pi), z: B, inc: IB, length: N)
        sin(B, IB, B, IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func cosπ(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        Scale(x: A, inc: IA, y: .init(floatLiteral: .pi), z: B, inc: IB, length: N)
        cos(B, IB, B, IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func tanπ(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        Scale(x: A, inc: IA, y: .init(floatLiteral: .pi), z: B, inc: IB, length: N)
        tan(B, IB, B, IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func pow(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        if B == UnsafePointer(C) {
            withUnsafeTemporaryAllocation(of: Self.self, capacity: N) {
                log(A, IA, $0.baseAddress.unsafelyUnwrapped, 1, N)
                Mul(x: B, inc: IB, y: $0.baseAddress.unsafelyUnwrapped, inc: 1, z: C, inc: IC, length: N)
                exp(C, IC, C, IC, N)
            }
        } else {
            log(A, IA, C, IC, N)
            Mul(x: B, inc: IB, y: C, inc: IC, z: C, inc: IC, length: N)
            exp(C, IC, C, IC, N)
        }
    }
    public static func sqrt(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        log(A, IA, B, IB, N)
        Scale(x: B, inc: IB, y: .init(floatLiteral: 1 / 2.0), z: B, inc: IB, length: N)
        exp(B, IB, B, IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func cbrt(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        log(A, IA, B, IB, N)
        Scale(x: B, inc: IB, y: .init(floatLiteral: 1 / 3.0), z: B, inc: IB, length: N)
        exp(B, IB, B, IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func exp2(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        Scale(x: A, inc: IA, y: .init(floatLiteral: .init(M_LN2)), z: B, inc: IB, length: N)
        exp(B, IB, B, IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func log2(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        log(A, IA, B, IB, N)
        Scale(x: B, inc: IB, y: .init(floatLiteral: .init(M_LOG2E)), z: B, inc: IB, length: N)
    }
    @inlinable@inline(__always)@_transparent
    public static func exp10(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        Scale(x: A, inc: IA, y: .init(floatLiteral: .init(M_LN10)), z: B, inc: IB, length: N)
        exp(B, IB, B, IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func log10(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        log(A, IA, B, IB, N)
        Scale(x: B, inc: IB, y: .init(floatLiteral: .init(M_LOG10E)), z: B, inc: IB, length: N)
    }
    @inlinable@inline(__always)@_transparent
    public static func expm1(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        exp(A, IA, B, IB, N)
        Sub(x: B, inc: IB, y: withUnsafePointer(to: Self(floatLiteral: 1), \.self), inc: 0, z: B, inc: IB, length: N)
    }
    @inlinable@inline(__always)@_transparent
    public static func log1p(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        Add(x: A, inc: IA, y: withUnsafePointer(to: Self(floatLiteral: 1), \.self), inc: 0, z: B, inc: IB, length: N)
        log(B, IB, B, IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func tan(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Self.self, capacity: N) {
            cos(A, IA, $0.baseAddress.unsafelyUnwrapped, 1, N)
            sin(A, IA, B, IB, N)
            Div(x: B, inc: IB, y: $0.baseAddress.unsafelyUnwrapped, inc: 1, z: B, inc: IB, length: N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func tanh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Self.self, capacity: N) {
            cosh(A, IA, $0.baseAddress.unsafelyUnwrapped, 1, N)
            sinh(A, IA, B, IB, N)
            Div(x: B, inc: IB, y: $0.baseAddress.unsafelyUnwrapped, inc: 1, z: B, inc: IB, length: N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func atan2(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        Div(x: A, inc: IA, y: B, inc: IB, z: C, inc: IC, length: N)
        atan(C, IC, C, IC, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func asinh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        if A == UnsafePointer(B) {
            withUnsafeTemporaryAllocation(of: Self.self, capacity: N) {
                let tmp = $0.baseAddress.unsafelyUnwrapped
                FMA(x: A, inc: IA, y: A, inc: IA, z: withUnsafePointer(to: Self(floatLiteral: 1), \.self), inc: 0, w: tmp, inc: 1, length: N)
                sqrt(tmp, 1, tmp, 1, N)
                Add(x: tmp, inc: 1, y: A, inc: IA, z: B, inc: IB, length: N)
                log(B, IB, B, IB, N)
            }
        } else {
            FMA(x: A, inc: IA, y: A, inc: IA, z: withUnsafePointer(to: Self(floatLiteral: 1), \.self), inc: 0, w: B, inc: IB, length: N)
            sqrt(B, IB, B, IB, N)
            Add(x: B, inc: IB, y: A, inc: IA, z: B, inc: IB, length: N)
            log(B, IB, B, IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func acosh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        if A == UnsafePointer(B) {
            withUnsafeTemporaryAllocation(of: Self.self, capacity: N) {
                let tmp = $0.baseAddress.unsafelyUnwrapped
                FMA(x: A, inc: IA, y: A, inc: IA, z: withUnsafePointer(to: Self(floatLiteral: -1), \.self), inc: 0, w: tmp, inc: 1, length: N)
                sqrt(tmp, 1, tmp, 1, N)
                Add(x: tmp, inc: 1, y: A, inc: IA, z: B, inc: IB, length: N)
                log(B, IB, B, IB, N)
            }
        } else {
            FMA(x: A, inc: IA, y: A, inc: IA, z: withUnsafePointer(to: Self(floatLiteral: -1), \.self), inc: 0, w: B, inc: IB, length: N)
            sqrt(B, IB, B, IB, N)
            Add(x: B, inc: IB, y: A, inc: IA, z: B, inc: IB, length: N)
            log(B, IB, B, IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func atanh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Self.self, capacity: N) {
            let denom = $0.baseAddress.unsafelyUnwrapped
            withUnsafePointer(to: Self(floatLiteral: 1)) { one in
                Sub(x: one, inc: 0, y: A, inc: IA, z: denom, inc: 1, length: N)
                Add(x: A, inc: IA, y: one, inc: 0, z: B, inc: IB, length: N)
            }
            Div(x: B, inc: IB, y: denom, inc: 1, z: B, inc: IB, length: N)
            log(B, IB, B, IB, N)
            Scale(x: B, inc: IB, y: .init(floatLiteral: 0.5), z: B, inc: IB, length: N)
        }
    }
}
extension Float32: vFORCEElement {
    @inlinable@inline(__always)@_transparent
    static func `do`(_ A: UnsafePointer<Self>, _ IA: Int,
                     _ B: UnsafeMutablePointer<Self>, _ IB: Int,
                     _ N: Int,
                     _ function: @convention(c) (UnsafePointer<Self>, UnsafeMutablePointer<Self>, Int) -> Void) {
        switch (IA, IB) {
        case (0, 0):
            function(A, B, 1)
        case (1, 1):
            function(A, B, N)
        case (let incx, 1):
            Copy(x: A, inc: incx, y: B, inc: 1, length: N)
            function(B, B, N)
        case (1, let incy):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: N) {
                function(A, $0.baseAddress.unsafelyUnwrapped, N)
                Copy(x: $0.baseAddress.unsafelyUnwrapped, inc: 1, y: B, inc: incy, length: N)
            }
        case (let incx, let incy):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: N) {
                Copy(x: A, inc: incx, y: $0.baseAddress.unsafelyUnwrapped, inc: 1, length: N)
                function($0.baseAddress.unsafelyUnwrapped, $0.baseAddress.unsafelyUnwrapped, N)
                Copy(x: $0.baseAddress.unsafelyUnwrapped, inc: 1, y: B, inc: incy, length: N)
            }
        }
    }
    @inlinable@inline(__always)@_transparent
    static func `do`(_ A: UnsafePointer<Self>, _ IA: Int,
                     _ B: UnsafePointer<Self>, _ IB: Int,
                     _ C: UnsafeMutablePointer<Self>, _ IC: Int,
                     _ N: Int,
                     _ function: @convention(c) (UnsafePointer<Self>, UnsafePointer<Self>, UnsafeMutablePointer<Self>, Int) -> Void) {
        switch (IA, IB, IC) {
        case (0, 0, 0):
            function(A, B, C, 1)
        case (1, 1, 1):
            function(A, B, C, N)
        case (let incx, 1, 1):
            Copy(x: A, inc: incx, y: C, inc: 1, length: N)
            function(C, B, C, N)
        case (1, let incy, 1):
            Copy(x: B, inc: incy, y: C, inc: 1, length: N)
            function(A, C, C, N)
        case (1, 1, let incz):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: N) {
                function(A, B, $0.baseAddress.unsafelyUnwrapped, N)
                Copy(x: $0.baseAddress.unsafelyUnwrapped, inc: 1, y: C, inc: incz, length: N)
            }
        case (let incx, 1, let incz):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: 2 * N) {
                let w = $0.baseAddress.unsafelyUnwrapped
                let x = w.advanced(by: N)
                Copy(x: A, inc: incx, y: x, inc: 1, length: N)
                function(x, B, w, N)
                Copy(x: w, inc: 1, y: C, inc: incz, length: N)
            }
        case (1, let incy, let incz):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: 2 * N) {
                let w = $0.baseAddress.unsafelyUnwrapped
                let y = w.advanced(by: N)
                Copy(x: B, inc: incy, y: y, inc: 1, length: N)
                function(A, y, w, N)
                Copy(x: w, inc: 1, y: C, inc: incz, length: N)
            }
        case (let incx, let incy, let incz):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: 3 * N) {
                let w = $0.baseAddress.unsafelyUnwrapped
                let x = w.advanced(by: 1 * N)
                let y = w.advanced(by: 2 * N)
                Copy(x: A, inc: incx, y: x, inc: 1, length: N)
                Copy(x: B, inc: incy, y: y, inc: 1, length: N)
                function(x, y, w, N)
                Copy(x: w, inc: 1, y: C, inc: incz, length: N)
            }
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func fabs(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Magnitude>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvfabs)
    }
    @inlinable@inline(__always)@_transparent
    public static func mags(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Magnitude>, _ IB: Int, _ N: Int) {
        vDSP_vsq(A, IA, B, IB, .init(N))
    }
    @inlinable@inline(__always)@_transparent
    public static func floor(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvfloor)
    }
    @inlinable@inline(__always)@_transparent
    public static func round(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvnint)
    }
    @inlinable@inline(__always)@_transparent
    public static func ceil(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvceil)
    }
    @inlinable@inline(__always)@_transparent
    public static func sqrt(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvsqrt)
    }
    @inlinable@inline(__always)@_transparent
    public static func cbrt(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvcbrt)
    }
    @inlinable@inline(__always)@_transparent
    public static func exp(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvexp)
    }
    @inlinable@inline(__always)@_transparent
    public static func log(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvlog)
    }
    @inlinable@inline(__always)@_transparent
    public static func exp2(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvexp2)
    }
    @inlinable@inline(__always)@_transparent
    public static func log2(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvlog2)
    }
    @inlinable@inline(__always)@_transparent
    public static func exp10(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        vvexp10(A, IA, B, IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func log10(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvlog10)
    }
    @inlinable@inline(__always)@_transparent
    public static func expm1(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvexpm1)
    }
    @inlinable@inline(__always)@_transparent
    public static func log1p(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvlog1p)
    }
    @inlinable@inline(__always)@_transparent
    public static func sinπ(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvsinpi)
    }
    @inlinable @inline(__always)
    public static func cosπ(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvcospi)
    }
    @inlinable@inline(__always)@_transparent
    public static func tanπ(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvtanpi)
    }
    @inlinable@inline(__always)@_transparent
    public static func sin(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvsin)
    }
    @inlinable@inline(__always)@_transparent
    public static func cos(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvcos)
    }
    @inlinable@inline(__always)@_transparent
    public static func tan(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvtan)
    }
    @inlinable@inline(__always)@_transparent
    public static func sinh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvsinh)
    }
    @inlinable @inline(__always)
    public static func cosh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvcosh)
    }
    @inlinable @inline(__always)
    public static func tanh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvtanh)
    }
    @inlinable@inline(__always)@_transparent
    public static func asin(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvasin)
    }
    @inlinable@inline(__always)@_transparent
    public static func acos(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvacos)
    }
    @inlinable@inline(__always)@_transparent
    public static func atan(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvatan)
    }
    @inlinable@inline(__always)@_transparent
    public static func asinh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvasinh)
    }
    @inlinable@inline(__always)@_transparent
    public static func acosh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvacosh)
    }
    @inlinable@inline(__always)@_transparent
    public static func atanh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvatanh)
    }
    @inlinable@inline(__always)@_transparent
    public static func atan2(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        `do`(A, IA, B, IB, C, IC, N, vvatan2)
    }
    @inlinable@inline(__always)@_transparent
    public static func fmod(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        `do`(A, IA, B, IB, C, IC, N, vvfmod)
    }
    @inlinable@inline(__always)@_transparent
    public static func pow(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        `do`(A, IA, B, IB, C, IC, N, vvpow)
    }
}
extension Float64: vFORCEElement {
    @inlinable@inline(__always)@_transparent
    static func `do`(_ A: UnsafePointer<Self>, _ IA: Int,
                     _ B: UnsafeMutablePointer<Self>, _ IB: Int,
                     _ N: Int,
                     _ function: @convention(c) (UnsafePointer<Self>, UnsafeMutablePointer<Self>, Int) -> Void) {
        switch (IA, IB) {
        case (0, 0):
            function(A, B, 1)
        case (1, 1):
            function(A, B, N)
        case (let incx, 1):
            Copy(x: A, inc: incx, y: B, inc: 1, length: N)
            function(B, B, N)
        case (1, let incy):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: N) {
                function(A, $0.baseAddress.unsafelyUnwrapped, N)
                Copy(x: $0.baseAddress.unsafelyUnwrapped, inc: 1, y: B, inc: incy, length: N)
            }
        case (let incx, let incy):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: N) {
                Copy(x: A, inc: incx, y: $0.baseAddress.unsafelyUnwrapped, inc: 1, length: N)
                function($0.baseAddress.unsafelyUnwrapped, $0.baseAddress.unsafelyUnwrapped, N)
                Copy(x: $0.baseAddress.unsafelyUnwrapped, inc: 1, y: B, inc: incy, length: N)
            }
        }
    }
    @inlinable@inline(__always)@_transparent
    static func `do`(_ A: UnsafePointer<Self>, _ IA: Int,
                     _ B: UnsafePointer<Self>, _ IB: Int,
                     _ C: UnsafeMutablePointer<Self>, _ IC: Int,
                     _ N: Int,
                     _ function: @convention(c) (UnsafePointer<Self>, UnsafePointer<Self>, UnsafeMutablePointer<Self>, Int) -> Void) {
        switch (IA, IB, IC) {
        case (0, 0, 0):
            function(A, B, C, 1)
        case (1, 1, 1):
            function(A, B, C, N)
        case (let incx, 1, 1):
            Copy(x: A, inc: incx, y: C, inc: 1, length: N)
            function(C, B, C, N)
        case (1, let incy, 1):
            Copy(x: B, inc: incy, y: C, inc: 1, length: N)
            function(A, C, C, N)
        case (1, 1, let incz):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: N) {
                function(A, B, $0.baseAddress.unsafelyUnwrapped, N)
                Copy(x: $0.baseAddress.unsafelyUnwrapped, inc: 1, y: C, inc: incz, length: N)
            }
        case (let incx, 1, let incz):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: 2 * N) {
                let w = $0.baseAddress.unsafelyUnwrapped
                let x = w.advanced(by: N)
                Copy(x: A, inc: incx, y: x, inc: 1, length: N)
                function(x, B, w, N)
                Copy(x: w, inc: 1, y: C, inc: incz, length: N)
            }
        case (1, let incy, let incz):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: 2 * N) {
                let w = $0.baseAddress.unsafelyUnwrapped
                let y = w.advanced(by: N)
                Copy(x: B, inc: incy, y: y, inc: 1, length: N)
                function(A, y, w, N)
                Copy(x: w, inc: 1, y: C, inc: incz, length: N)
            }
        case (let incx, let incy, let incz):
            withUnsafeTemporaryAllocation(of: Self.self, capacity: 3 * N) {
                let w = $0.baseAddress.unsafelyUnwrapped
                let x = w.advanced(by: 1 * N)
                let y = w.advanced(by: 2 * N)
                Copy(x: A, inc: incx, y: x, inc: 1, length: N)
                Copy(x: B, inc: incy, y: y, inc: 1, length: N)
                function(x, y, w, N)
                Copy(x: w, inc: 1, y: C, inc: incz, length: N)
            }
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func fabs(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Magnitude>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvfabs)
    }
    @inlinable@inline(__always)@_transparent
    public static func mags(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Magnitude>, _ IB: Int, _ N: Int) {
        vDSP_vsqD(A, IA, B, IB, .init(N))
    }
    @inlinable@inline(__always)@_transparent
    public static func floor(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvfloor)
    }
    @inlinable@inline(__always)@_transparent
    public static func round(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvnint)
    }
    @inlinable@inline(__always)@_transparent
    public static func ceil(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvceil)
    }
    @inlinable@inline(__always)@_transparent
    public static func sqrt(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvsqrt)
    }
    @inlinable@inline(__always)@_transparent
    public static func cbrt(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvcbrt)
    }
    @inlinable@inline(__always)@_transparent
    public static func exp(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvexp)
    }
    @inlinable@inline(__always)@_transparent
    public static func log(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvlog)
    }
    @inlinable@inline(__always)@_transparent
    public static func exp2(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvexp2)
    }
    @inlinable@inline(__always)@_transparent
    public static func log2(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvlog2)
    }
    @inlinable@inline(__always)@_transparent
    public static func exp10(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        vvexp10(A, IA, B, IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func log10(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvlog10)
    }
    @inlinable@inline(__always)@_transparent
    public static func expm1(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvexpm1)
    }
    @inlinable@inline(__always)@_transparent
    public static func log1p(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvlog1p)
    }
    @inlinable@inline(__always)@_transparent
    public static func sinπ(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvsinpi)
    }
    @inlinable @inline(__always)
    public static func cosπ(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvcospi)
    }
    @inlinable@inline(__always)@_transparent
    public static func tanπ(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvtanpi)
    }
    @inlinable@inline(__always)@_transparent
    public static func sin(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvsin)
    }
    @inlinable@inline(__always)@_transparent
    public static func cos(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvcos)
    }
    @inlinable@inline(__always)@_transparent
    public static func tan(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvtan)
    }
    @inlinable@inline(__always)@_transparent
    public static func sinh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvsinh)
    }
    @inlinable @inline(__always)
    public static func cosh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvcosh)
    }
    @inlinable @inline(__always)
    public static func tanh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvtanh)
    }
    @inlinable@inline(__always)@_transparent
    public static func asin(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvasin)
    }
    @inlinable@inline(__always)@_transparent
    public static func acos(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvacos)
    }
    @inlinable@inline(__always)@_transparent
    public static func atan(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvatan)
    }
    @inlinable@inline(__always)@_transparent
    public static func asinh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvasinh)
    }
    @inlinable@inline(__always)@_transparent
    public static func acosh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvacosh)
    }
    @inlinable@inline(__always)@_transparent
    public static func atanh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        `do`(A, IA, B, IB, N, vvatanh)
    }
    @inlinable@inline(__always)@_transparent
    public static func atan2(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        `do`(A, IA, B, IB, C, IC, N, vvatan2)
    }
    @inlinable@inline(__always)@_transparent
    public static func fmod(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        `do`(A, IA, B, IB, C, IC, N, vvfmod)
    }
    @inlinable@inline(__always)@_transparent
    public static func pow(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        `do`(A, IA, B, IB, C, IC, N, vvpow)
    }
}
