//
//  vFORCE+Complex.swift
//  MUSE
//
//  Created by Kota on 8/18/26.
//
import MKL
import vFORCE
import typealias Numerics.Complex64
import typealias Numerics.Complex128

extension Complex64: vFORCEElement {
    @inlinable@inline(__always)@_transparent
    public static func fabs(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Magnitude>, _ IB: Int, _ N: Int) {
        vDSP_abs(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, B, IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func mags(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Magnitude>, _ IB: Int, _ N: Int) {
        vDSP_mags(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, B, IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func floor(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        FloatLiteralType.floor(.init(.init(A)).advanced(by: 0), 2 * IA, .init(.init(B)).advanced(by: 0), 2 * IB, N)
        FloatLiteralType.floor(.init(.init(A)).advanced(by: 1), 2 * IA, .init(.init(B)).advanced(by: 1), 2 * IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func round(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        FloatLiteralType.round(.init(.init(A)).advanced(by: 0), 2 * IA, .init(.init(B)).advanced(by: 0), 2 * IB, N)
        FloatLiteralType.round(.init(.init(A)).advanced(by: 1), 2 * IA, .init(.init(B)).advanced(by: 1), 2 * IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func ceil(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        FloatLiteralType.ceil(.init(.init(A)).advanced(by: 0), 2 * IA, .init(.init(B)).advanced(by: 0), 2 * IB, N)
        FloatLiteralType.ceil(.init(.init(A)).advanced(by: 1), 2 * IA, .init(.init(B)).advanced(by: 1), 2 * IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func sqrt(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Magnitude.self, capacity: 6 * N) {
            let edx = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let edy = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let edz = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            let edw = $0.baseAddress.unsafelyUnwrapped.advanced(by: 3 * N)
            let edr = $0.baseAddress.unsafelyUnwrapped.advanced(by: 4 * N)
            let edi = $0.baseAddress.unsafelyUnwrapped.advanced(by: 5 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, edr, edi, 1, N)
            vDSP_hypot(edr, 1, edi, 1, edx, 1, N)
            vDSP_abs(edr, 1, edy, 1, N)
            vDSP_addsub(edx, 1, edy, 1, edx, 1, edy, 1, N)
            vDSP_mul(edx, 1, 0.5, edx, 1, 2 * N)
            vvsqrt(edx, edx, 2 * N)
            vDSP_fill(0.5, edz, 1, N)
            vvcopysign(edz, edr, edz, N)
            vDSP_add(edz, 1, 0.5, edz, 1, N)
            vDSP_fma(edz, 1, -1, 1, edw, 1, N)
            vDSP_vmma(edx, 1, edw, 1, edy, 1, edz, 1, edr, 1, .init(N))
            vvcopysign(edr, edi, edr, N)
            vDSP_vmma(edy, 1, edw, 1, edx, 1, edz, 1, edi, 1, .init(N))
            vDSP_ztoc(edi, edr, 1, .init(mutating: B.pointer(to: \.rawValue).unsafelyUnwrapped), IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func exp(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        FloatLiteralType.exp(.init(.init(A)), 2 * IA, .init(.init(B)), 2 * IB, N)
        if A != UnsafePointer(B) {
            FloatLiteralType.Copy(x: .init(.init(A)).advanced(by: 1) as UnsafePointer<Magnitude>, inc: 2 * IA,
                                  y: .init(.init(B)).advanced(by: 1) as UnsafeMutablePointer<Magnitude>, inc: 2 * IB,
                                  length: N)
        }
        vDSP_rect(B.pointer(to: \.rawValue).unsafelyUnwrapped, IB,
                  .init(mutating: B.pointer(to: \.rawValue).unsafelyUnwrapped), IB,
                  N)
    }
    @inlinable@inline(__always)@_transparent
    public static func log(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        vDSP_polar(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA,
                   .init(mutating: B.pointer(to: \.rawValue).unsafelyUnwrapped), IB,
                   N)
        FloatLiteralType.log(.init(.init(B)), 2 * IB,
                             .init(.init(B)), 2 * IB,
                             N)
    }
    @inlinable@inline(__always)@_transparent
    public static func sin(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Magnitude.self, capacity: 4 * N) {
            let edx = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N) // sin(x)
            let edy = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N) // cosh(y)
            let edz = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N) // cos(x)
            let edw = $0.baseAddress.unsafelyUnwrapped.advanced(by: 3 * N) // sinh(y)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, edx, edy, 1, N)
            vvsincos(edx, edx, edz, N)
            vvsinh(edy, edw, N)
            vvcosh(edy, edy, N)
            vDSP_mul(edx, 1, edy, 1, .init(.init(B)).advanced(by: 0), 2 * IB, N)
            vDSP_mul(edz, 1, edw, 1, .init(.init(B)).advanced(by: 1), 2 * IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func cos(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Magnitude.self, capacity: 4 * N) {
            let edx = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N) // cos(x)
            let edy = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N) // cosh(y)
            let edz = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N) // sin(x)
            let edw = $0.baseAddress.unsafelyUnwrapped.advanced(by: 3 * N) // sinh(y)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, edx, edy, 1, N)
            vDSP_neg(edx, 1, edx, 1, N)
            vvsincos(edx, edz, edx, N)
            vvsinh(edy, edw, N)
            vvcosh(edy, edy, N)
            vDSP_mul(edx, 1, edy, 1, .init(.init(B)).advanced(by: 0), 2 * IB, N)
            vDSP_mul(edz, 1, edw, 1, .init(.init(B)).advanced(by: 1), 2 * IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func tan(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Magnitude.self, capacity: 4 * N) {
            let edx = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let edy = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let edz = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            let edw = $0.baseAddress.unsafelyUnwrapped.advanced(by: 3 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, edx, edy, 1, N)
            vDSP_mul(edx, 1, 2, edx, 1, 2 * N)
            vvsincos(edx, edz, edw, N)
            vvcosh(edy, edx, N)
            vvsinh(edy, edy, N)
            vDSP_add(edx, 1, edw, 1, edw, 1, N) // cos(2r) + cosh(2i)
            vDSP_div(edz, 1, edw, 1, .init(.init(B)).advanced(by: 0), 2 * IB, N)
            vDSP_div(edy, 1, edw, 1, .init(.init(B)).advanced(by: 1), 2 * IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func sinh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Magnitude.self, capacity: 4 * N) {
            let edx = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let edy = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let edz = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            let edw = $0.baseAddress.unsafelyUnwrapped.advanced(by: 3 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, edx, edy, 1, N)
            vvsincos(edy, edw, edz, N)
            vvcosh(edx, edy, N)
            vvsinh(edx, edx, N)
            vDSP_mul(edx, 1, edz, 1, .init(.init(B)).advanced(by: 0), 2 * IB, .init(N))
            vDSP_mul(edy, 1, edw, 1, .init(.init(B)).advanced(by: 1), 2 * IB, .init(N))
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func cosh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Magnitude.self, capacity: 4 * N) {
            let edx = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let edy = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let edz = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            let edw = $0.baseAddress.unsafelyUnwrapped.advanced(by: 3 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, edx, edy, 1, N)
            vvsincos(edy, edw, edz, N)
            vvsinh(edx, edy, N)
            vvcosh(edx, edx, N)
            vDSP_mul(edx, 1, edz, 1, .init(.init(B)).advanced(by: 0), 2 * IB, .init(N))
            vDSP_mul(edy, 1, edw, 1, .init(.init(B)).advanced(by: 1), 2 * IB, .init(N))
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func tanh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Magnitude.self, capacity: 4 * N) {
            let edx = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let edy = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let edz = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            let edw = $0.baseAddress.unsafelyUnwrapped.advanced(by: 3 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, edx, edy, 1, N)
            vDSP_mul(edx, 1, 2, edx, 1, 2 * N)
            vvsincos(edy, edw, edz, N)
            vvsinh(edx, edy, N)
            vvcosh(edx, edx, N)
            vDSP_add(edx, 1, edz, 1, edz, 1, N)
            vDSP_div(edy, 1, edz, 1, .init(.init(B)).advanced(by: 0), 2 * IB, .init(N))
            vDSP_div(edw, 1, edz, 1, .init(.init(B)).advanced(by: 1), 2 * IB, .init(N))
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func asin(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: FloatLiteralType.self, capacity: 3 * N) {
            let x = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let y = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let z = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, x, z, 1, N)
            vDSP_add(x, 1, -1, y, 1, N)
            vDSP_add(x, 1,  1, x, 1, N)
            vDSP_hypot(x, 1, z, 1, x, 1, N)
            vDSP_hypot(y, 1, z, 1, y, 1, N)
            vDSP_addsub(x, 1, y, 1, y, 1, x, 1, N)
            vDSP_mul(x, 1, 0.5, x, 1, 2 * N)
            vvasin(x, x, N)
            vvacosh(y, y, N)
            vvcopysign(y, z, y, N)
            vDSP_ztoc(x, y, 1, .init(mutating: B.pointer(to: \.rawValue).unsafelyUnwrapped), IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func acos(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: FloatLiteralType.self, capacity: 3 * N) {
            let x = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let y = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let z = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, x, z, 1, N)
            vDSP_add(x, 1, -1, y, 1, N)
            vDSP_add(x, 1,  1, x, 1, N)
            vDSP_hypot(x, 1, z, 1, x, 1, N)
            vDSP_hypot(y, 1, z, 1, y, 1, N)
            vDSP_addsub(x, 1, y, 1, y, 1, x, 1, N)
            vDSP_mul(x, 1, 0.5, x, 1, 2 * N)
            vvacos(x, x, N)
            vvacosh(y, y, N)
            vvcopysign(y, z, y, N)
            vDSP_neg(y, 1, y, 1, N)
            vDSP_ztoc(x, y, 1, .init(mutating: B.pointer(to: \.rawValue).unsafelyUnwrapped), IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func atan(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: FloatLiteralType.self, capacity: 4 * N) {
            let x = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let y = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let z = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, x, y, 1, N)
            vDSP_hypot_zsq(x, y, 1, z, 1, N)
            vDSP_fma(z, 1,  0.5, 0.5, z, 1, N)
            vDSP_div(y, 1, z, 1, y, 1, N)
            vvatanh(y, y, N)
            vDSP_fma(z, 1, -1.0, 1.0, z, 1, N)
            vvatan2(x, z, x, N)
            vDSP_mul(x, 1, 0.5, .init(.init(B)).advanced(by: 0), 2 * IB, N)
            vDSP_mul(y, 1, 0.5, .init(.init(B)).advanced(by: 1), 2 * IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func asinh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: FloatLiteralType.self, capacity: 3 * N) {
            let x = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let y = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let z = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, z, x, 1, N)
            vDSP_add(x, 1, -1, y, 1, N)
            vDSP_add(x, 1,  1, x, 1, N)
            vDSP_hypot(x, 1, z, 1, x, 1, N)
            vDSP_hypot(y, 1, z, 1, y, 1, N)
            vDSP_addsub(x, 1, y, 1, y, 1, x, 1, N)
            vDSP_mul(x, 1, 0.5, x, 1, 2 * N)
            vvasin(x, x, N)
            vvacosh(y, y, N)
            vvcopysign(y, z, y, N)
            vDSP_ztoc(y, x, 1, .init(mutating: B.pointer(to: \.rawValue).unsafelyUnwrapped), IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func acosh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: FloatLiteralType.self, capacity: 3 * N) {
            let x = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let y = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let z = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, x, z, 1, N)
            vDSP_add(x, 1, -1, y, 1, N)
            vDSP_add(x, 1,  1, x, 1, N)
            vDSP_hypot(x, 1, z, 1, x, 1, N)
            vDSP_hypot(y, 1, z, 1, y, 1, N)
            vDSP_addsub(x, 1, y, 1, x, 1, y, 1, N)
            vDSP_mul(x, 1, 0.5, x, 1, 2 * N)
            vvacosh(x, x, N)
            vvacos(y, y, N)
            vvcopysign(y, z, y, N)
            vDSP_ztoc(x, y, 1, .init(mutating: B.pointer(to: \.rawValue).unsafelyUnwrapped), IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func atanh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: FloatLiteralType.self, capacity: 4 * N) {
            let x = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let y = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let z = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, y, x, 1, N)
            vDSP_hypot_zsq(x, y, 1, z, 1, N)
            vDSP_fma(z, 1,  0.5, 0.5, z, 1, N)
            vDSP_div(y, 1, z, 1, y, 1, N)
            vvatanh(y, y, N)
            vDSP_fma(z, 1, -1.0, 1.0, z, 1, N)
            vvatan2(x, z, x, N)
            vDSP_mul(y, 1, 0.5, .init(.init(B)).advanced(by: 0), 2 * IB, N)
            vDSP_mul(x, 1, 0.5, .init(.init(B)).advanced(by: 1), 2 * IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func fmod(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        FloatLiteralType.fmod(.init(.init(A)).advanced(by: 0), 2 * IA,
                              .init(.init(B)).advanced(by: 0), 2 * IB,
                              .init(.init(C)).advanced(by: 0), 2 * IC,
                              N)
        FloatLiteralType.fmod(.init(.init(A)).advanced(by: 1), 2 * IA,
                              .init(.init(B)).advanced(by: 1), 2 * IB,
                              .init(.init(C)).advanced(by: 1), 2 * IC, N)
    }
}
extension Complex128: vFORCEElement {
    @inlinable@inline(__always)@_transparent
    public static func fabs(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Magnitude>, _ IB: Int, _ N: Int) {
        vDSP_abs(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, B, IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func mags(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Magnitude>, _ IB: Int, _ N: Int) {
        vDSP_mags(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, B, IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func floor(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        FloatLiteralType.floor(.init(.init(A)).advanced(by: 0), 2 * IA, .init(.init(B)).advanced(by: 0), 2 * IB, N)
        FloatLiteralType.floor(.init(.init(A)).advanced(by: 1), 2 * IA, .init(.init(B)).advanced(by: 1), 2 * IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func round(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        FloatLiteralType.round(.init(.init(A)).advanced(by: 0), 2 * IA, .init(.init(B)).advanced(by: 0), 2 * IB, N)
        FloatLiteralType.round(.init(.init(A)).advanced(by: 1), 2 * IA, .init(.init(B)).advanced(by: 1), 2 * IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func ceil(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        FloatLiteralType.ceil(.init(.init(A)).advanced(by: 0), 2 * IA, .init(.init(B)).advanced(by: 0), 2 * IB, N)
        FloatLiteralType.ceil(.init(.init(A)).advanced(by: 1), 2 * IA, .init(.init(B)).advanced(by: 1), 2 * IB, N)
    }
    @inlinable@inline(__always)@_transparent
    public static func sqrt(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Magnitude.self, capacity: 6 * N) {
            let edx = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let edy = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let edz = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            let edw = $0.baseAddress.unsafelyUnwrapped.advanced(by: 3 * N)
            let edr = $0.baseAddress.unsafelyUnwrapped.advanced(by: 4 * N)
            let edi = $0.baseAddress.unsafelyUnwrapped.advanced(by: 5 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, edr, edi, 1, N)
            vDSP_hypot(edr, 1, edi, 1, edx, 1, N)
            vDSP_abs(edr, 1, edy, 1, N)
            vDSP_addsub(edx, 1, edy, 1, edx, 1, edy, 1, N)
            vDSP_mul(edx, 1, 0.5, edx, 1, 2 * N)
            vvsqrt(edx, edx, 2 * N)
            vDSP_fill(0.5, edz, 1, N)
            vvcopysign(edz, edr, edz, N)
            vDSP_add(edz, 1, 0.5, edz, 1, N)
            vDSP_fma(edz, 1, -1, 1, edw, 1, N)
            vDSP_vmmaD(edx, 1, edw, 1, edy, 1, edz, 1, edr, 1, .init(N))
            vvcopysign(edr, edi, edr, N)
            vDSP_vmmaD(edy, 1, edw, 1, edx, 1, edz, 1, edi, 1, .init(N))
            vDSP_ztoc(edi, edr, 1, .init(mutating: B.pointer(to: \.rawValue).unsafelyUnwrapped), IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func exp(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        FloatLiteralType.exp(.init(.init(A)), 2 * IA, .init(.init(B)), 2 * IB, N)
        if A != UnsafePointer(B) {
            FloatLiteralType.Copy(x: .init(.init(A)).advanced(by: 1) as UnsafePointer<Magnitude>, inc: 2 * IA,
                                  y: .init(.init(B)).advanced(by: 1) as UnsafeMutablePointer<Magnitude>, inc: 2 * IB,
                                  length: N)
        }
        vDSP_rect(B.pointer(to: \.rawValue).unsafelyUnwrapped, IB,
                  .init(mutating: B.pointer(to: \.rawValue).unsafelyUnwrapped), IB,
                  N)
    }
    @inlinable@inline(__always)@_transparent
    public static func log(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        vDSP_polar(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA,
                   .init(mutating: B.pointer(to: \.rawValue).unsafelyUnwrapped), IB,
                   N)
        FloatLiteralType.log(.init(.init(B)), 2 * IB,
                             .init(.init(B)), 2 * IB,
                             N)
    }
    @inlinable@inline(__always)@_transparent
    public static func sin(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Magnitude.self, capacity: 4 * N) {
            let edx = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N) // sin(x)
            let edy = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N) // cosh(y)
            let edz = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N) // cos(x)
            let edw = $0.baseAddress.unsafelyUnwrapped.advanced(by: 3 * N) // sinh(y)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, edx, edy, 1, N)
            vvsincos(edx, edx, edz, N)
            vvsinh(edy, edw, N)
            vvcosh(edy, edy, N)
            vDSP_mul(edx, 1, edy, 1, .init(.init(B)).advanced(by: 0), 2 * IB, N)
            vDSP_mul(edz, 1, edw, 1, .init(.init(B)).advanced(by: 1), 2 * IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func cos(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Magnitude.self, capacity: 4 * N) {
            let edx = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N) // cos(x)
            let edy = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N) // cosh(y)
            let edz = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N) // sin(x)
            let edw = $0.baseAddress.unsafelyUnwrapped.advanced(by: 3 * N) // sinh(y)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, edx, edy, 1, N)
            vDSP_neg(edx, 1, edx, 1, N)
            vvsincos(edx, edz, edx, N)
            vvsinh(edy, edw, N)
            vvcosh(edy, edy, N)
            vDSP_mul(edx, 1, edy, 1, .init(.init(B)).advanced(by: 0), 2 * IB, N)
            vDSP_mul(edz, 1, edw, 1, .init(.init(B)).advanced(by: 1), 2 * IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func tan(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Magnitude.self, capacity: 4 * N) {
            let edx = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let edy = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let edz = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            let edw = $0.baseAddress.unsafelyUnwrapped.advanced(by: 3 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, edx, edy, 1, N)
            vDSP_mul(edx, 1, 2, edx, 1, 2 * N)
            vvsincos(edx, edz, edw, N)
            vvcosh(edy, edx, N)
            vvsinh(edy, edy, N)
            vDSP_add(edx, 1, edw, 1, edw, 1, N) // cos(2r) + cosh(2i)
            vDSP_div(edz, 1, edw, 1, .init(.init(B)).advanced(by: 0), 2 * IB, N)
            vDSP_div(edy, 1, edw, 1, .init(.init(B)).advanced(by: 1), 2 * IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func sinh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Magnitude.self, capacity: 4 * N) {
            let edx = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let edy = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let edz = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            let edw = $0.baseAddress.unsafelyUnwrapped.advanced(by: 3 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, edx, edy, 1, N)
            vvsincos(edy, edw, edz, N)
            vvcosh(edx, edy, N)
            vvsinh(edx, edx, N)
            vDSP_mul(edx, 1, edz, 1, .init(.init(B)).advanced(by: 0), 2 * IB, .init(N))
            vDSP_mul(edy, 1, edw, 1, .init(.init(B)).advanced(by: 1), 2 * IB, .init(N))
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func cosh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Magnitude.self, capacity: 4 * N) {
            let edx = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let edy = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let edz = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            let edw = $0.baseAddress.unsafelyUnwrapped.advanced(by: 3 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, edx, edy, 1, N)
            vvsincos(edy, edw, edz, N)
            vvsinh(edx, edy, N)
            vvcosh(edx, edx, N)
            vDSP_mul(edx, 1, edz, 1, .init(.init(B)).advanced(by: 0), 2 * IB, .init(N))
            vDSP_mul(edy, 1, edw, 1, .init(.init(B)).advanced(by: 1), 2 * IB, .init(N))
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func tanh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: Magnitude.self, capacity: 4 * N) {
            let edx = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let edy = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let edz = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            let edw = $0.baseAddress.unsafelyUnwrapped.advanced(by: 3 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, edx, edy, 1, N)
            vDSP_mul(edx, 1, 2, edx, 1, 2 * N)
            vvsincos(edy, edw, edz, N)
            vvsinh(edx, edy, N)
            vvcosh(edx, edx, N)
            vDSP_add(edx, 1, edz, 1, edz, 1, N)
            vDSP_div(edy, 1, edz, 1, .init(.init(B)).advanced(by: 0), 2 * IB, .init(N))
            vDSP_div(edw, 1, edz, 1, .init(.init(B)).advanced(by: 1), 2 * IB, .init(N))
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func asin(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: FloatLiteralType.self, capacity: 3 * N) {
            let x = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let y = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let z = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, x, z, 1, N)
            vDSP_add(x, 1, -1, y, 1, N)
            vDSP_add(x, 1,  1, x, 1, N)
            vDSP_hypot(x, 1, z, 1, x, 1, N)
            vDSP_hypot(y, 1, z, 1, y, 1, N)
            vDSP_addsub(x, 1, y, 1, y, 1, x, 1, N)
            vDSP_mul(x, 1, 0.5, x, 1, 2 * N)
            vvasin(x, x, N)
            vvacosh(y, y, N)
            vvcopysign(y, z, y, N)
            vDSP_ztoc(x, y, 1, .init(mutating: B.pointer(to: \.rawValue).unsafelyUnwrapped), IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func acos(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: FloatLiteralType.self, capacity: 3 * N) {
            let x = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let y = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let z = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, x, z, 1, N)
            vDSP_add(x, 1, -1, y, 1, N)
            vDSP_add(x, 1,  1, x, 1, N)
            vDSP_hypot(x, 1, z, 1, x, 1, N)
            vDSP_hypot(y, 1, z, 1, y, 1, N)
            vDSP_addsub(x, 1, y, 1, y, 1, x, 1, N)
            vDSP_mul(x, 1, 0.5, x, 1, 2 * N)
            vvacos(x, x, N)
            vvacosh(y, y, N)
            vvcopysign(y, z, y, N)
            vDSP_neg(y, 1, y, 1, N)
            vDSP_ztoc(x, y, 1, .init(mutating: B.pointer(to: \.rawValue).unsafelyUnwrapped), IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func atan(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: FloatLiteralType.self, capacity: 4 * N) {
            let x = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let y = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let z = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, x, y, 1, N)
            vDSP_hypot_zsq(x, y, 1, z, 1, N)
            vDSP_fma(z, 1,  0.5, 0.5, z, 1, N)
            vDSP_div(y, 1, z, 1, y, 1, N)
            vvatanh(y, y, N)
            vDSP_fma(z, 1, -1.0, 1.0, z, 1, N)
            vvatan2(x, z, x, N)
            vDSP_mul(x, 1, 0.5, .init(.init(B)).advanced(by: 0), 2 * IB, N)
            vDSP_mul(y, 1, 0.5, .init(.init(B)).advanced(by: 1), 2 * IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func asinh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: FloatLiteralType.self, capacity: 3 * N) {
            let x = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let y = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let z = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, z, x, 1, N)
            vDSP_add(x, 1, -1, y, 1, N)
            vDSP_add(x, 1,  1, x, 1, N)
            vDSP_hypot(x, 1, z, 1, x, 1, N)
            vDSP_hypot(y, 1, z, 1, y, 1, N)
            vDSP_addsub(x, 1, y, 1, y, 1, x, 1, N)
            vDSP_mul(x, 1, 0.5, x, 1, 2 * N)
            vvasin(x, x, N)
            vvacosh(y, y, N)
            vvcopysign(y, z, y, N)
            vDSP_ztoc(y, x, 1, .init(mutating: B.pointer(to: \.rawValue).unsafelyUnwrapped), IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func acosh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: FloatLiteralType.self, capacity: 3 * N) {
            let x = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let y = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let z = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, x, z, 1, N)
            vDSP_add(x, 1, -1, y, 1, N)
            vDSP_add(x, 1,  1, x, 1, N)
            vDSP_hypot(x, 1, z, 1, x, 1, N)
            vDSP_hypot(y, 1, z, 1, y, 1, N)
            vDSP_addsub(x, 1, y, 1, x, 1, y, 1, N)
            vDSP_mul(x, 1, 0.5, x, 1, 2 * N)
            vvacosh(x, x, N)
            vvacos(y, y, N)
            vvcopysign(y, z, y, N)
            vDSP_ztoc(x, y, 1, .init(mutating: B.pointer(to: \.rawValue).unsafelyUnwrapped), IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func atanh(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafeMutablePointer<Self>, _ IB: Int, _ N: Int) {
        withUnsafeTemporaryAllocation(of: FloatLiteralType.self, capacity: 4 * N) {
            let x = $0.baseAddress.unsafelyUnwrapped.advanced(by: 0 * N)
            let y = $0.baseAddress.unsafelyUnwrapped.advanced(by: 1 * N)
            let z = $0.baseAddress.unsafelyUnwrapped.advanced(by: 2 * N)
            vDSP_ctoz(A.pointer(to: \.rawValue).unsafelyUnwrapped, IA, y, x, 1, N)
            vDSP_hypot_zsq(x, y, 1, z, 1, N)
            vDSP_fma(z, 1,  0.5, 0.5, z, 1, N)
            vDSP_div(y, 1, z, 1, y, 1, N)
            vvatanh(y, y, N)
            vDSP_fma(z, 1, -1.0, 1.0, z, 1, N)
            vvatan2(x, z, x, N)
            vDSP_mul(y, 1, 0.5, .init(.init(B)).advanced(by: 0), 2 * IB, N)
            vDSP_mul(x, 1, 0.5, .init(.init(B)).advanced(by: 1), 2 * IB, N)
        }
    }
    @inlinable@inline(__always)@_transparent
    public static func fmod(_ A: UnsafePointer<Self>, _ IA: Int, _ B: UnsafePointer<Self>, _ IB: Int, _ C: UnsafeMutablePointer<Self>, _ IC: Int, _ N: Int) {
        FloatLiteralType.fmod(.init(.init(A)).advanced(by: 0), 2 * IA,
                              .init(.init(B)).advanced(by: 0), 2 * IB,
                              .init(.init(C)).advanced(by: 0), 2 * IC,
                              N)
        FloatLiteralType.fmod(.init(.init(A)).advanced(by: 1), 2 * IA,
                              .init(.init(B)).advanced(by: 1), 2 * IB,
                              .init(.init(C)).advanced(by: 1), 2 * IC, N)
    }
}
