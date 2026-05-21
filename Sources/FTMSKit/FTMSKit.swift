import CoreBluetooth
import Combine
import Foundation

/// The central manager for discovering and connecting to FTMS fitness bikes.
///
/// ## Usage
///
/// ```swift
/// let ftms = FTMSKit()
///
/// // Scan and connect
/// for await device in ftms.scan() {
///     let bike = try await ftms.connect(to: device)
///     try await bike.requestControl()
///
///     // Stream live data
///     for await data in bike.bikeDataStream {
///         print(data)
///     }
/// }
/// ```
@MainActor
public final class FTMSKit: NSObject {

    // MARK: - Public state

    /// Whether Bluetooth is currently powered on and ready.
    @Published public private(set) var isBluetoothReady = false

    /// The currently connected bike, if any.
    @Published public private(set) var connectedBike: FTMSBike?

    // MARK: - Private

    private var centralManager: CBCentralManager!
    private var centralManagerDelegate: CentralManagerDelegate!

    private var scanContinuation: AsyncStream<FTMSDiscoveredDevice>.Continuation?
    private var connectContinuations: [UUID: CheckedContinuation<FTMSBike, Error>] = [:]

    private var discoveredPeripherals: [UUID: CBPeripheral] = [:]

    public override init() {
        super.init()
        centralManagerDelegate = CentralManagerDelegate(owner: self)
        centralManager = CBCentralManager(
            delegate: centralManagerDelegate,
            queue: .main,
            options: [CBCentralManagerOptionShowPowerAlertKey: true]
        )
    }

    // MARK: - Scanning

    /// Start scanning for FTMS indoor bikes.
    ///
    /// The returned `AsyncStream` emits a ``FTMSDiscoveredDevice`` for every advertisement
    /// received (including repeated advertisements from the same peripheral).
    /// Call ``stopScan()`` or cancel the for-await loop to stop.
    ///
    /// - Throws: ``FTMSError/bluetoothUnavailable`` or ``FTMSError/bluetoothUnauthorized``
    ///           if Bluetooth is not usable.
    public func scan() throws -> AsyncStream<FTMSDiscoveredDevice> {
        guard centralManager.state != .unauthorized else { throw FTMSError.bluetoothUnauthorized }
        guard centralManager.state != .unsupported  else { throw FTMSError.bluetoothUnavailable }

        let stream = AsyncStream<FTMSDiscoveredDevice> { [weak self] continuation in
            self?.scanContinuation = continuation
            continuation.onTermination = { [weak self] _ in
                // Capture as `let` so it's safe to hand to a @Sendable Task closure.
                let captured = self
                Task { @MainActor in
                    captured?.centralManager.stopScan()
                    captured?.scanContinuation = nil
                }
            }

            if self?.centralManager.state == .poweredOn {
                self?.startScanningInternal()
            }
            // If not yet powered on, scanning starts automatically in didUpdateState.
        }
        return stream
    }

    /// Stop an ongoing scan.
    public func stopScan() {
        centralManager.stopScan()
        scanContinuation?.finish()
        scanContinuation = nil
    }

    /// Connect to a previously discovered device.
    ///
    /// - Parameter device: A ``FTMSDiscoveredDevice`` from ``scan()``.
    /// - Returns: A fully initialised ``FTMSBike`` with services/characteristics discovered.
    /// - Throws: ``FTMSError/connectionFailed(_:)`` or ``FTMSError/serviceDiscoveryFailed``.
    public func connect(to device: FTMSDiscoveredDevice) async throws -> FTMSBike {
        let peripheral = device.peripheral
        discoveredPeripherals[peripheral.identifier] = peripheral

        return try await withCheckedThrowingContinuation { continuation in
            connectContinuations[peripheral.identifier] = continuation
            centralManager.connect(peripheral, options: nil)
        }
    }

    /// Disconnect the given bike.
    public func disconnect(_ bike: FTMSBike) {
        centralManager.cancelPeripheralConnection(bike.peripheral)
    }

    // MARK: - Internal helpers

    private func startScanningInternal() {
        centralManager.scanForPeripherals(
            withServices: [FTMSUUID.fitnessMachineService],
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
        )
    }

    // Called by the delegate bridge
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        isBluetoothReady = central.state == .poweredOn
        if central.state == .poweredOn, scanContinuation != nil {
            startScanningInternal()
        }
    }

    func centralManagerDidDiscover(
        _ peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi: NSNumber
    ) {
        let device = FTMSDiscoveredDevice(
            peripheral: peripheral,
            name: peripheral.name ?? advertisementData[CBAdvertisementDataLocalNameKey] as? String,
            rssi: rssi.intValue
        )
        scanContinuation?.yield(device)
    }

    func centralManagerDidConnect(_ peripheral: CBPeripheral) {
        let bike = FTMSBike(peripheral: peripheral, manager: self)
        connectedBike = bike

        // Discover the FTMS service
        peripheral.delegate = bike
        peripheral.discoverServices([FTMSUUID.fitnessMachineService])

        // Resolve the connect continuation once service/characteristic discovery finishes.
        // We inject a short delay to let the bike set up notifications — a production
        // implementation can use a readiness publisher instead.
        Task { @MainActor in
            // Wait for features to be populated (max 5 s).
            let deadline = Date.now.addingTimeInterval(5)
            while bike.features == nil, Date.now < deadline {
                try await Task.sleep(for: .milliseconds(100))
            }
            let cont = self.connectContinuations.removeValue(forKey: peripheral.identifier)
            cont?.resume(returning: bike)
        }
    }

    func centralManagerDidFailToConnect(_ peripheral: CBPeripheral, error: Error?) {
        let cont = connectContinuations.removeValue(forKey: peripheral.identifier)
        cont?.resume(throwing: FTMSError.connectionFailed(underlying: error))
    }

    func centralManagerDidDisconnect(_ peripheral: CBPeripheral, error: Error?) {
        if connectedBike?.peripheral === peripheral {
            connectedBike = nil
        }
        // Fail any in-flight connect continuation (shouldn't normally happen)
        let cont = connectContinuations.removeValue(forKey: peripheral.identifier)
        cont?.resume(throwing: FTMSError.connectionFailed(underlying: error))
    }
}

// MARK: - CBCentralManagerDelegate bridge
//
// CBCentralManagerDelegate cannot be implemented on a @MainActor class directly
// because the protocol predates Swift concurrency. We use a small bridge object.

// CBCentralManager is initialised with queue: .main so every callback arrives on the main
// queue. We use MainActor.assumeIsolated to satisfy the Swift concurrency checker without
// an async hop, keeping delegate calls synchronous and low-latency.
private final class CentralManagerDelegate: NSObject, CBCentralManagerDelegate {
    weak var owner: FTMSKit?

    init(owner: FTMSKit) { self.owner = owner }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        MainActor.assumeIsolated { owner?.centralManagerDidUpdateState(central) }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        MainActor.assumeIsolated {
            owner?.centralManagerDidDiscover(peripheral, advertisementData: advertisementData, rssi: RSSI)
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        MainActor.assumeIsolated { owner?.centralManagerDidConnect(peripheral) }
    }

    func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {
        MainActor.assumeIsolated { owner?.centralManagerDidFailToConnect(peripheral, error: error) }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        MainActor.assumeIsolated { owner?.centralManagerDidDisconnect(peripheral, error: error) }
    }
}
