import Foundation
import WavesDataService

struct FixtureSurfDataService: SurfDataServing {
    static let referenceDate = Date(timeIntervalSince1970: 1_788_854_400)

    static let sampleBeaches: [BeachSummary] = [
        BeachSummary(
            id: "fixture:twin-lakes",
            name: "Twin Lakes Beach",
            coordinate: SurfCoordinate(latitude: 36.9628, longitude: -121.9985),
            distanceMeters: 1_287,
            locality: "Santa Cruz",
            source: .manualCoordinate
        ),
        BeachSummary(
            id: "fixture:steamer-lane",
            name: "Steamer Lane",
            coordinate: SurfCoordinate(latitude: 36.9517, longitude: -122.0264),
            distanceMeters: 1_931,
            locality: "Santa Cruz",
            source: .manualCoordinate
        ),
        BeachSummary(
            id: "fixture:pleasure-point",
            name: "Pleasure Point",
            coordinate: SurfCoordinate(latitude: 36.9565, longitude: -121.9707),
            distanceMeters: 3_862,
            locality: "Santa Cruz",
            source: .manualCoordinate
        ),
        BeachSummary(
            id: "fixture:capitola",
            name: "Capitola Beach",
            coordinate: SurfCoordinate(latitude: 36.9736, longitude: -121.9530),
            distanceMeters: 4_989,
            locality: "Capitola",
            source: .manualCoordinate
        ),
        BeachSummary(
            id: "fixture:natural-bridges",
            name: "Natural Bridges",
            coordinate: SurfCoordinate(latitude: 36.9519, longitude: -122.0579),
            distanceMeters: 7_403,
            locality: "Santa Cruz",
            source: .manualCoordinate
        ),
        BeachSummary(
            id: "fixture:manresa",
            name: "Manresa State Beach",
            coordinate: SurfCoordinate(latitude: 36.9262, longitude: -121.8641),
            distanceMeters: 14_967,
            locality: "La Selva Beach",
            source: .manualCoordinate
        ),
    ]

    static var sampleSummaries: [SurfSummary] {
        sampleBeaches.map(summary(for:))
    }

    func nearbyBeaches(
        near coordinate: SurfCoordinate,
        radiusMeters: Double,
        limit: Int
    ) async throws -> [BeachSummary] {
        Array(Self.sampleBeaches.prefix(limit))
    }

    func searchBeaches(
        matching query: String,
        near coordinate: SurfCoordinate?,
        radiusMeters: Double?,
        limit: Int
    ) async throws -> [BeachSummary] {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard normalized.isEmpty == false else { return [] }
        return Array(Self.sampleBeaches.filter { beach in
            beach.name.lowercased().contains(normalized)
                || beach.locality?.lowercased().contains(normalized) == true
        }.prefix(limit))
    }

    func surfSummaries(
        for beaches: [BeachSummary],
        horizon: SurfForecastHorizon
    ) async throws -> [SurfSummary] {
        beaches
            .map(Self.summary(for:))
            .sorted { ($0.beach.distanceMeters ?? .infinity) < ($1.beach.distanceMeters ?? .infinity) }
    }

