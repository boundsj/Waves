import Foundation
import Testing
@testable import WavesDataService

struct SurfDataServiceTests {
    @Test func nearbyBeachesComeFromSurfSpotCatalog() async throws {
        let service = SurfServiceSamples.service()

        let beaches = try await service.nearbyBeaches(
            near: SurfServiceSamples.solanaBeachCoordinate,
            radiusMeters: 80_467,
            limit: 6
        )

        #expect(beaches.contains { $0.name == "Pizza Port" } == false)
        #expect(beaches.contains { $0.name == "Solana Beach" })
        #expect(beaches.allSatisfy { $0.source == .surfSpotCatalog })
    }

    @Test func nearbyBeachesReturnsEmptyWhenNoCatalogSpotsAreWithinRadius() async throws {
        let service = SurfServiceSamples.service()

        let beaches = try await service.nearbyBeaches(
            near: SurfCoordinate(latitude: 39.0997, longitude: -94.5786),
            radiusMeters: 40_234,
            limit: 6
        )

        #expect(beaches.isEmpty)
    }

    @Test func searchBeachesReturnsEmptyForBlankQuery() async throws {
        let service = SurfServiceSamples.service()

        let beaches = try await service.searchBeaches(
            matching: "  ",
            near: SurfServiceSamples.coordinate,
            radiusMeters: 25_000,
            limit: 10
        )

        #expect(beaches.isEmpty)
    }

    @Test func searchBeachesOnlyReturnsCatalogSurfSpots() async throws {
        let service = SurfServiceSamples.service()

        let solanaMatches = try await service.searchBeaches(
            matching: "solana",
            near: SurfServiceSamples.solanaBeachCoordinate,
            radiusMeters: 80_467,
            limit: 10
        )
        let pizzaMatches = try await service.searchBeaches(
            matching: "pizza",
            near: SurfServiceSamples.solanaBeachCoordinate,
            radiusMeters: 80_467,
            limit: 10
        )

        #expect(solanaMatches.map(\.name) == ["Solana Beach"])
        #expect(solanaMatches.allSatisfy { $0.source == .surfSpotCatalog })
        #expect(pizzaMatches.isEmpty)
    }

    @Test func searchBeachesNormalizesPunctuationInCatalogNames() async throws {
        let service = SurfServiceSamples.service()

        let swamisMatches = try await service.searchBeaches(
            matching: "swamis",
            near: SurfServiceSamples.solanaBeachCoordinate,
            radiusMeters: 80_467,
            limit: 10
        )
        let blacksMatches = try await service.searchBeaches(
            matching: "blacks beach",
            near: SurfServiceSamples.solanaBeachCoordinate,
            radiusMeters: 80_467,
            limit: 10
        )

        #expect(swamisMatches.map(\.name) == ["Swami's"])
        #expect(blacksMatches.map(\.name) == ["Black's Beach"])
    }

    @Test func reportCombinesMarineWeatherAndTide() async throws {
        let service = SurfServiceSamples.service()

        let report = try await service.surfReport(
            for: SurfServiceSamples.beach,
            horizon: .nextHours(24)
        )

        #expect(report.location.name == "Ocean Beach")
        #expect(report.current.wave?.heightFeet == 4.2)
        #expect(report.current.wind?.speed == 8)
        #expect(report.current.uvIndex == 6.1)
        #expect(report.score.value > 0)
        #expect(report.score.tier == .fair)
        #expect(report.score.confidence == .low)
        #expect(report.bestWindow != nil)
        #expect(report.tide?.events.count == 2)
        #expect(report.attribution.contains(.openMeteo))
        #expect(report.attribution.contains(.noaaCoops))
        #expect(report.attribution.contains(.mapKit))
        #expect(report.dataWarnings.contains(.lowConfidenceSurfScore))
    }

    @Test func summariesUseBatchProvidersAndIncludeUV() async throws {
        let marine = FakeMarineProvider(forecast: SurfServiceSamples.marine)
        let weather = FakeWeatherProvider(forecast: SurfServiceSamples.weather)
        let tide = FakeTideProvider(report: SurfServiceSamples.tide)
        let service = SurfServiceSamples.service(
            marineProvider: marine,
            weatherProvider: weather,
            tideProvider: tide
        )

        let summaries = try await service.surfSummaries(
            for: [SurfServiceSamples.beach],
            horizon: .today
        )

        #expect(summaries.count == 1)
        #expect(summaries[0].current.uvIndex == 6.1)
        #expect(summaries[0].waveHeightRange?.minFeet == 3.6)
        #expect(summaries[0].waveHeightRange?.maxFeet == 4.8)
        #expect(summaries[0].score.value > 0)
        #expect(summaries[0].attribution.contains(.openMeteo))
        #expect(summaries[0].attribution.contains(.mapKit))
        #expect(summaries[0].dataWarnings.contains(.lowConfidenceSurfScore))
        #expect(await marine.forecastCallCount == 0)
        #expect(await marine.forecastsCallCount == 1)
        #expect(await weather.forecastCallCount == 0)
        #expect(await weather.forecastsCallCount == 1)
        #expect(await tide.callCount == 0)
    }

