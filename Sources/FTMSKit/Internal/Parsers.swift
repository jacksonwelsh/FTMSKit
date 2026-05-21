import Foundation

// MARK: - Indoor Bike Data parser

enum IndoorBikeDataParser {

    /// Parse a raw Indoor Bike Data notification (characteristic 0x2AD2) into a ``BikeData`` value.
    static func parse(_ data: Data, timestamp: Date = Date()) throws -> BikeData {
        guard data.count >= 2 else { throw FTMSError.invalidData }

        let flags = IndoorBikeDataFlags(rawValue: data.readUInt16LE(at: 0))
        var offset = 2

        // Instantaneous Speed — present when the "More Data" bit is *clear*
        var instantaneousSpeed: Double?
        if !flags.contains(.moreData) {
            guard data.count >= offset + 2 else { throw FTMSError.invalidData }
            instantaneousSpeed = Double(data.readUInt16LE(at: offset)) / 100.0  // res 0.01 km/h
            offset += 2
        }

        var averageSpeed: Double?
        if flags.contains(.averageSpeed) {
            guard data.count >= offset + 2 else { throw FTMSError.invalidData }
            averageSpeed = Double(data.readUInt16LE(at: offset)) / 100.0
            offset += 2
        }

        var instantaneousCadence: Double?
        if flags.contains(.instantaneousCadence) {
            guard data.count >= offset + 2 else { throw FTMSError.invalidData }
            instantaneousCadence = Double(data.readUInt16LE(at: offset)) / 2.0  // res 0.5 rpm
            offset += 2
        }

        var averageCadence: Double?
        if flags.contains(.averageCadence) {
            guard data.count >= offset + 2 else { throw FTMSError.invalidData }
            averageCadence = Double(data.readUInt16LE(at: offset)) / 2.0
            offset += 2
        }

        var totalDistance: Int?
        if flags.contains(.totalDistance) {
            guard data.count >= offset + 3 else { throw FTMSError.invalidData }
            totalDistance = Int(data.readUInt24LE(at: offset))
            offset += 3
        }

        var resistanceLevel: Int?
        if flags.contains(.resistanceLevel) {
            guard data.count >= offset + 2 else { throw FTMSError.invalidData }
            resistanceLevel = Int(data.readInt16LE(at: offset))
            offset += 2
        }

        var instantaneousPower: Int?
        if flags.contains(.instantaneousPower) {
            guard data.count >= offset + 2 else { throw FTMSError.invalidData }
            instantaneousPower = Int(data.readInt16LE(at: offset))
            offset += 2
        }

        var averagePower: Int?
        if flags.contains(.averagePower) {
            guard data.count >= offset + 2 else { throw FTMSError.invalidData }
            averagePower = Int(data.readInt16LE(at: offset))
            offset += 2
        }

        // Expended Energy: total (UInt16) + per hour (UInt16) + per minute (UInt8) = 5 bytes
        var totalEnergy: Int?
        var energyPerHour: Int?
        var energyPerMinute: Int?
        if flags.contains(.expendedEnergy) {
            guard data.count >= offset + 5 else { throw FTMSError.invalidData }
            totalEnergy    = Int(data.readUInt16LE(at: offset))
            energyPerHour  = Int(data.readUInt16LE(at: offset + 2))
            energyPerMinute = Int(data.readUInt8(at: offset + 4))
            offset += 5
        }

        var heartRate: Int?
        if flags.contains(.heartRate) {
            guard data.count >= offset + 1 else { throw FTMSError.invalidData }
            heartRate = Int(data.readUInt8(at: offset))
            offset += 1
        }

        var metabolicEquivalent: Double?
        if flags.contains(.metabolicEquivalent) {
            guard data.count >= offset + 1 else { throw FTMSError.invalidData }
            metabolicEquivalent = Double(data.readUInt8(at: offset)) / 10.0  // res 0.1 METs
            offset += 1
        }

        var elapsedTime: Int?
        if flags.contains(.elapsedTime) {
            guard data.count >= offset + 2 else { throw FTMSError.invalidData }
            elapsedTime = Int(data.readUInt16LE(at: offset))
            offset += 2
        }

        var remainingTime: Int?
        if flags.contains(.remainingTime) {
            guard data.count >= offset + 2 else { throw FTMSError.invalidData }
            remainingTime = Int(data.readUInt16LE(at: offset))
        }

        return BikeData(
            instantaneousSpeed: instantaneousSpeed,
            averageSpeed: averageSpeed,
            instantaneousCadence: instantaneousCadence,
            averageCadence: averageCadence,
            totalDistance: totalDistance,
            resistanceLevel: resistanceLevel,
            instantaneousPower: instantaneousPower,
            averagePower: averagePower,
            totalEnergy: totalEnergy,
            energyPerHour: energyPerHour,
            energyPerMinute: energyPerMinute,
            heartRate: heartRate,
            metabolicEquivalent: metabolicEquivalent,
            elapsedTime: elapsedTime,
            remainingTime: remainingTime,
            timestamp: timestamp
        )
    }
}

// MARK: - Machine Features parser

enum MachineFeaturesParser {

    static func parse(_ data: Data) throws -> MachineFeatures {
        guard data.count >= 8 else { throw FTMSError.invalidData }
        let machineFlags = UInt32(data.readUInt8(at: 0))
            | UInt32(data.readUInt8(at: 1)) << 8
            | UInt32(data.readUInt8(at: 2)) << 16
            | UInt32(data.readUInt8(at: 3)) << 24
        let targetFlags = UInt32(data.readUInt8(at: 4))
            | UInt32(data.readUInt8(at: 5)) << 8
            | UInt32(data.readUInt8(at: 6)) << 16
            | UInt32(data.readUInt8(at: 7)) << 24
        return MachineFeatures(machineFlags: machineFlags, targetFlags: targetFlags)
    }
}

