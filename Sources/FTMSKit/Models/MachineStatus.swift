import Foundation

/// Events emitted via the Fitness Machine Status characteristic (0x2ADA).
///
/// The bike sends these notifications asynchronously to indicate state changes,
/// whether initiated by the user on the device or by a remote control-point command.
public enum MachineStatus: Sendable {
    case reset
    case stoppedOrPausedByUser(pause: Bool)
    case stoppedBySafetyKey
    case startedOrResumedByUser
    case targetSpeedChanged(speed: Double)       // km/h, res 0.01
    case targetInclinationChanged(inclination: Double) // %, res 0.1
    case targetResistanceLevelChanged(level: Double)   // res 0.1
    case targetPowerChanged(watts: Int)
    case targetHeartRateChanged(bpm: Int)
    case targetedExpendedEnergyChanged(kcal: Int)
    case targetedStepCountChanged(steps: Int)
    case targetedStrideCountChanged(strides: Int)
    case targetedDistanceChanged(metres: Int)
    case targetedTrainingTimeChanged(seconds: Int)
    case indoorBikeSimulationParametersChanged(
            windSpeedMS: Double, gradePercent: Double,
            rollingResistanceCoeff: Double, windResistanceCoeff: Double)
    case wheelCircumferenceChanged(mm: Double)
    case spinDownStatus(SpinDownStatus)
    case targetedCadenceChanged(rpm: Double)     // res 0.5
    case controlPermissionLost
    case unknown(opcode: UInt8, data: Data)

    public enum SpinDownStatus: UInt8, Sendable {
        case spinDownRequested   = 0x01
        case success             = 0x02
        case error               = 0x03
        case stopPedaling        = 0x04
    }
}