    @Test func tideFailureAddsWarningWithoutFailingReport() async throws {
        let tide = FakeTideProvider(error: SurfDataServiceError.invalidResponse)
        let service = SurfServiceSamples.service(tideProvider: tide)

        let report = try await service.surfReport(
            for: SurfServiceSamples.beach,
            horizon: .nextHours(24)
        )

        #expect(report.tide == nil)
        #expect(report.dataWarnings.contains(.tideUnavailable))
        #expect(report.current.wave?.heightFeet == 4.2)
    }

    @Test func noaaStationTooFarAddsSpecificWarningWithoutFailingReport() async throws {
        let tide = FakeTideProvider(error: SurfDataServiceError.noaaStationTooFar)
        let service = SurfServiceSamples.service(tideProvider: tide)

        let report = try await service.surfReport(
            for: SurfServiceSamples.beach,
            horizon: .nextHours(24)
        )

        #expect(report.tide == nil)
        #expect(report.dataWarnings.contains(.tideUnavailable))
        #expect(report.dataWarnings.contains(.noaaStationTooFar))
        #expect(report.current.wave?.heightFeet == 4.2)
    }

    @Test func manualCoordinateReportDoesNotIncludeMapKitAttribution() async throws {
        let service = SurfServiceSamples.service()

        let report = try await service.surfReport(
            at: SurfServiceSamples.coordinate,
            named: "Dropped Pin",
            horizon: .nextHours(24)
        )

        #expect(report.attribution.contains(.openMeteo))
        #expect(report.attribution.contains(.noaaCoops))
        #expect(report.attribution.contains(.mapKit) == false)
    }

    @Test func reportCacheCoalescesDuplicateCalls() async throws {
        let marine = FakeMarineProvider(
            forecast: SurfServiceSamples.marine,
            delayNanoseconds: 50_000_000
        )
        let weather = FakeWeatherProvider(forecast: SurfServiceSamples.weather)
        let tide = FakeTideProvider(report: SurfServiceSamples.tide)
        let service = SurfServiceSamples.service(
            marineProvider: marine,
            weatherProvider: weather,
            tideProvider: tide
        )

        async let first = service.surfReport(for: SurfServiceSamples.beach, horizon: .nextHours(24))
        async let second = service.surfReport(for: SurfServiceSamples.beach, horizon: .nextHours(24))
        let reports = try await [first, second]

        #expect(reports[0] == reports[1])
        #expect(await marine.forecastCallCount == 1)
        #expect(await weather.forecastCallCount == 1)
        #expect(await tide.callCount == 1)
    }