// MARK: - Machine Status parser

enum MachineStatusParser {

    static func parse(_ data: Data) -> MachineStatus {
        guard !data.isEmpty else { return .unknown(opcode: 0xFF, data: data) }
        let opcode = data.readUInt8(at: 0)

        switch opcode {
        case 0x01:
            return .reset
        case 0x02:
            let isPause = data.count >= 2 && data.readUInt8(at: 1) == 0x02
            return .stoppedOrPausedByUser(pause: isPause)
        case 0x03:
            return .stoppedBySafetyKey
        case 0x04:
            return .startedOrResumedByUser
        case 0x05:
            guard data.count >= 3 else { return .unknown(opcode: opcode, data: data) }
            return .targetSpeedChanged(speed: Double(data.readUInt16LE(at: 1)) / 100.0)
        case 0x06:
            guard data.count >= 3 else { return .unknown(opcode: opcode, data: data) }
            return .targetInclinationChanged(inclination: Double(data.readInt16LE(at: 1)) / 10.0)
        case 0x07:
            guard data.count >= 3 else { return .unknown(opcode: opcode, data: data) }
            return .targetResistanceLevelChanged(level: Double(data.readInt16LE(at: 1)) / 10.0)
        case 0x08:
            guard data.count >= 3 else { return .unknown(opcode: opcode, data: data) }
            return .targetPowerChanged(watts: Int(data.readInt16LE(at: 1)))
        case 0x09:
            guard data.count >= 2 else { return .unknown(opcode: opcode, data: data) }
            return .targetHeartRateChanged(bpm: Int(data.readUInt8(at: 1)))
        case 0x0A:
            guard data.count >= 3 else { return .unknown(opcode: opcode, data: data) }
            return .targetedExpendedEnergyChanged(kcal: Int(data.readUInt16LE(at: 1)))
        case 0x0B:
            guard data.count >= 3 else { return .unknown(opcode: opcode, data: data) }
            return .targetedStepCountChanged(steps: Int(data.readUInt16LE(at: 1)))
        case 0x0C:
            guard data.count >= 3 else { return .unknown(opcode: opcode, data: data) }
            return .targetedStrideCountChanged(strides: Int(data.readUInt16LE(at: 1)))
        case 0x0D:
            guard data.count >= 4 else { return .unknown(opcode: opcode, data: data) }
            return .targetedDistanceChanged(metres: Int(data.readUInt24LE(at: 1)))
        case 0x0E:
            guard data.count >= 3 else { return .unknown(opcode: opcode, data: data) }
            return .targetedTrainingTimeChanged(seconds: Int(data.readUInt16LE(at: 1)))
        case 0x12:
            // Wind speed (sint16 * 0.001 m/s), grade (sint16 * 0.01 %), CRR (uint8 * 0.0001), CW (uint8 * 0.01 kg/m)
            guard data.count >= 7 else { return .unknown(opcode: opcode, data: data) }
            let windSpeed  = Double(data.readInt16LE(at: 1)) / 1000.0
            let grade      = Double(data.readInt16LE(at: 3)) / 100.0
            let crr        = Double(data.readUInt8(at: 5)) / 10000.0
            let cw         = Double(data.readUInt8(at: 6)) / 100.0
            return .indoorBikeSimulationParametersChanged(
                windSpeedMS: windSpeed, gradePercent: grade,
                rollingResistanceCoeff: crr, windResistanceCoeff: cw)
        case 0x13:
            guard data.count >= 3 else { return .unknown(opcode: opcode, data: data) }
            return .wheelCircumferenceChanged(mm: Double(data.readUInt16LE(at: 1)) / 10.0)
        case 0x14:
            guard data.count >= 2 else { return .unknown(opcode: opcode, data: data) }
            let status = MachineStatus.SpinDownStatus(rawValue: data.readUInt8(at: 1)) ?? .error
            return .spinDownStatus(status)
        case 0x15:
            guard data.count >= 3 else { return .unknown(opcode: opcode, data: data) }
            return .targetedCadenceChanged(rpm: Double(data.readUInt16LE(at: 1)) / 2.0)
        case 0xFF:
            return .controlPermissionLost
        default:
            return .unknown(opcode: opcode, data: data)
        }
    }
}

// MARK: - Supported Range parsers

enum SupportedRangeParser {

    /// Parses a Supported Resistance Level Range characteristic: min (sint16), max (sint16), increment (sint16), all * 0.1
    static func parseResistance(_ data: Data) -> ClosedRange<Double>? {
        guard data.count >= 4 else { return nil }
        let min = Double(data.readInt16LE(at: 0)) / 10.0
        let max = Double(data.readInt16LE(at: 2)) / 10.0
        guard min <= max else { return nil }
        return min...max
    }

    /// Parses a Supported Power Range characteristic: min (sint16), max (sint16), increment (uint16), all in Watts.
    static func parsePower(_ data: Data) -> ClosedRange<Int>? {
        guard data.count >= 4 else { return nil }
        let min = Int(data.readInt16LE(at: 0))
        let max = Int(data.readInt16LE(at: 2))
        guard min <= max else { return nil }
        return min...max
    }
}
