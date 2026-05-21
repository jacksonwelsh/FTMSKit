import Foundation

/// A snapshot of data received from one Indoor Bike Data notification.
///
/// All fields are optional — their presence depends on the features supported
/// by the connected bike and advertised in the data flags.
public struct BikeData: Sendable {
    // MARK: - Speed

    /// Instantaneous wheel speed in km/h. Resolution: 0.01 km/h.
    public let instantaneousSpeed: Double?

    /// Average wheel speed in km/h since the session started. Resolution: 0.01 km/h.
    public let averageSpeed: Double?

    // MARK: - Cadence

    /// Instantaneous crank cadence in rpm. Resolution: 0.5 rpm.
    public let instantaneousCadence: Double?

    /// Average crank cadence in rpm since the session started. Resolution: 0.5 rpm.
    public let averageCadence: Double?

    // MARK: - Distance

    /// Total accumulated distance in metres.
    public let totalDistance: Int?

    // MARK: - Resistance

    /// Resistance level (unitless, device-specific range).
    public let resistanceLevel: Int?

    // MARK: - Power

    /// Instantaneous power output in watts.
    public let instantaneousPower: Int?

    /// Average power output in watts since the session started.
    public let averagePower: Int?

    // MARK: - Energy

    /// Total expended energy in kcal.
    public let totalEnergy: Int?

    /// Energy expenditure rate in kcal/hour.
    public let energyPerHour: Int?

    /// Energy expenditure rate in kcal/minute.
    public let energyPerMinute: Int?

    // MARK: - Heart Rate

    /// Heart rate in bpm as reported by the bike (e.g. from a built-in HR grip sensor).
    public let heartRate: Int?

    // MARK: - Other

    /// Metabolic equivalent of task (METs). Resolution: 0.1 METs.
    public let metabolicEquivalent: Double?

    /// Elapsed workout time in seconds.
    public let elapsedTime: Int?

    /// Remaining workout time in seconds (when a timed programme is active).
    public let remainingTime: Int?

    /// Wall-clock timestamp of when this packet was received.
    public let timestamp: Date

    public init(
        instantaneousSpeed: Double? = nil,
        averageSpeed: Double? = nil,
        instantaneousCadence: Double? = nil,
        averageCadence: Double? = nil,
        totalDistance: Int? = nil,
        resistanceLevel: Int? = nil,
        instantaneousPower: Int? = nil,
        averagePower: Int? = nil,
        totalEnergy: Int? = nil,
        energyPerHour: Int? = nil,
        energyPerMinute: Int? = nil,
        heartRate: Int? = nil,
        metabolicEquivalent: Double? = nil,
        elapsedTime: Int? = nil,
        remainingTime: Int? = nil,
        timestamp: Date = Date()
    ) {
        self.instantaneousSpeed = instantaneousSpeed
        self.averageSpeed = averageSpeed
        self.instantaneousCadence = instantaneousCadence
        self.averageCadence = averageCadence
        self.totalDistance = totalDistance
        self.resistanceLevel = resistanceLevel
        self.instantaneousPower = instantaneousPower
        self.averagePower = averagePower
        self.totalEnergy = totalEnergy
        self.energyPerHour = energyPerHour
        self.energyPerMinute = energyPerMinute
        self.heartRate = heartRate
        self.metabolicEquivalent = metabolicEquivalent
        self.elapsedTime = elapsedTime
        self.remainingTime = remainingTime
        self.timestamp = timestamp
    }
}

extension BikeData: CustomStringConvertible {
    public var description: String {
        var parts: [String] = []
        if let v = instantaneousSpeed   { parts.append("speed: \(String(format: "%.2f", v)) km/h") }
        if let v = instantaneousCadence { parts.append("cadence: \(String(format: "%.1f", v)) rpm") }
        if let v = instantaneousPower   { parts.append("power: \(v) W") }
        if let v = heartRate            { parts.append("hr: \(v) bpm") }
        if let v = totalDistance        { parts.append("dist: \(v) m") }
        if let v = elapsedTime          { parts.append("elapsed: \(v) s") }
        return "BikeData(\(parts.joined(separator: ", ")))"
    }
}
