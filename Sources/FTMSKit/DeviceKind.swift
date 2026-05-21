import Foundation

/// Identifies the manufacturer / product family of a discovered FTMS device.
///
/// Discovery uses the peripheral's advertised name, since FTMS itself does not
/// expose a manufacturer field via the standard service. Pattern matching is
/// case-insensitive.
public enum DeviceKind: Sendable, Equatable {

    /// A Wahoo Kickr smart trainer (Kickr, Kickr Core, Kickr Bike, Kickr Move,
    /// Kickr Snap, Kickr Rollr — anything advertising "KICKR …").
    case wahooKickr

    /// Any other FTMS-compatible bike or trainer.
    case generic

    /// Infer the device kind from an advertised name.
    public static func detect(name: String?) -> DeviceKind {
        guard let name, !name.isEmpty else { return .generic }
        let upper = name.uppercased()
        if upper.hasPrefix("KICKR") { return .wahooKickr }
        return .generic
    }
}

public extension FTMSDiscoveredDevice {
    /// Best-effort inference of which manufacturer / product family the
    /// peripheral belongs to, based on its advertised name.
    var kind: DeviceKind { DeviceKind.detect(name: name) }
}
