import Foundation

public struct SurfCoordinate: Codable, Equatable, Hashable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

public enum BeachSource: String, Codable, Equatable, Sendable {
    case mapKit
    case manualCoordinate
    case surfSpotCatalog
}

public struct BeachSummary: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let coordinate: SurfCoordinate
    public let distanceMeters: Double?
    public let locality: String?
    public let source: BeachSource

    public init(
        id: String,
        name: String,
        coordinate: SurfCoordinate,
        distanceMeters: Double?,
        locality: String?,
        source: BeachSource
    ) {
        self.id = id
        self.name = name
        self.coordinate = coordinate
        self.distanceMeters = distanceMeters
        self.locality = locality
        self.source = source
    }
}

public struct SurfReportLocation: Codable, Equatable, Sendable {
    public let name: String?
    public let coordinate: SurfCoordinate

    public init(name: String?, coordinate: SurfCoordinate) {
        self.name = name
        self.coordinate = coordinate
    }
}

public enum SurfForecastHorizon: Hashable, Sendable {
    case nextHours(Int)
    case today
}

public enum SpeedUnit: String, Codable, Equatable, Sendable {
    case milesPerHour
    case kilometersPerHour
}

public struct DirectedSpeed: Codable, Equatable, Sendable {
    public let speed: Double?
    public let unit: SpeedUnit
    public let directionDegrees: Double?

    public init(speed: Double?, unit: SpeedUnit, directionDegrees: Double?) {
        self.speed = speed
        self.unit = unit
        self.directionDegrees = directionDegrees
    }
}

public struct WaveComponent: Codable, Equatable, Sendable {
    public let heightFeet: Double?
    public let directionDegrees: Double?
    public let periodSeconds: Double?

    public init(heightFeet: Double?, directionDegrees: Double?, periodSeconds: Double?) {
        self.heightFeet = heightFeet
        self.directionDegrees = directionDegrees
        self.periodSeconds = periodSeconds
    }
}

public struct SurfConditions: Codable, Equatable, Sendable {
    public let time: Date
    public let wave: WaveComponent?
    public let primarySwell: WaveComponent?
    public let windWave: WaveComponent?
    public let seaSurfaceTemperatureCelsius: Double?
    public let oceanCurrent: DirectedSpeed?
    public let wind: DirectedSpeed?
    public let windGustMph: Double?
    public let airTemperatureFahrenheit: Double?
    public let apparentTemperatureFahrenheit: Double?
    public let precipitationProbability: Double?
    public let cloudCover: Double?
    public let visibilityMeters: Double?
    public let uvIndex: Double?
    public let weatherCode: Int?

    public init(
        time: Date,
        wave: WaveComponent?,
        primarySwell: WaveComponent?,
        windWave: WaveComponent?,
        seaSurfaceTemperatureCelsius: Double?,
        oceanCurrent: DirectedSpeed?,
        wind: DirectedSpeed?,
        windGustMph: Double?,
        airTemperatureFahrenheit: Double?,
        apparentTemperatureFahrenheit: Double?,
        precipitationProbability: Double?,
        cloudCover: Double?,
        visibilityMeters: Double?,
        uvIndex: Double?,
        weatherCode: Int?
    ) {
        self.time = time
        self.wave = wave
        self.primarySwell = primarySwell
        self.windWave = windWave
        self.seaSurfaceTemperatureCelsius = seaSurfaceTemperatureCelsius
        self.oceanCurrent = oceanCurrent
        self.wind = wind
        self.windGustMph = windGustMph
        self.airTemperatureFahrenheit = airTemperatureFahrenheit
        self.apparentTemperatureFahrenheit = apparentTemperatureFahrenheit
        self.precipitationProbability = precipitationProbability
        self.cloudCover = cloudCover
        self.visibilityMeters = visibilityMeters
        self.uvIndex = uvIndex
        self.weatherCode = weatherCode
    }

    public static func empty(at time: Date) -> SurfConditions {
        SurfConditions(
            time: time,
            wave: nil,
            primarySwell: nil,
            windWave: nil,
            seaSurfaceTemperatureCelsius: nil,
            oceanCurrent: nil,
            wind: nil,
            windGustMph: nil,
            airTemperatureFahrenheit: nil,
            apparentTemperatureFahrenheit: nil,
            precipitationProbability: nil,
            cloudCover: nil,
            visibilityMeters: nil,
            uvIndex: nil,
            weatherCode: nil
        )
    }
}

public struct SurfScore: Codable, Equatable, Sendable {
    public let value: Int
    public let tier: SurfScoreTier
    public let confidence: SurfScoreConfidence

