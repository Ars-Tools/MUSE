//
//  Error.swift
//  MUSE
//
public enum LinAlgError: Swift.Error, Sendable, Equatable, CustomStringConvertible {
    case invalidDimension(String)
    case invalidArgument(String)
    case singularMatrix(operation: String, status: Int)
    case factorizationFailed(operation: String, status: Int)
    case convergenceFailed(operation: String, iterations: Int)

    public var description: String {
        switch self {
        case .invalidDimension(let message):
            "LinAlgError.invalidDimension(\(message))"
        case .invalidArgument(let message):
            "LinAlgError.invalidArgument(\(message))"
        case .singularMatrix(let operation, let status):
            "LinAlgError.singularMatrix(\(operation), status: \(status))"
        case .factorizationFailed(let operation, let status):
            "LinAlgError.factorizationFailed(\(operation), status: \(status))"
        case .convergenceFailed(let operation, let iterations):
            "LinAlgError.convergenceFailed(\(operation), iterations: \(iterations))"
        }
    }
}