    func surfReport(
        for beach: BeachSummary,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport {
        Self.report(for: beach)
    }

    func surfReport(
        at coordinate: SurfCoordinate,
        named displayName: String?,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport {
        let beach = BeachSummary(
            id: "fixture:manual",
            name: displayName ?? "Manual Spot",
            coordinate: coordinate,
            distanceMeters: nil,
            locality: nil,
            source: .manualCoordinate
        )
        return Self.report(for: beach)
    }
}

private extension FixtureSurfDataService {
    static func summary(for beach: BeachSummary) -> SurfSummary {
        let profile = profile(for: beach.id)
        return SurfSummary(
            beach: beach,
            fetchedAt: referenceDate,
            current: conditions(
                hourOffset: 0,
                waveHeight: profile.hourly.first ?? profile.waveHeight,
                waveDirection: profile.swellDirection,
                period: profile.period,
                wind: profile.wind,
                windDirection: profile.windDirection,
                waterCelsius: profile.waterCelsius,
                airFahrenheit: profile.airFahrenheit,
                uvIndex: profile.uvIndex,
                weatherCode: profile.weatherCode
            ),
            waveHeightRange: WaveHeightRange(minFeet: profile.waveMin, maxFeet: profile.waveMax),
            score: SurfScore(value: profile.score, tier: profile.tier, confidence: .low),
            attribution: [.openMeteo],
            dataWarnings: [.lowConfidenceSurfScore]
        )
    }

    static func report(for beach: BeachSummary) -> SurfReport {
        let summary = summary(for: beach)
        let hourly = profile(for: beach.id).hourly.enumerated().map { index, height in
            conditions(
                hourOffset: index * 3,
                waveHeight: height,
                waveDirection: summary.current.wave?.directionDegrees,
                period: summary.current.primarySwell?.periodSeconds,
                wind: summary.current.wind?.speed ?? 0,
                windDirection: summary.current.wind?.directionDegrees,
                waterCelsius: summary.current.seaSurfaceTemperatureCelsius,
                airFahrenheit: summary.current.airTemperatureFahrenheit,
                uvIndex: summary.current.uvIndex,
                weatherCode: summary.current.weatherCode
            )
        }
        return SurfReport(
            location: SurfReportLocation(name: beach.name, coordinate: beach.coordinate),
            fetchedAt: referenceDate,
            current: summary.current,
            hourly: hourly,
            score: summary.score,
            bestWindow: SurfBestWindow(
                start: referenceDate.addingTimeInterval(6 * 3_600),
                end: referenceDate.addingTimeInterval(9 * 3_600)
            ),
            tide: tideReport(),
            attribution: [.openMeteo, .noaaCoops],
            dataWarnings: summary.dataWarnings
        )
    }

    static func conditions(
        hourOffset: Int,
        waveHeight: Double,
        waveDirection: Double?,
        period: Double?,
        wind: Double,
        windDirection: Double?,
        waterCelsius: Double?,
        airFahrenheit: Double?,
        uvIndex: Double?,
        weatherCode: Int?
    ) -> SurfConditions {
        SurfConditions(
            time: referenceDate.addingTimeInterval(Double(hourOffset) * 3_600),
            wave: WaveComponent(heightFeet: waveHeight, directionDegrees: waveDirection, periodSeconds: period),
            primarySwell: WaveComponent(heightFeet: waveHeight, directionDegrees: waveDirection, periodSeconds: period),
            windWave: nil,
            seaSurfaceTemperatureCelsius: waterCelsius,
            oceanCurrent: nil,
            wind: DirectedSpeed(speed: wind, unit: .milesPerHour, directionDegrees: windDirection),
            windGustMph: wind + 4,
            airTemperatureFahrenheit: airFahrenheit,
            apparentTemperatureFahrenheit: airFahrenheit,
            precipitationProbability: 10,
            cloudCover: weatherCode == 0 ? 8 : 55,
            visibilityMeters: 20_000,
            uvIndex: uvIndex,
            weatherCode: weatherCode
        )
    }

    static func tideReport() -> TideReport {
        TideReport(
            stationID: "9413745",
            stationName: "Santa Cruz",
            events: [
                TideEvent(time: referenceDate.addingTimeInterval(3 * 3_600 + 42 * 60), heightFeet: 1.2, kind: .low),
                TideEvent(time: referenceDate.addingTimeInterval(9 * 3_600 + 58 * 60), heightFeet: 5.1, kind: .high),
                TideEvent(time: referenceDate.addingTimeInterval(16 * 3_600 + 15 * 60), heightFeet: 0.8, kind: .low),
                TideEvent(time: referenceDate.addingTimeInterval(22 * 3_600 + 30 * 60), heightFeet: 4.7, kind: .high),
            ],
            readings: stride(from: 0, through: 24, by: 3).map { hour in
                TideReading(
                    time: referenceDate.addingTimeInterval(Double(hour) * 3_600),
                    heightFeet: 3 + sin(Double(hour) / 24 * .pi * 4) * 2
                )
            },
            current: CurrentTide(
                time: referenceDate.addingTimeInterval(8 * 3_600),
                heightFeet: 4.9,
                trend: .rising
            )
        )
    }

    static func profile(for id: String) -> BeachProfile {
        switch id {
        case "fixture:steamer-lane":
            BeachProfile(score: 78, tier: .good, waveMin: 4, waveMax: 6, waveHeight: 5, period: 9, swellDirection: 225, wind: 6, windDirection: 315, waterCelsius: 15, airFahrenheit: 68, uvIndex: 7, weatherCode: 0, hourly: [4, 5, 6, 5, 4, 4])
        case "fixture:pleasure-point":
            BeachProfile(score: 64, tier: .fair, waveMin: 3, waveMax: 4, waveHeight: 3.5, period: 8, swellDirection: 270, wind: 9, windDirection: 270, waterCelsius: 15.5, airFahrenheit: 69, uvIndex: 5, weatherCode: 2, hourly: [3, 3, 4, 3, 3, 2])
        case "fixture:capitola":
            BeachProfile(score: 55, tier: .fair, waveMin: 2, waveMax: 3, waveHeight: 2.5, period: 7, swellDirection: 225, wind: 7, windDirection: 225, waterCelsius: 16.5, airFahrenheit: 71, uvIndex: 8, weatherCode: 0, hourly: [2, 3, 3, 2, 2, 2])
        case "fixture:natural-bridges":
            BeachProfile(score: 72, tier: .good, waveMin: 3, waveMax: 5, waveHeight: 4, period: 10, swellDirection: 315, wind: 8, windDirection: 315, waterCelsius: 14.5, airFahrenheit: 66, uvIndex: 4, weatherCode: 45, hourly: [3, 4, 5, 4, 3, 3])
        case "fixture:manresa":
            BeachProfile(score: 88, tier: .epic, waveMin: 5, waveMax: 7, waveHeight: 6, period: 11, swellDirection: 315, wind: 4, windDirection: 315, waterCelsius: 15.5, airFahrenheit: 68, uvIndex: 7, weatherCode: 0, hourly: [5, 6, 7, 6, 5, 5])
        default:
            BeachProfile(score: 38, tier: .flat, waveMin: 1, waveMax: 2, waveHeight: 1.5, period: 6, swellDirection: 180, wind: 5, windDirection: 225, waterCelsius: 16, airFahrenheit: 70, uvIndex: 8, weatherCode: 0, hourly: [1, 1, 2, 2, 1, 1])
        }
    }
}

private struct BeachProfile {
    let score: Int
    let tier: SurfScoreTier
    let waveMin: Double
    let waveMax: Double
    let waveHeight: Double
    let period: Double
    let swellDirection: Double
    let wind: Double
    let windDirection: Double
    let waterCelsius: Double
    let airFahrenheit: Double
    let uvIndex: Double
    let weatherCode: Int
    let hourly: [Double]
}
