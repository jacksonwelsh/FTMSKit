import CoreBluetooth
import Foundation

/// A bike peripheral found during a scan, before a connection is established.
public struct FTMSDiscoveredDevice: Identifiable, @unchecked Sendable {
    /// The Core Bluetooth peripheral. Do not retain strongly — use ``id`` for identity.
    public let peripheral: CBPeripheral

    /// Unique stable identifier for this peripheral.
    public var id: UUID { peripheral.identifier }

    /// Display name (from the advertisement or the peripheral name property).
    public let name: String?

    /// Signal strength in dBm at the time of discovery.
    public let rssi: Int

    init(peripheral: CBPeripheral, name: String?, rssi: Int) {
        self.peripheral = peripheral
        self.name = name
        self.rssi = rssi
    }
}
