import XCTest
@testable import FTMSKit

final class IndoorBikeDataParserTests: XCTestCase {

    // MARK: - Helpers

    private func packet(flags: UInt16, bytes: [UInt8] = []) -> Data {
        var data = Data()
        data.append(UInt8(flags & 0xFF))
        data.append(UInt8(flags >> 8))
        data.append(contentsOf: bytes)
        return data
    }

    // MARK: - Speed

    func testInstantaneousSpeed() throws {
        // 250 raw → 2.50 km/h  (resolution 0.01)
        let data = packet(flags: 0x0000, bytes: [0xFA, 0x00])
        let result = try IndoorBikeDataParser.parse(data)
        let speed = try XCTUnwrap(result.instantaneousSpeed)
        XCTAssertEqual(speed, 2.50, accuracy: 0.001)
    }

    func testSpeedAbsentWhenMoreDataSet() throws {
        // moreData bit 0 is set → no speed field; average speed (bit 1) is present
        // averageSpeed 1000 raw = 10.00 km/h
        let data = packet(flags: 0x0003, bytes: [0xE8, 0x03])
        let result = try IndoorBikeDataParser.parse(data)
        XCTAssertNil(result.instantaneousSpeed)
        let avg = try XCTUnwrap(result.averageSpeed)
        XCTAssertEqual(avg, 10.00, accuracy: 0.001)
    }

    // MARK: - Cadence

    func testInstantaneousCadence() throws {
        // flags: speed (bit 0 clear) + instantaneousCadence (bit 2)
        // cadence raw 180 → 90.0 rpm (resolution 0.5)
        let data = packet(flags: 0x0004, bytes: [0x00, 0x00, 0xB4, 0x00])
        let result = try IndoorBikeDataParser.parse(data)
        let cadence = try XCTUnwrap(result.instantaneousCadence)
        XCTAssertEqual(cadence, 90.0, accuracy: 0.1)
    }

    func testCadenceResolution() throws {
        // raw = 1 → 0.5 rpm
        let data = packet(flags: 0x0004, bytes: [0x00, 0x00, 0x01, 0x00])
        let result = try IndoorBikeDataParser.parse(data)
        let cadence = try XCTUnwrap(result.instantaneousCadence)
        XCTAssertEqual(cadence, 0.5, accuracy: 0.01)
    }

    // MARK: - Power

    func testInstantaneousPowerPositive() throws {
        // flags: speed + instantaneousPower (bit 6); power = 250 W
        let data = packet(flags: 0x0040, bytes: [0x00, 0x00, 0xFA, 0x00])
        let result = try IndoorBikeDataParser.parse(data)
        XCTAssertEqual(result.instantaneousPower, 250)
    }

    func testInstantaneousPowerNegative() throws {
        // sint16 -10 W LE = 0xF6 0xFF
        let data = packet(flags: 0x0040, bytes: [0x00, 0x00, 0xF6, 0xFF])
        let result = try IndoorBikeDataParser.parse(data)
        XCTAssertEqual(result.instantaneousPower, -10)
    }

    // MARK: - Total Distance

    func testTotalDistance() throws {
        // flags: speed + totalDistance (bit 4)
        // 1000 m = 0x0003E8 → bytes [0xE8, 0x03, 0x00]
        let data = packet(flags: 0x0010, bytes: [0x00, 0x00, 0xE8, 0x03, 0x00])
        let result = try IndoorBikeDataParser.parse(data)
        XCTAssertEqual(result.totalDistance, 1000)
    }

    // MARK: - Heart Rate

    func testHeartRate() throws {
        // flags: speed + heartRate (bit 9); 0x96 = 150 bpm
        let data = packet(flags: 0x0200, bytes: [0x00, 0x00, 0x96])
        let result = try IndoorBikeDataParser.parse(data)
        XCTAssertEqual(result.heartRate, 150)
    }

    // MARK: - Expended Energy

    func testExpendedEnergy() throws {
        // flags: speed + expendedEnergy (bit 8)
        // total=500, perHour=300, perMinute=5
        let data = packet(flags: 0x0100, bytes: [
            0x00, 0x00,   // speed = 0
            0xF4, 0x01,   // total = 500 LE
            0x2C, 0x01,   // perHour = 300 LE
            0x05          // perMinute = 5
        ])
        let result = try IndoorBikeDataParser.parse(data)
        XCTAssertEqual(result.totalEnergy, 500)
        XCTAssertEqual(result.energyPerHour, 300)
        XCTAssertEqual(result.energyPerMinute, 5)
    }

    // MARK: - Elapsed / Remaining Time

    func testElapsedTime() throws {
        // flags: speed + elapsedTime (bit 11); 900 s = 0x0384
        let data = packet(flags: 0x0800, bytes: [0x00, 0x00, 0x84, 0x03])
        let result = try IndoorBikeDataParser.parse(data)
        XCTAssertEqual(result.elapsedTime, 900)
    }

