import Combine
import Testing
import WavesDataService
@testable import Waves

@MainActor
struct WavesTests {
    @Test func contentViewCanBeCreated() {
        _ = ContentView()
    }

    @Test func formattersMatchDesignHandoffExamples() {
        #expect(SurfFormat.distance(1_287.472) == "0.8 mi")
        #expect(SurfFormat.temperatureFahrenheit(fromCelsius: 15) == "59°")
        #expect(SurfFormat.temperatureFahrenheit(68.2) == "68°")
        #expect(SurfFormat.waveRange(WaveHeightRange(minFeet: 3.6, maxFeet: 5.7)) == "4–6 ft")
        #expect(SurfFormat.compass(315) == "NW")
    }

    @Test func optionalFormattersUseEmDashFallbacks() {
        #expect(SurfFormat.distance(nil) == "—")
        #expect(SurfFormat.temperatureFahrenheit(fromCelsius: nil) == "—")
        #expect(SurfFormat.waveRange(nil) == "—")
        #expect(SurfFormat.wind(nil) == "—")
    }

    @Test func weatherAndUvPresentationMatchesHandoffBands() {
        #expect(WeatherPresentation(code: 0).label == "Sunny")
        #expect(WeatherPresentation(code: 2).symbolName == "cloud.sun.fill")
        #expect(WeatherPresentation(code: 45).label == "Fog")
        #expect(WeatherPresentation(code: 80).label == "Rain")
        #expect(WeatherPresentation(code: 95).symbolName == "cloud.bolt.fill")
        #expect(UVPresentation(index: 8.2).label == "Very high")
        #expect(UVPresentation(index: nil).displayText == "UV —")
    }

    @Test func surfScoreTierPresentationUsesServiceTier() {
        #expect(SurfScoreTier.epic.presentationLabel == "Epic")
        #expect(SurfScoreTier.good.presentationLabel == "Good")
        #expect(SurfScoreTier.fair.presentationLabel == "Fair")
        #expect(SurfScoreTier.flat.presentationLabel == "Flat")
    }

    @Test func fixtureServiceProvidesPrototypeBeachSummariesSortedByDistance() async throws {
        let summaries = try await FixtureSurfDataService().surfSummaries(
            for: FixtureSurfDataService.sampleBeaches,
            horizon: .today
        )

        #expect(summaries.count == 6)
        #expect(summaries.map(\.beach.name).prefix(2) == ["Twin Lakes Beach", "Steamer Lane"])
        #expect(summaries.first?.score.value == 38)
        #expect(summaries.last?.score.tier == .epic)
    }

    @MainActor
    @Test func mapViewModelLoadsNearbySummariesSortedByDistance() async {
        let viewModel = MapViewModel(
            service: FixtureSurfDataService(),
            locationProvider: AppLocationProvider.previewSantaCruz
        )

        await viewModel.loadNearby()

        #expect(viewModel.phase == MapViewModel.Phase.loaded)
        #expect(viewModel.localityName == "Santa Cruz")
        #expect(viewModel.summaries.map(\.beach.name).prefix(2) == ["Twin Lakes Beach", "Steamer Lane"])
    }

    @MainActor
    @Test func mapViewModelFallsBackToSantaCruzWhenLocationUnavailable() async {
        let viewModel = MapViewModel(
            service: FixtureSurfDataService(),
            locationProvider: AppLocationProvider.unavailablePreview
        )

        await viewModel.loadNearby()

        #expect(viewModel.phase == MapViewModel.Phase.loaded)
        #expect(viewModel.localityName == "Santa Cruz")
        #expect(viewModel.summaries.count == 6)
    }

    @MainActor
    @Test func mapViewModelRetriesWhenLocationArrivesAfterInitialRequest() async {
        let locationProvider = TestLocationProvider()
        let viewModel = MapViewModel(
            service: FixtureSurfDataService(),
            locationProvider: locationProvider
        )

        await viewModel.loadNearby()

        #expect(viewModel.phase == MapViewModel.Phase.locating)
        #expect(locationProvider.requestCount == 1)

        locationProvider.supply(.init(latitude: 36.9741, longitude: -122.0308))
        await Task.yield()

        #expect(viewModel.phase == MapViewModel.Phase.loaded)
        #expect(viewModel.summaries.count == 6)
    }

    @MainActor
    @Test func mapViewModelLoadsOnlyOnceWhenFallbackArrivesSynchronously() async throws {
        let service = CountingSurfDataService()
        let locationProvider = TestLocationProvider(
            coordinateOnRequest: .init(latitude: 36.9741, longitude: -122.0308)
        )
        let viewModel = MapViewModel(
            service: service,
            locationProvider: locationProvider
        )

        await viewModel.loadNearby()
        try await Task.sleep(nanoseconds: 20_000_000)

        let nearbyRequestCount = await service.nearbyRequestCount
        let summaryRequestCount = await service.summaryRequestCount
        #expect(viewModel.phase == MapViewModel.Phase.loaded)
        #expect(nearbyRequestCount == 1)
        #expect(summaryRequestCount == 1)
    }
}

@MainActor
private final class TestLocationProvider: SurfLocationProviding {
    private let subject = PassthroughSubject<SurfCoordinate?, Never>()
    private let coordinateOnRequest: SurfCoordinate?
    private(set) var requestCount = 0
    var searchCoordinate: SurfCoordinate?

    init(coordinateOnRequest: SurfCoordinate? = nil) {
        self.coordinateOnRequest = coordinateOnRequest
    }

    var coordinateUpdates: AnyPublisher<SurfCoordinate?, Never> {
        subject.eraseToAnyPublisher()
    }

    func requestOnAppStart() {
        requestCount += 1
        if let coordinateOnRequest {
            supply(coordinateOnRequest)
        }
    }

    func supply(_ coordinate: SurfCoordinate) {
        searchCoordinate = coordinate
        subject.send(coordinate)
    }
}

private actor CountingSurfDataService: SurfDataServing {
    private let base = FixtureSurfDataService()
    private(set) var nearbyRequestCount = 0
    private(set) var summaryRequestCount = 0

    func nearbyBeaches(
        near coordinate: SurfCoordinate,
        radiusMeters: Double,
        limit: Int
    ) async throws -> [BeachSummary] {
        nearbyRequestCount += 1
        return try await base.nearbyBeaches(near: coordinate, radiusMeters: radiusMeters, limit: limit)
    }

    func searchBeaches(
        matching query: String,
        near coordinate: SurfCoordinate?,
        radiusMeters: Double?,
        limit: Int
    ) async throws -> [BeachSummary] {
        try await base.searchBeaches(
            matching: query,
            near: coordinate,
            radiusMeters: radiusMeters,
            limit: limit
        )
    }

    func surfSummaries(
        for beaches: [BeachSummary],
        horizon: SurfForecastHorizon
    ) async throws -> [SurfSummary] {
        summaryRequestCount += 1
        return try await base.surfSummaries(for: beaches, horizon: horizon)
    }

    func surfReport(
        for beach: BeachSummary,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport {
        try await base.surfReport(for: beach, horizon: horizon)
    }

    func surfReport(
        at coordinate: SurfCoordinate,
        named displayName: String?,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport {
        try await base.surfReport(at: coordinate, named: displayName, horizon: horizon)
    }
}
