import CoreBluetooth
import Combine
import Foundation

/// A connected FTMS indoor bike peripheral.
///
/// Obtain an instance via ``FTMSKit/connect(to:)``.  Subscribe to
/// ``bikeDataPublisher`` or iterate ``bikeDataStream`` to receive live metrics.
/// Use the ``control`` namespace to send commands.
@MainActor
public final class FTMSBike: NSObject, Sendable {

    // MARK: - Public state

    /// Human-readable name of the peripheral (may be nil if not advertised).
    public let name: String?

    /// Capabilities read from the Fitness Machine Feature characteristic.
    /// Available after the connection is fully established.
    @Published public private(set) var features: MachineFeatures?

    /// The most recently received bike data packet.
    @Published public private(set) var latestData: BikeData?

    /// Publisher that emits every incoming ``BikeData`` notification.
    public var bikeDataPublisher: AnyPublisher<BikeData, Never> {
        bikeDataSubject.eraseToAnyPublisher()
    }

    /// Publisher that emits every incoming ``MachineStatus`` notification.
    public var machineStatusPublisher: AnyPublisher<MachineStatus, Never> {
        machineStatusSubject.eraseToAnyPublisher()
    }

    /// AsyncStream of bike data packets for use with structured concurrency.
    public var bikeDataStream: AsyncStream<BikeData> {
        AsyncStream { [weak self] continuation in
            guard let self else { continuation.finish(); return }
            let cancellable = self.bikeDataPublisher.sink { continuation.yield($0) }
            continuation.onTermination = { _ in cancellable.cancel() }
        }
    }

    // MARK: - Internal

    let peripheral: CBPeripheral
    private weak var manager: FTMSKit?

    private let bikeDataSubject      = PassthroughSubject<BikeData, Never>()
    private let machineStatusSubject = PassthroughSubject<MachineStatus, Never>()

    private var controlPointCharacteristic: CBCharacteristic?
    private var pendingControlContinuation: CheckedContinuation<Void, Error>?

    // Timeout for control-point responses (seconds).
    private let controlPointTimeout: TimeInterval = 5

    init(peripheral: CBPeripheral, manager: FTMSKit) {
        self.peripheral = peripheral
        self.name = peripheral.name
        self.manager = manager
        super.init()
        peripheral.delegate = self
    }

    // MARK: - Control commands

    /// Request exclusive write control of the fitness machine.
    /// Must be called before issuing any other control commands.
    public func requestControl() async throws {
        try await sendControlPoint(data: Data([ControlPointOpcode.requestControl.rawValue]))
    }

    /// Reset the fitness machine to its initial state.
    public func reset() async throws {
        try await sendControlPoint(data: Data([ControlPointOpcode.reset.rawValue]))
    }

    /// Start or resume the fitness machine.
    public func start() async throws {
        try await sendControlPoint(data: Data([ControlPointOpcode.startOrResume.rawValue]))
    }

    /// Stop or pause the fitness machine.
    /// - Parameter pause: `true` to pause, `false` to stop.
    public func stopOrPause(pause: Bool = false) async throws {
        let param: UInt8 = pause ? 0x02 : 0x01
        try await sendControlPoint(data: Data([ControlPointOpcode.stopOrPause.rawValue, param]))
    }

    /// Set the target resistance level. Resolution: 0.1 (value is multiplied by 10 before sending).
    public func setTargetResistanceLevel(_ level: Double) async throws {
        let raw = Int16(level * 10)
        var data = Data([ControlPointOpcode.setTargetResistanceLevel.rawValue])
        data.append(contentsOf: withUnsafeBytes(of: raw.littleEndian, Array.init))
        try await sendControlPoint(data: data)
    }

    /// Set the target power in watts.
    public func setTargetPower(_ watts: Int) async throws {
        let raw = Int16(clamping: watts)
        var data = Data([ControlPointOpcode.setTargetPower.rawValue])
        data.append(contentsOf: withUnsafeBytes(of: raw.littleEndian, Array.init))
        try await sendControlPoint(data: data)
    }