    func testRemainingTime() throws {
        // flags: speed + remainingTime (bit 12); 60 s
        let data = packet(flags: 0x1000, bytes: [0x00, 0x00, 0x3C, 0x00])
        let result = try IndoorBikeDataParser.parse(data)
        XCTAssertEqual(result.remainingTime, 60)
    }

    // MARK: - Multi-field packet

    func testRealisticMultiFieldPacket() throws {
        // Flags: speed | instantaneousCadence (bit2) | instantaneousPower (bit6) | elapsedTime (bit11)
        //      = 0b0000_1000_0100_0100 = 0x0844
        let data = packet(flags: 0x0844, bytes: [
            0x00, 0x00,  // speed = 0.00 km/h
            0xB4, 0x00,  // cadence = 180 raw → 90.0 rpm
            0xC8, 0x00,  // power = 200 W
            0x2C, 0x01   // elapsedTime = 300 s
        ])
        let result = try IndoorBikeDataParser.parse(data)
        let speed   = try XCTUnwrap(result.instantaneousSpeed)
        let cadence = try XCTUnwrap(result.instantaneousCadence)
        XCTAssertEqual(speed,   0.00, accuracy: 0.001)
        XCTAssertEqual(cadence, 90.0, accuracy: 0.1)
        XCTAssertEqual(result.instantaneousPower, 200)
        XCTAssertEqual(result.elapsedTime, 300)
        XCTAssertNil(result.heartRate)
        XCTAssertNil(result.totalDistance)
    }

    // MARK: - Error handling

    func testThrowsOnTooShortPacket() {
        XCTAssertThrowsError(try IndoorBikeDataParser.parse(Data([0x00]))) { error in
            XCTAssertEqual(error as? FTMSError, FTMSError.invalidData)
        }
    }

    func testThrowsOnTruncatedField() {
        // Flags say speed is present but only 1 byte provided instead of 2
        XCTAssertThrowsError(try IndoorBikeDataParser.parse(Data([0x00, 0x00, 0xAB]))) { error in
            XCTAssertEqual(error as? FTMSError, FTMSError.invalidData)
        }
    }
}

// MARK: -

final class MachineStatusParserTests: XCTestCase {

    func testReset() {
        let result = MachineStatusParser.parse(Data([0x01]))
        guard case .reset = result else { return XCTFail("Expected .reset, got \(result)") }
    }

    func testTargetPowerChanged() {
        // opcode 0x08, power = 150 W LE
        let result = MachineStatusParser.parse(Data([0x08, 0x96, 0x00]))
        guard case .targetPowerChanged(let watts) = result else {
            return XCTFail("Expected .targetPowerChanged, got \(result)")
        }
        XCTAssertEqual(watts, 150)
    }

    func testControlPermissionLost() {
        let result = MachineStatusParser.parse(Data([0xFF]))
        guard case .controlPermissionLost = result else {
            return XCTFail("Expected .controlPermissionLost, got \(result)")
        }
    }

    func testUnknownOpcode() {
        let result = MachineStatusParser.parse(Data([0xAA, 0x01]))
        guard case .unknown(let opcode, _) = result else {
            return XCTFail("Expected .unknown, got \(result)")
        }
        XCTAssertEqual(opcode, 0xAA)
    }
}

// MARK: -

final class SupportedRangeParserTests: XCTestCase {

    func testResistanceRange() throws {
        // min = 10 raw (1.0), max = 200 raw (20.0), increment = 10 raw (1.0) — sint16 LE
        let data = Data([0x0A, 0x00, 0xC8, 0x00, 0x0A, 0x00])
        let range = try XCTUnwrap(SupportedRangeParser.parseResistance(data))
        XCTAssertEqual(range.lowerBound, 1.0,  accuracy: 0.01)
        XCTAssertEqual(range.upperBound, 20.0, accuracy: 0.01)
    }

    func testPowerRange() throws {
        // min = 0 W, max = 1000 W
        let data = Data([0x00, 0x00, 0xE8, 0x03, 0x01, 0x00])
        let range = try XCTUnwrap(SupportedRangeParser.parsePower(data))
        XCTAssertEqual(range.lowerBound, 0)
        XCTAssertEqual(range.upperBound, 1000)
    }
}

// MARK: - FTMSError equatable conformance for tests

extension FTMSError: Equatable {
    public static func == (lhs: FTMSError, rhs: FTMSError) -> Bool {
        switch (lhs, rhs) {
        case (.invalidData, .invalidData): return true
        case (.bluetoothUnavailable, .bluetoothUnavailable): return true
        case (.bluetoothUnauthorized, .bluetoothUnauthorized): return true
        case (.controlPointTimeout, .controlPointTimeout): return true
        default: return false
        }
    }
}
