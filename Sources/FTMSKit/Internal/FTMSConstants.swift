import CoreBluetooth

/// GATT UUIDs defined by the Fitness Machine Service Profile specification.
enum FTMSUUID {
    // MARK: - Services
    static let fitnessMachineService        = CBUUID(string: "1826")

    // MARK: - Characteristics
    static let fitnessMachineFeature        = CBUUID(string: "2ACC")
    static let indoorBikeData               = CBUUID(string: "2AD2")
    static let trainingStatus               = CBUUID(string: "2AD3")
    static let supportedSpeedRange          = CBUUID(string: "2AD4")
    static let supportedInclinationRange    = CBUUID(string: "2AD5")
    static let supportedResistanceLevelRange = CBUUID(string: "2AD6")
    static let supportedHeartRateRange      = CBUUID(string: "2AD7")
    static let supportedPowerRange          = CBUUID(string: "2AD8")
    static let fitnessMachineControlPoint   = CBUUID(string: "2AD9")
    static let fitnessMachineStatus         = CBUUID(string: "2ADA")
}

/// Opcodes for the Fitness Machine Control Point characteristic.
enum ControlPointOpcode: UInt8 {
    case requestControl             = 0x00
    case reset                      = 0x01
    case setTargetSpeed             = 0x02
    case setTargetInclination       = 0x03
    case setTargetResistanceLevel   = 0x04
    case setTargetPower             = 0x05
    case setTargetHeartRate         = 0x06
    case startOrResume              = 0x07
    case stopOrPause                = 0x08
    case setTargetExpendedEnergy    = 0x09
    case setTargetStepCount         = 0x0A
    case setTargetStrideCount       = 0x0B
    case setTargetDistance          = 0x0C
    case setTargetTrainingTime      = 0x0D
    case setTargetedTimeInTwoHRZones    = 0x0E
    case setTargetedTimeInThreeHRZones  = 0x0F
    case setTargetedTimeInFiveHRZones   = 0x10
    case setIndoorBikeSimulationParams  = 0x11
    case setWheelCircumference      = 0x12
    case spinDownControl            = 0x13
    case setTargetedCadence         = 0x14
    case responseCode               = 0x80
}

/// Result codes returned in a Control Point Response.
enum ControlPointResultCode: UInt8 {
    case success                = 0x01
    case opcodeNotSupported     = 0x02
    case invalidParameter       = 0x03
    case operationFailed        = 0x04
    case controlNotPermitted    = 0x05
}

/// Parameter values for the Spin Down Control procedure (opcode 0x13).
public enum SpinDownCommand: UInt8, Sendable {
    /// Start the spin-down calibration. The trainer will then drive the user
    /// through it via ``MachineStatus/spinDownStatus(_:)`` notifications.
    case start  = 0x01

    /// Cancel / ignore an in-progress spin-down request.
    case ignore = 0x02
}

// MARK: - Indoor Bike Data flags (16-bit field, first two bytes)
struct IndoorBikeDataFlags: OptionSet {
    let rawValue: UInt16

    /// When this bit is 0, Instantaneous Speed is present.
    static let moreData                 = IndoorBikeDataFlags(rawValue: 1 << 0)
    static let averageSpeed             = IndoorBikeDataFlags(rawValue: 1 << 1)
    static let instantaneousCadence     = IndoorBikeDataFlags(rawValue: 1 << 2)
    static let averageCadence           = IndoorBikeDataFlags(rawValue: 1 << 3)
    static let totalDistance            = IndoorBikeDataFlags(rawValue: 1 << 4)
    static let resistanceLevel          = IndoorBikeDataFlags(rawValue: 1 << 5)
    static let instantaneousPower       = IndoorBikeDataFlags(rawValue: 1 << 6)
    static let averagePower             = IndoorBikeDataFlags(rawValue: 1 << 7)
    static let expendedEnergy           = IndoorBikeDataFlags(rawValue: 1 << 8)
    static let heartRate                = IndoorBikeDataFlags(rawValue: 1 << 9)
    static let metabolicEquivalent      = IndoorBikeDataFlags(rawValue: 1 << 10)
    static let elapsedTime              = IndoorBikeDataFlags(rawValue: 1 << 11)
    static let remainingTime            = IndoorBikeDataFlags(rawValue: 1 << 12)
}
