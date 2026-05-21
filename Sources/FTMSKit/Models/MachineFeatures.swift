import Foundation

/// Capabilities reported by the Fitness Machine Feature characteristic (0x2ACC).
///
/// There are two separate 32-bit flag words: one describing what the machine
/// can *measure*, and one describing what *targets* can be set via the control point.
public struct MachineFeatures: Sendable {

    // MARK: - Fitness Machine Feature flags

    public let averageSpeedSupported: Bool
    public let cadenceSupported: Bool
    public let totalDistanceSupported: Bool
    public let inclinationSupported: Bool
    public let elevationGainSupported: Bool
    public let paceSupported: Bool
    public let stepCountSupported: Bool
    public let resistanceLevelSupported: Bool
    public let strideCountSupported: Bool
    public let expendedEnergySupported: Bool
    public let heartRateMeasurementSupported: Bool
    public let metabolicEquivalentSupported: Bool
    public let elapsedTimeSupported: Bool
    public let remainingTimeSupported: Bool
    public let powerMeasurementSupported: Bool
    public let forceOnBeltAndPowerOutputSupported: Bool
    public let userDataRetentionSupported: Bool

    // MARK: - Target Setting Feature flags

    public let speedTargetSettingSupported: Bool
    public let inclinationTargetSettingSupported: Bool
    public let resistanceTargetSettingSupported: Bool
    public let powerTargetSettingSupported: Bool
    public let heartRateTargetSettingSupported: Bool
    public let targetedExpendedEnergyConfigSupported: Bool
    public let targetedStepNumberConfigSupported: Bool
    public let targetedStrideNumberConfigSupported: Bool
    public let targetedDistanceConfigSupported: Bool
    public let targetedTrainingTimeConfigSupported: Bool
    public let indoorBikeSimulationParamsSupported: Bool
    public let wheelCircumferenceConfigSupported: Bool
    public let spinDownControlSupported: Bool
    public let targetedCadenceConfigSupported: Bool

    // MARK: - Supported ranges (read separately but stored here for convenience)

    public let supportedResistanceRange: ClosedRange<Double>?
    public let supportedPowerRange: ClosedRange<Int>?

    // Stored so the struct can be cheaply reconstructed when range characteristics arrive.
    let _machineFlags: UInt32
    let _targetFlags: UInt32

    init(
        machineFlags: UInt32,
        targetFlags: UInt32,
        supportedResistanceRange: ClosedRange<Double>? = nil,
        supportedPowerRange: ClosedRange<Int>? = nil
    ) {
        _machineFlags = machineFlags
        _targetFlags = targetFlags
        averageSpeedSupported               = machineFlags & (1 << 0) != 0
        cadenceSupported                    = machineFlags & (1 << 1) != 0
        totalDistanceSupported              = machineFlags & (1 << 2) != 0
        inclinationSupported                = machineFlags & (1 << 3) != 0
        elevationGainSupported              = machineFlags & (1 << 4) != 0
        paceSupported                       = machineFlags & (1 << 5) != 0
        stepCountSupported                  = machineFlags & (1 << 6) != 0
        resistanceLevelSupported            = machineFlags & (1 << 7) != 0
        strideCountSupported                = machineFlags & (1 << 8) != 0
        expendedEnergySupported             = machineFlags & (1 << 9) != 0
        heartRateMeasurementSupported       = machineFlags & (1 << 10) != 0
        metabolicEquivalentSupported        = machineFlags & (1 << 11) != 0
        elapsedTimeSupported                = machineFlags & (1 << 12) != 0
        remainingTimeSupported              = machineFlags & (1 << 13) != 0
        powerMeasurementSupported           = machineFlags & (1 << 14) != 0
        forceOnBeltAndPowerOutputSupported  = machineFlags & (1 << 15) != 0
        userDataRetentionSupported          = machineFlags & (1 << 16) != 0

        speedTargetSettingSupported         = targetFlags & (1 << 0) != 0
        inclinationTargetSettingSupported   = targetFlags & (1 << 1) != 0
        resistanceTargetSettingSupported    = targetFlags & (1 << 2) != 0
        powerTargetSettingSupported         = targetFlags & (1 << 3) != 0
        heartRateTargetSettingSupported     = targetFlags & (1 << 4) != 0
        targetedExpendedEnergyConfigSupported = targetFlags & (1 << 5) != 0
        targetedStepNumberConfigSupported   = targetFlags & (1 << 6) != 0
        targetedStrideNumberConfigSupported = targetFlags & (1 << 7) != 0
        targetedDistanceConfigSupported     = targetFlags & (1 << 8) != 0
        targetedTrainingTimeConfigSupported = targetFlags & (1 << 9) != 0
        indoorBikeSimulationParamsSupported = targetFlags & (1 << 13) != 0
        wheelCircumferenceConfigSupported   = targetFlags & (1 << 14) != 0
        spinDownControlSupported            = targetFlags & (1 << 15) != 0
        targetedCadenceConfigSupported      = targetFlags & (1 << 16) != 0

        self.supportedResistanceRange = supportedResistanceRange
        self.supportedPowerRange = supportedPowerRange
    }
}