    @Test func todayReportCacheMissesAcrossLocalMidnight() async throws {
        let calendar = Calendar.current
        let beforeMidnight = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 7,
            day: 1,
            hour: 23,
            minute: 56
        )))
        let afterMidnight = try #require(calendar.date(byAdding: .minute, value: 6, to: beforeMidnight))
        let clock = MutableSurfClock(date: beforeMidnight)
        let marine = FakeMarineProvider(forecast: SurfServiceSamples.marine)
        let weather = FakeWeatherProvider(forecast: SurfServiceSamples.weather)
        let tide = FakeTideProvider(report: SurfServiceSamples.tide)
        let service = SurfServiceSamples.service(
            marineProvider: marine,
            weatherProvider: weather,
            tideProvider: tide,
            clock: clock
        )

        _ = try await service.surfReport(for: SurfServiceSamples.beach, horizon: .today)
        clock.set(afterMidnight)
        _ = try await service.surfReport(for: SurfServiceSamples.beach, horizon: .today)

        #expect(await marine.forecastCallCount == 2)
        #expect(await weather.forecastCallCount == 2)
        #expect(await tide.callCount == 2)
    }

    @Test func nextHoursReportCacheStillHitsAcrossLocalMidnightWithinTTL() async throws {
        let calendar = Calendar.current
        let beforeMidnight = try #require(calendar.date(from: DateComponents(
            year: 2026,
            month: 7,
            day: 1,
            hour: 23,
            minute: 56
        )))
        let afterMidnight = try #require(calendar.date(byAdding: .minute, value: 6, to: beforeMidnight))
        let clock = MutableSurfClock(date: beforeMidnight)
        let marine = FakeMarineProvider(forecast: SurfServiceSamples.marine)
        let weather = FakeWeatherProvider(forecast: SurfServiceSamples.weather)
        let tide = FakeTideProvider(report: SurfServiceSamples.tide)
        let service = SurfServiceSamples.service(
            marineProvider: marine,
            weatherProvider: weather,
            tideProvider: tide,
            clock: clock
        )

        _ = try await service.surfReport(for: SurfServiceSamples.beach, horizon: .nextHours(24))
        clock.set(afterMidnight)
        _ = try await service.surfReport(for: SurfServiceSamples.beach, horizon: .nextHours(24))

        #expect(await marine.forecastCallCount == 1)
        #expect(await weather.forecastCallCount == 1)
        #expect(await tide.callCount == 1)
    }

    @Test func coordinateCacheHitKeepsCallerLocation() async throws {
        let marine = FakeMarineProvider(forecast: SurfServiceSamples.marine)
        let weather = FakeWeatherProvider(forecast: SurfServiceSamples.weather)
        let tide = FakeTideProvider(report: SurfServiceSamples.tide)
        let service = SurfServiceSamples.service(
            marineProvider: marine,
            weatherProvider: weather,
            tideProvider: tide
        )
        let firstCoordinate = SurfCoordinate(latitude: 37.75940, longitude: -122.51070)
        let secondCoordinate = SurfCoordinate(latitude: 37.75949, longitude: -122.51061)

        let first = try await service.surfReport(
            at: firstCoordinate,
            named: "The Hook",
            horizon: .nextHours(24)
        )
        let second = try await service.surfReport(
            at: secondCoordinate,
            named: "Pleasure Point",
            horizon: .nextHours(24)
        )

        #expect(first.location.name == "The Hook")
        #expect(first.location.coordinate == firstCoordinate)
        #expect(second.location.name == "Pleasure Point")
        #expect(second.location.coordinate == secondCoordinate)
        #expect(await marine.forecastCallCount == 1)
        #expect(await weather.forecastCallCount == 1)
        #expect(await tide.callCount == 1)
    }
}

private enum SurfServiceSamples {
    static let now = Date(timeIntervalSince1970: 1_788_200_000)
    static let coordinate = SurfCoordinate(latitude: 37.7594, longitude: -122.5107)
    static let solanaBeachCoordinate = SurfCoordinate(latitude: 32.9912, longitude: -117.2711)
    static let beach = BeachSummary(
        id: "mapkit:I123",
        name: "Ocean Beach",
        coordinate: coordinate,
        distanceMeters: nil,
        locality: "San Francisco",
        source: .mapKit
    )

    static var marine: MarineForecast {
        MarineForecast(
            current: marineCondition(at: now, waveHeight: 4.2, swellPeriod: 10),
            hourly: [
                marineCondition(at: now, waveHeight: 3.6, swellPeriod: 9),
                marineCondition(at: now.addingTimeInterval(3_600), waveHeight: 4.8, swellPeriod: 12),
                marineCondition(at: now.addingTimeInterval(7_200), waveHeight: 4.1, swellPeriod: 8),
            ],
            timezoneIdentifier: "America/Los_Angeles"
        )
    }

    static var weather: WeatherForecast {
        WeatherForecast(
            current: weatherCondition(at: now, windSpeed: 8, uvIndex: 6.1),
            hourly: [
                weatherCondition(at: now, windSpeed: 10, uvIndex: 6.1),
                weatherCondition(at: now.addingTimeInterval(3_600), windSpeed: 5, uvIndex: 5.8),
                weatherCondition(at: now.addingTimeInterval(7_200), windSpeed: 14, uvIndex: 4.7),
            ],
            attribution: [.openMeteo],
            timezoneIdentifier: "America/Los_Angeles"
        )
    }

    static var tide: TideReport {
        TideReport(
            stationID: "9414290",
            stationName: "San Francisco",
            events: [
                TideEvent(time: now.addingTimeInterval(1_800), heightFeet: 5.2, kind: .high),
                TideEvent(time: now.addingTimeInterval(9_000), heightFeet: 0.4, kind: .low),
            ],
            readings: [
                TideReading(time: now, heightFeet: 4.5),
                TideReading(time: now.addingTimeInterval(3_600), heightFeet: 4.8),
            ],
            current: CurrentTide(time: now, heightFeet: 4.5, trend: .rising)
        )
    }

