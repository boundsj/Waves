import Foundation

public actor SurfDataService: SurfDataServing {
    private let beachSearch: any BeachSearching
    private let marineProvider: any MarineForecastProviding
    private let weatherProvider: any WeatherForecastProviding
    private let tideProvider: any TideProviding
    private let clock: any SurfClock
    private let scoreProvider: SurfScoreProvider
    private let reportCache: InMemorySurfReportCache

    public init(
        beachSearch: any BeachSearching = MapKitBeachSearchClient(),
        marineProvider: any MarineForecastProviding = OpenMeteoMarineClient(),
        weatherProvider: any WeatherForecastProviding = OpenMeteoWeatherClient(),
        tideProvider: any TideProviding = NOAACoopsTideClient(),
        clock: any SurfClock = SystemSurfClock()
    ) {
        self.init(
            beachSearch: beachSearch,
            marineProvider: marineProvider,
            weatherProvider: weatherProvider,
            tideProvider: tideProvider,
            clock: clock,
            scoreProvider: SurfScoreProvider(),
            reportCache: InMemorySurfReportCache()
        )
    }

    init(
        beachSearch: any BeachSearching,
        marineProvider: any MarineForecastProviding,
        weatherProvider: any WeatherForecastProviding,
        tideProvider: any TideProviding,
        clock: any SurfClock,
        scoreProvider: SurfScoreProvider,
        reportCache: InMemorySurfReportCache
    ) {
        self.beachSearch = beachSearch
        self.marineProvider = marineProvider
        self.weatherProvider = weatherProvider
        self.tideProvider = tideProvider
        self.clock = clock
        self.scoreProvider = scoreProvider
        self.reportCache = reportCache
    }

    public func nearbyBeaches(
        near coordinate: SurfCoordinate,
        radiusMeters: Double,
        limit: Int
    ) async throws -> [BeachSummary] {
        try await beachSearch.beaches(
            near: coordinate,
            radiusMeters: clampedRadius(radiusMeters),
            limit: clampedLimit(limit)
        )
    }

    public func searchBeaches(
        matching query: String,
        near coordinate: SurfCoordinate?,
        radiusMeters: Double?,
        limit: Int
    ) async throws -> [BeachSummary] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedQuery.isEmpty == false else {
            return []
        }

        return try await beachSearch.searchBeaches(
            matching: trimmedQuery,
            near: coordinate,
            radiusMeters: radiusMeters.map(clampedRadius),
            limit: clampedLimit(limit)
        )
    }

    public func surfSummaries(
        for beaches: [BeachSummary],
        horizon: SurfForecastHorizon
    ) async throws -> [SurfSummary] {
        guard beaches.isEmpty == false else {
            return []
        }

        let now = clock.now()
        let normalizedHorizon = normalized(horizon)
        let request = SurfForecastRequest(horizon: normalizedHorizon, referenceDate: now)
        let coordinates = beaches.map(\.coordinate)

        async let marineByCoordinate = marineProvider.forecasts(coordinates: coordinates, request: request)
        async let weatherByCoordinate = weatherProvider.forecasts(coordinates: coordinates, request: request)
        let (marineForecasts, weatherForecasts) = try await (marineByCoordinate, weatherByCoordinate)

        return beaches.compactMap { beach in
            guard
                let marine = marineForecasts[beach.coordinate],
                let weather = weatherForecasts[beach.coordinate]
            else {
                return nil
            }

            let hourly = mergedHourly(marine: marine.hourly, weather: weather.hourly)
            let current = merged(marine: marine.current, weather: weather.current)
            let score = scoreProvider.score(conditions: current)
            return SurfSummary(
                beach: beach,
                fetchedAt: now,
                current: current,
                waveHeightRange: waveHeightRange(from: hourly),
                score: score,
                attribution: attribution(tide: nil, beachSource: beach.source),
                dataWarnings: warnings(score: score, additionalWarnings: [])
            )
        }
    }

    public func surfReport(
        for beach: BeachSummary,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport {
        try await cachedSurfReport(
            beachID: beach.id,
            location: SurfReportLocation(name: beach.name, coordinate: beach.coordinate),
            beachSource: beach.source,
            horizon: horizon
        )
    }

    public func surfReport(
        at coordinate: SurfCoordinate,
        named displayName: String?,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport {
        try await cachedSurfReport(
            beachID: nil,
            location: SurfReportLocation(name: displayName, coordinate: coordinate),
            beachSource: .manualCoordinate,
            horizon: horizon
        )
    }

    private func cachedSurfReport(
        beachID: String?,
        location: SurfReportLocation,
        beachSource: BeachSource,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport {
        let now = clock.now()
        let normalizedHorizon = normalized(horizon)
        let key = SurfReportCacheKey(
            beachID: beachID,
            coordinate: location.coordinate,
            horizon: normalizedHorizon,
            referenceDate: now
        )
        let request = SurfForecastRequest(horizon: normalizedHorizon, referenceDate: now)

        let cachedReport = try await reportCache.value(for: key, now: now) { [self] in
            try await buildSurfReport(
                location: location,
                beachSource: beachSource,
                request: request,
                fetchedAt: now
            )
        }
        return report(cachedReport, replacingLocation: location)
    }

    private func buildSurfReport(
        location: SurfReportLocation,
        beachSource: BeachSource,
        request: SurfForecastRequest,
        fetchedAt: Date
    ) async throws -> SurfReport {
        async let marine = marineProvider.forecast(coordinate: location.coordinate, request: request)
        async let weather = weatherProvider.forecast(coordinate: location.coordinate, request: request)
        async let tide = optionalTideReport(coordinate: location.coordinate, date: fetchedAt)

        let (marineForecast, weatherForecast, tideResult) = try await (marine, weather, tide)
        let hourly = mergedHourly(marine: marineForecast.hourly, weather: weatherForecast.hourly)
        let current = merged(marine: marineForecast.current, weather: weatherForecast.current)
        let score = scoreProvider.score(conditions: current)

        return SurfReport(
            location: location,
            fetchedAt: fetchedAt,
            current: current,
            hourly: hourly,
            score: score,
            bestWindow: scoreProvider.bestWindow(from: hourly),
            tide: tideResult.report,
            attribution: attribution(tide: tideResult.report, beachSource: beachSource),
            dataWarnings: warnings(score: score, additionalWarnings: tideResult.warnings)
        )
    }

    private func optionalTideReport(
        coordinate: SurfCoordinate,
        date: Date
    ) async -> (report: TideReport?, warnings: [SurfDataWarning]) {
        do {
            let report = try await tideProvider.tideReport(coordinate: coordinate, date: date)
            return (report, report == nil ? [.tideUnavailable] : [])
        } catch SurfDataServiceError.noaaStationTooFar {
            return (nil, [.tideUnavailable, .noaaStationTooFar])
        } catch {
            return (nil, [.tideUnavailable])
        }
    }

    private func mergedHourly(
        marine: [SurfConditions],
        weather: [SurfConditions]
    ) -> [SurfConditions] {
        marine
            .sorted { $0.time < $1.time }
            .map { marineCondition in
                let weatherCondition = nearestWeather(to: marineCondition.time, in: weather)
                return merged(
                    marine: marineCondition,
                    weather: weatherCondition ?? SurfConditions.empty(at: marineCondition.time)
                )
            }
    }

    private func nearestWeather(
        to date: Date,
        in weather: [SurfConditions]
    ) -> SurfConditions? {
        if let exact = weather.first(where: { $0.time == date }) {
            return exact
        }

        return weather
            .map { condition in
                (condition, abs(condition.time.timeIntervalSince(date)))
            }
            .filter { $0.1 <= 1_800 }
            .min { $0.1 < $1.1 }?
            .0
    }

    private func merged(marine: SurfConditions, weather: SurfConditions) -> SurfConditions {
        SurfConditions(
            time: marine.time,
            wave: marine.wave,
            primarySwell: marine.primarySwell,
            windWave: marine.windWave,
            seaSurfaceTemperatureCelsius: marine.seaSurfaceTemperatureCelsius,
            oceanCurrent: marine.oceanCurrent,
            wind: weather.wind,
            windGustMph: weather.windGustMph,
            airTemperatureFahrenheit: weather.airTemperatureFahrenheit,
            apparentTemperatureFahrenheit: weather.apparentTemperatureFahrenheit,
            precipitationProbability: weather.precipitationProbability,
            cloudCover: weather.cloudCover,
            visibilityMeters: weather.visibilityMeters,
            uvIndex: weather.uvIndex,
            weatherCode: weather.weatherCode
        )
    }

    private func waveHeightRange(from hourly: [SurfConditions]) -> WaveHeightRange? {
        let heights = hourly.compactMap(\.wave?.heightFeet)
        guard let min = heights.min(), let max = heights.max() else {
            return nil
        }
        return WaveHeightRange(minFeet: min, maxFeet: max)
    }

    private func attribution(tide: TideReport?, beachSource: BeachSource) -> [DataAttribution] {
        var attribution: [DataAttribution] = [.openMeteo]
        if tide != nil {
            attribution.append(.noaaCoops)
        }
        if beachSource == .mapKit {
            attribution.append(.mapKit)
        }
        return attribution
    }

    private func report(
        _ report: SurfReport,
        replacingLocation location: SurfReportLocation
    ) -> SurfReport {
        SurfReport(
            location: location,
            fetchedAt: report.fetchedAt,
            current: report.current,
            hourly: report.hourly,
            score: report.score,
            bestWindow: report.bestWindow,
            tide: report.tide,
            attribution: report.attribution,
            dataWarnings: report.dataWarnings
        )
    }

    private func warnings(
        score: SurfScore,
        additionalWarnings: [SurfDataWarning]
    ) -> [SurfDataWarning] {
        var warnings: [SurfDataWarning] = []
        if score.confidence == .low {
            warnings.append(.lowConfidenceSurfScore)
        }
        for warning in additionalWarnings where warnings.contains(warning) == false {
            warnings.append(warning)
        }
        return warnings
    }

    private func normalized(_ horizon: SurfForecastHorizon) -> SurfForecastHorizon {
        switch horizon {
        case .nextHours(let hours):
            return .nextHours(min(max(hours, 1), 72))
        case .today:
            return .today
        }
    }

    private func clampedLimit(_ limit: Int) -> Int {
        min(max(limit, 1), 50)
    }

    private func clampedRadius(_ radiusMeters: Double) -> Double {
        min(max(radiusMeters, 500), 100_000)
    }
}