    public init(value: Int, tier: SurfScoreTier, confidence: SurfScoreConfidence) {
        self.value = value
        self.tier = tier
        self.confidence = confidence
    }
}

public enum SurfScoreTier: String, Codable, Equatable, Sendable {
    case epic
    case good
    case fair
    case flat
}

public enum SurfScoreConfidence: String, Codable, Equatable, Sendable {
    case low
    case medium
}

public struct SurfBestWindow: Codable, Equatable, Sendable {
    public let start: Date
    public let end: Date

    public init(start: Date, end: Date) {
        self.start = start
        self.end = end
    }
}

public struct WaveHeightRange: Codable, Equatable, Sendable {
    public let minFeet: Double?
    public let maxFeet: Double?

    public init(minFeet: Double?, maxFeet: Double?) {
        self.minFeet = minFeet
        self.maxFeet = maxFeet
    }
}

public enum TideEventKind: String, Codable, Equatable, Sendable {
    case high
    case low
}

public struct TideEvent: Codable, Equatable, Sendable {
    public let time: Date
    public let heightFeet: Double
    public let kind: TideEventKind

    public init(time: Date, heightFeet: Double, kind: TideEventKind) {
        self.time = time
        self.heightFeet = heightFeet
        self.kind = kind
    }
}

public struct TideReport: Codable, Equatable, Sendable {
    public let stationID: String
    public let stationName: String?
    public let events: [TideEvent]
    public let readings: [TideReading]
    public let current: CurrentTide?

    public init(
        stationID: String,
        stationName: String?,
        events: [TideEvent],
        readings: [TideReading],
        current: CurrentTide?
    ) {
        self.stationID = stationID
        self.stationName = stationName
        self.events = events
        self.readings = readings
        self.current = current
    }
}

public struct TideReading: Codable, Equatable, Sendable {
    public let time: Date
    public let heightFeet: Double

    public init(time: Date, heightFeet: Double) {
        self.time = time
        self.heightFeet = heightFeet
    }
}

public struct CurrentTide: Codable, Equatable, Sendable {
    public let time: Date
    public let heightFeet: Double
    public let trend: TideTrend

    public init(time: Date, heightFeet: Double, trend: TideTrend) {
        self.time = time
        self.heightFeet = heightFeet
        self.trend = trend
    }
}

public enum TideTrend: String, Codable, Equatable, Sendable {
    case rising
    case falling
    case steady
}

public enum DataAttribution: String, Codable, Equatable, Sendable {
    case openMeteo
    case noaaCoops
    case mapKit
}

public enum SurfDataWarning: String, Codable, Equatable, Sendable {
    case tideUnavailable
    case lowConfidenceSurfScore
    case noaaStationTooFar
}

public struct SurfSummary: Codable, Equatable, Sendable {
    public let beach: BeachSummary
    public let fetchedAt: Date
    public let current: SurfConditions
    public let waveHeightRange: WaveHeightRange?
    public let score: SurfScore
    public let attribution: [DataAttribution]
    public let dataWarnings: [SurfDataWarning]

    public init(
        beach: BeachSummary,
        fetchedAt: Date,
        current: SurfConditions,
        waveHeightRange: WaveHeightRange?,
        score: SurfScore,
        attribution: [DataAttribution],
        dataWarnings: [SurfDataWarning]
    ) {
        self.beach = beach
        self.fetchedAt = fetchedAt
        self.current = current
        self.waveHeightRange = waveHeightRange
        self.score = score
        self.attribution = attribution
        self.dataWarnings = dataWarnings
    }
}

public struct SurfReport: Codable, Equatable, Sendable {
    public let location: SurfReportLocation
    public let fetchedAt: Date
    public let current: SurfConditions
    public let hourly: [SurfConditions]
    public let score: SurfScore
    public let bestWindow: SurfBestWindow?
    public let tide: TideReport?
    public let attribution: [DataAttribution]
    public let dataWarnings: [SurfDataWarning]

    public init(
        location: SurfReportLocation,
        fetchedAt: Date,
        current: SurfConditions,
        hourly: [SurfConditions],
        score: SurfScore,
        bestWindow: SurfBestWindow?,
        tide: TideReport?,
        attribution: [DataAttribution],
        dataWarnings: [SurfDataWarning]
    ) {
        self.location = location
        self.fetchedAt = fetchedAt
        self.current = current
        self.hourly = hourly
        self.score = score
        self.bestWindow = bestWindow
        self.tide = tide
        self.attribution = attribution
        self.dataWarnings = dataWarnings
    }
}