    static func service(
        marineProvider: FakeMarineProvider = FakeMarineProvider(forecast: marine),
        weatherProvider: FakeWeatherProvider = FakeWeatherProvider(forecast: weather),
        tideProvider: FakeTideProvider = FakeTideProvider(report: tide),
        clock: any SurfClock = FixedSurfClock(date: now)
    ) -> SurfDataService {
        SurfDataService(
            marineProvider: marineProvider,
            weatherProvider: weatherProvider,
            tideProvider: tideProvider,
            clock: clock
        )
    }

    private static func marineCondition(
        at time: Date,
        waveHeight: Double,
        swellPeriod: Double
    ) -> SurfConditions {
        SurfConditions(
            time: time,
            wave: WaveComponent(heightFeet: waveHeight, directionDegrees: 285, periodSeconds: 9),
            primarySwell: WaveComponent(heightFeet: waveHeight, directionDegrees: 295, periodSeconds: swellPeriod),
            windWave: WaveComponent(heightFeet: 0.8, directionDegrees: 250, periodSeconds: 4),
            seaSurfaceTemperatureCelsius: 15.5,
            oceanCurrent: DirectedSpeed(speed: 0.2, unit: .kilometersPerHour, directionDegrees: 270),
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

    private static func weatherCondition(
        at time: Date,
        windSpeed: Double,
        uvIndex: Double
    ) -> SurfConditions {
        SurfConditions(
            time: time,
            wave: nil,
            primarySwell: nil,
            windWave: nil,
            seaSurfaceTemperatureCelsius: nil,
            oceanCurrent: nil,
            wind: DirectedSpeed(speed: windSpeed, unit: .milesPerHour, directionDegrees: 280),
            windGustMph: windSpeed + 4,
            airTemperatureFahrenheit: 67,
            apparentTemperatureFahrenheit: 66,
            precipitationProbability: 20,
            cloudCover: 25,
            visibilityMeters: 24_000,
            uvIndex: uvIndex,
            weatherCode: 1
        )
    }
}

private struct FixedSurfClock: SurfClock {
    let date: Date

    func now() -> Date {
        date
    }
}

private final class MutableSurfClock: SurfClock, @unchecked Sendable {
    private let lock = NSLock()
    private var date: Date

    init(date: Date) {
        self.date = date
    }

    func set(_ date: Date) {
        lock.withLock {
            self.date = date
        }
    }

    func now() -> Date {
        lock.withLock {
            date
        }
    }
}

private actor FakeMarineProvider: MarineForecastProviding {
    let forecastResult: MarineForecast
    let delayNanoseconds: UInt64
    var forecastCallCount = 0
    var forecastsCallCount = 0

    init(forecast: MarineForecast, delayNanoseconds: UInt64 = 0) {
        self.forecastResult = forecast
        self.delayNanoseconds = delayNanoseconds
    }

    func forecast(
        coordinate: SurfCoordinate,
        request: SurfForecastRequest
    ) async throws -> MarineForecast {
        forecastCallCount += 1
        if delayNanoseconds > 0 {
            try await Task.sleep(nanoseconds: delayNanoseconds)
        }
        return forecastResult
    }

    func forecasts(
        coordinates: [SurfCoordinate],
        request: SurfForecastRequest
    ) async throws -> [SurfCoordinate: MarineForecast] {
        forecastsCallCount += 1
        return Dictionary(coordinates.map { ($0, forecastResult) }, uniquingKeysWith: { first, _ in first })
    }
}

private actor FakeWeatherProvider: WeatherForecastProviding {
    let forecastResult: WeatherForecast
    var forecastCallCount = 0
    var forecastsCallCount = 0

    init(forecast: WeatherForecast) {
        self.forecastResult = forecast
    }

    func forecast(
        coordinate: SurfCoordinate,
        request: SurfForecastRequest
    ) async throws -> WeatherForecast {
        forecastCallCount += 1
        return forecastResult
    }

    func forecasts(
        coordinates: [SurfCoordinate],
        request: SurfForecastRequest
    ) async throws -> [SurfCoordinate: WeatherForecast] {
        forecastsCallCount += 1
        return Dictionary(coordinates.map { ($0, forecastResult) }, uniquingKeysWith: { first, _ in first })
    }
}

private actor FakeTideProvider: TideProviding {
    let report: TideReport?
    let error: Error?
    var callCount = 0

    init(report: TideReport? = nil, error: Error? = nil) {
        self.report = report
        self.error = error
    }

    func tideReport(coordinate: SurfCoordinate, date: Date) async throws -> TideReport? {
        callCount += 1
        if let error {
            throw error
        }
        return report
    }
}
