import Foundation

/// Errors that FTMSKit can throw.
public enum FTMSError: LocalizedError, Sendable {
    case bluetoothUnavailable
    case bluetoothUnauthorized
    case scanAlreadyInProgress
    case connectionFailed(underlying: Error?)
    case serviceDiscoveryFailed
    case characteristicNotFound(uuid: String)
    case controlPointTimeout
    case controlPointError(ControlPointFailure)
    case invalidData

    public enum ControlPointFailure: Sendable {
        case opcodeNotSupported
        case invalidParameter
        case operationFailed
        case controlNotPermitted
        case unknown(code: UInt8)
    }

    public var errorDescription: String? {
        switch self {
        case .bluetoothUnavailable:
            return "Bluetooth is not available on this device."
        case .bluetoothUnauthorized:
            return "Bluetooth access has not been authorised."
        case .scanAlreadyInProgress:
            return "A scan is already in progress."
        case .connectionFailed(let e):
            return "Connection failed: \(e?.localizedDescription ?? "unknown error")"
        case .serviceDiscoveryFailed:
            return "Failed to discover FTMS services on the peripheral."
        case .characteristicNotFound(let uuid):
            return "Required FTMS characteristic \(uuid) was not found."
        case .controlPointTimeout:
            return "The control point did not respond within the timeout period."
        case .controlPointError(let failure):
            return "Control point error: \(failure)"
        case .invalidData:
            return "Received malformed data from the peripheral."
        }
    }
}