    /// Enter ERG mode at the given target power.
    ///
    /// Bundles the typical setup sequence — request control, start the session,
    /// then set the target power. A trainer that is already started (e.g. a Kickr
    /// that auto-started when pedalling began) reports `operationFailed` for the
    /// redundant Start; that case is treated as success since the end state is
    /// what the caller asked for.
    ///
    /// - Parameter targetWatts: Target wattage. Clamped to a signed 16-bit value.
    public func enterErgMode(targetWatts: Int) async throws {
        try await requestControl()
        do {
            try await start()
        } catch FTMSError.controlPointError(.operationFailed) {
            // Already started — acceptable.
        }
        try await setTargetPower(targetWatts)
    }

    /// Set the target heart rate in bpm.
    public func setTargetHeartRate(_ bpm: Int) async throws {
        try await sendControlPoint(data: Data([
            ControlPointOpcode.setTargetHeartRate.rawValue,
            UInt8(clamping: bpm)
        ]))
    }

    /// Request a spin-down calibration.
    ///
    /// After this returns the trainer will drive the user through the procedure
    /// by emitting ``MachineStatus/spinDownStatus(_:)`` notifications on the
    /// machine status characteristic. Subscribe to ``machineStatusPublisher`` to
    /// observe progress (`stopPedaling`, `success`, `error`).
    ///
    /// - Parameter command: Whether to ``SpinDownCommand/start`` a new
    ///                      calibration (default) or ``SpinDownCommand/ignore``
    ///                      an in-progress one.
    public func requestSpinDownCalibration(_ command: SpinDownCommand = .start) async throws {
        try await sendControlPoint(data: Data([
            ControlPointOpcode.spinDownControl.rawValue,
            command.rawValue
        ]))
    }

    /// Set indoor bike simulation parameters for virtual riding.
    /// - Parameters:
    ///   - windSpeedMS: Wind speed in m/s (positive = headwind). Resolution 0.001.
    ///   - gradePercent: Road gradient in %. Resolution 0.01.
    ///   - rollingResistanceCoeff: Rolling resistance coefficient (Crr). Resolution 0.0001.
    ///   - windResistanceCoeff: Wind resistance coefficient (Cw) in kg/m. Resolution 0.01.
    public func setSimulationParameters(
        windSpeedMS: Double,
        gradePercent: Double,
        rollingResistanceCoeff: Double,
        windResistanceCoeff: Double
    ) async throws {
        var data = Data([ControlPointOpcode.setIndoorBikeSimulationParams.rawValue])
        let wind   = Int16(windSpeedMS * 1000)
        let grade  = Int16(gradePercent * 100)
        let crr    = UInt8(clamping: Int(rollingResistanceCoeff * 10000))
        let cw     = UInt8(clamping: Int(windResistanceCoeff * 100))
        data.append(contentsOf: withUnsafeBytes(of: wind.littleEndian,  Array.init))
        data.append(contentsOf: withUnsafeBytes(of: grade.littleEndian, Array.init))
        data.append(crr)
        data.append(cw)
        try await sendControlPoint(data: data)
    }

    // MARK: - Private

    private func sendControlPoint(data: Data) async throws {
        guard let cp = controlPointCharacteristic else {
            throw FTMSError.characteristicNotFound(uuid: FTMSUUID.fitnessMachineControlPoint.uuidString)
        }

        return try await withCheckedThrowingContinuation { continuation in
            self.pendingControlContinuation = continuation
            peripheral.writeValue(data, for: cp, type: .withResponse)

            // Timeout guard
            Task {
                try await Task.sleep(for: .seconds(self.controlPointTimeout))
                if let cont = self.pendingControlContinuation {
                    self.pendingControlContinuation = nil
                    cont.resume(throwing: FTMSError.controlPointTimeout)
                }
            }
        }
    }

    // MARK: - Package-internal hooks called by the CBPeripheral delegate

    func didDiscoverServices() {
        guard let service = peripheral.services?.first(where: {
            $0.uuid == FTMSUUID.fitnessMachineService
        }) else { return }

        peripheral.discoverCharacteristics([
            FTMSUUID.fitnessMachineFeature,
            FTMSUUID.indoorBikeData,
            FTMSUUID.fitnessMachineStatus,
            FTMSUUID.fitnessMachineControlPoint,
            FTMSUUID.supportedResistanceLevelRange,
            FTMSUUID.supportedPowerRange,
        ], for: service)
    }

    func didDiscoverCharacteristics(for service: CBService) {
        let chars = service.characteristics ?? []

        for char in chars {
            switch char.uuid {
            case FTMSUUID.fitnessMachineFeature,
                 FTMSUUID.supportedResistanceLevelRange,
                 FTMSUUID.supportedPowerRange:
                peripheral.readValue(for: char)

            case FTMSUUID.indoorBikeData,
                 FTMSUUID.fitnessMachineStatus:
                peripheral.setNotifyValue(true, for: char)

            case FTMSUUID.fitnessMachineControlPoint:
                controlPointCharacteristic = char
                peripheral.setNotifyValue(true, for: char)

            default:
                break
            }
        }
    }

    func didUpdateValue(for characteristic: CBCharacteristic) {
        guard let data = characteristic.value else { return }

        switch characteristic.uuid {
        case FTMSUUID.indoorBikeData:
            if let parsed = try? IndoorBikeDataParser.parse(data) {
                latestData = parsed
                bikeDataSubject.send(parsed)
            }

        case FTMSUUID.fitnessMachineStatus:
            let status = MachineStatusParser.parse(data)
            machineStatusSubject.send(status)

        case FTMSUUID.fitnessMachineControlPoint:
            handleControlPointResponse(data)

        case FTMSUUID.fitnessMachineFeature:
            if let parsed = try? MachineFeaturesParser.parse(data) {
                features = parsed
            }

        case FTMSUUID.supportedResistanceLevelRange,
             FTMSUUID.supportedPowerRange:
            mergeRangeCharacteristic(characteristic.uuid, data: data)

        default:
            break
        }
    }

    private func handleControlPointResponse(_ data: Data) {
        // Response format: opcode 0x80, request opcode, result code
        guard data.count >= 3,
              data.readUInt8(at: 0) == ControlPointOpcode.responseCode.rawValue
        else { return }

        let resultCode = data.readUInt8(at: 2)
        let continuation = pendingControlContinuation
        pendingControlContinuation = nil

        if resultCode == ControlPointResultCode.success.rawValue {
            continuation?.resume()
        } else {
            let failure: FTMSError.ControlPointFailure
            switch resultCode {
            case ControlPointResultCode.opcodeNotSupported.rawValue:  failure = .opcodeNotSupported
            case ControlPointResultCode.invalidParameter.rawValue:    failure = .invalidParameter
            case ControlPointResultCode.operationFailed.rawValue:     failure = .operationFailed
            case ControlPointResultCode.controlNotPermitted.rawValue: failure = .controlNotPermitted
            default: failure = .unknown(code: resultCode)
            }
            continuation?.resume(throwing: FTMSError.controlPointError(failure))
        }
    }

    private func mergeRangeCharacteristic(_ uuid: CBUUID, data: Data) {
        guard let current = features else { return }
        var resistanceRange = current.supportedResistanceRange
        var powerRange = current.supportedPowerRange

        if uuid == FTMSUUID.supportedResistanceLevelRange {
            resistanceRange = SupportedRangeParser.parseResistance(data)
        } else if uuid == FTMSUUID.supportedPowerRange {
            powerRange = SupportedRangeParser.parsePower(data)
        }

        // Re-create the struct with updated ranges
        features = MachineFeatures(
            machineFlags: current._machineFlags,
            targetFlags: current._targetFlags,
            supportedResistanceRange: resistanceRange,
            supportedPowerRange: powerRange
        )
    }
}

// MARK: - CBPeripheralDelegate

extension FTMSBike: @preconcurrency CBPeripheralDelegate {

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        didDiscoverServices()
    }

    public func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        didDiscoverCharacteristics(for: service)
    }

    public func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil else { return }
        didUpdateValue(for: characteristic)
    }

    public func peripheral(
        _ peripheral: CBPeripheral,
        didWriteValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        // Write errors that arrive here instead of via notification (e.g. when
        // indicate isn't set up yet) are handled as failures.
        if let error, characteristic.uuid == FTMSUUID.fitnessMachineControlPoint {
            let cont = pendingControlContinuation
            pendingControlContinuation = nil
            cont?.resume(throwing: FTMSError.connectionFailed(underlying: error))
        }
    }
}
