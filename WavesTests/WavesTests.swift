import Combine
import CoreLocation
import Foundation
import Testing
import WavesDataService
@testable import Waves

@MainActor
struct WavesTests {
    @Test func contentViewCanBeCreated() {
        _ = ContentView()
    }

    @Test func mapScreenCanBeCreatedWithFixtureDependencies() {
        _ = MapScreen(
            service: FixtureSurfDataService(),
            locationProvider: AppLocationProvider.previewSantaCruz
        )
    }

    @Test func mapSurfaceWaitsForSearchCoordinateBeforeShowingMap() {
        #expect(MapSurfaceState.resolve(phase: .idle, hasSearchCoordinate: false) == .loading)
        #expect(MapSurfaceState.resolve(phase: .locating, hasSearchCoordinate: false) == .loading)
        #expect(MapSurfaceState.resolve(phase: .loading, hasSearchCoordinate: false) == .loading)
        #expect(MapSurfaceState.resolve(phase: .loading, hasSearchCoordinate: true) == .map)
        #expect(MapSurfaceState.resolve(phase: .failed("Location unavailable"), hasSearchCoordinate: false) == .locationUnavailable)
        #expect(MapSurfaceState.resolve(phase: .failed("Network unavailable"), hasSearchCoordinate: true) == .map)
        #expect(MapSurfaceState.resolve(phase: .loaded, hasSearchCoordinate: false) == .map)
    }

    @Test func mapCameraReloadPolicyIgnoresProgrammaticCameraMovement() {
        let santaCruz = SurfCoordinate(latitude: 36.9741, longitude: -122.0308)
        let sanDiego = SurfCoordinate(latitude: 32.8328, longitude: -117.2713)

        #expect(MapCameraReloadPolicy.shouldReload(
            mapSurfaceState: .map,
            navigationPathIsEmpty: true,
            positionedByUser: false,
            lastRequestedCenter: sanDiego,
            newCenter: santaCruz,
            distanceThresholdMeters: 1_609
        ) == false)
        #expect(MapCameraReloadPolicy.shouldReload(
            mapSurfaceState: .map,
            navigationPathIsEmpty: true,
            positionedByUser: true,
            lastRequestedCenter: sanDiego,
            newCenter: santaCruz,
            distanceThresholdMeters: 1_609
        ) == true)
    }

    @Test func mapRefreshPolicyKeepsPannedMapCenterActive() {
        let sanDiego = SurfCoordinate(latitude: 32.8328, longitude: -117.2713)

        #expect(MapRefreshPolicy.centerForRefresh(lastRequestedMapCenter: sanDiego) == sanDiego)
        #expect(MapRefreshPolicy.shouldRecenterAfterRefresh(lastRequestedMapCenter: sanDiego) == false)
        #expect(MapRefreshPolicy.centerForRefresh(lastRequestedMapCenter: nil) == nil)
        #expect(MapRefreshPolicy.shouldRecenterAfterRefresh(lastRequestedMapCenter: nil) == true)
    }

    @Test func unavailableFallbackDoesNotRenderAsUserLocation() {
        let unavailable = AppLocationProvider.unavailablePreview
        let fixed = AppLocationProvider.fixedSantaCruz

        #expect(unavailable.searchCoordinate == AppLocationProvider.santaCruzFallback)
        #expect(unavailable.visibleUserCoordinate == nil)
        #expect(fixed.searchCoordinate == AppLocationProvider.santaCruzFallback)
        #expect(fixed.visibleUserCoordinate == AppLocationProvider.santaCruzFallback)
        #expect(fixed.visibleUserLocationAccessibilityLabel == "Simulated location")
    }

    @MainActor
    @Test func transientLocationFailureDoesNotForceFallbackCoordinate() async {
        let provider = AppLocationProvider()

        provider.locationManager(CLLocationManager(), didFailWithError: CLError(.locationUnknown))
        await Task.yield()

        #expect(provider.searchCoordinate == nil)
        #expect(provider.visibleUserCoordinate == nil)
    }

    @MainActor
    @Test func recoverableLocationFailureDoesNotForceFallbackCoordinate() async {
        let provider = AppLocationProvider()

        provider.locationManager(CLLocationManager(), didFailWithError: CLError(.network))
        await Task.yield()

        #expect(provider.searchCoordinate == nil)
        #expect(provider.visibleUserCoordinate == nil)
    }

    @MainActor
    @Test func transientLocationFailureKeepsLastKnownCoordinate() async {
        let provider = AppLocationProvider()
        let location = CLLocation(latitude: 32.8328, longitude: -117.2713)

        provider.locationManager(CLLocationManager(), didUpdateLocations: [location])
        await Task.yield()
        provider.locationManager(CLLocationManager(), didFailWithError: CLError(.network))
        await Task.yield()

        #expect(provider.searchCoordinate == SurfCoordinate(latitude: 32.8328, longitude: -117.2713))
        #expect(provider.visibleUserCoordinate == SurfCoordinate(latitude: 32.8328, longitude: -117.2713))
    }

    @MainActor
    @Test func transientLocationFailureDoesNotPromoteFallbackToUserCoordinate() async {
        let provider = AppLocationProvider.unavailablePreview

        provider.locationManager(CLLocationManager(), didFailWithError: CLError(.network))
        await Task.yield()

        #expect(provider.searchCoordinate == nil)
        #expect(provider.visibleUserCoordinate == nil)
    }

    @Test func formattersMatchDesignHandoffExamples() {
        #expect(SurfFormat.distance(1_287.472) == "0.8 mi")
        #expect(SurfFormat.temperatureFahrenheit(fromCelsius: 15) == "59°")
        #expect(SurfFormat.temperatureFahrenheit(68.2) == "68°")
        #expect(SurfFormat.waveRange(WaveHeightRange(minFeet: 3.6, maxFeet: 5.7)) == "4–6 ft")
        #expect(SurfFormat.compass(315) == "NW")
    }

    @Test func nearbySheetCopyMatchesDesignHandoff() {
        let summary = FixtureSurfDataService.sampleSummaries[1]

        #expect(SurfFormat.nearbySheetSubtitle(count: 1) == "1 spot · sorted by distance")
        #expect(SurfFormat.nearbySheetSubtitle(count: 6) == "6 spots · sorted by distance")
        #expect(SurfFormat.beachRowLocationLine(for: summary) == "Santa Cruz · 1.2 mi")
        #expect(SurfFormat.beachRowConditionsLine(for: summary) == "4–6 ft · 6 mph NW · 59°")
    }

    @Test func bundledDesignFontsAreAvailable() {
        for fontName in AppFontRegistry.bundledFontNames {
            #expect(Bundle.main.url(forResource: fontName, withExtension: "ttf") != nil)
        }
    }

    @Test func appBundleDeclaresLaunchAndLocationPermissionMetadata() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "UILaunchScreen") != nil)
        #expect(Bundle.main.object(forInfoDictionaryKey: "NSLocationWhenInUseUsageDescription") as? String != nil)
    }

    @Test func fixtureSurfDataDoesNotImplicitlyForceSantaCruzLocation() {
        let fixtureOnly = AppRuntimeConfiguration.make(
            arguments: ["Waves", "--use-fixture-surf-data"],
            environment: [:]
        )
        let fixtureAndLocation = AppRuntimeConfiguration.make(
            arguments: ["Waves", "--use-fixture-surf-data", "--use-santa-cruz-location"],
            environment: [:]
        )

        #expect(fixtureOnly.locationProvider.searchCoordinate == nil)
        #expect(fixtureAndLocation.locationProvider.searchCoordinate == AppLocationProvider.santaCruzFallback)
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

    @Test func detailScoreRingUsesOneContainedVisualBox() {
        #expect(ScoreRingLayout.ringDiameter == ScoreRingLayout.controlDiameter)
        #expect(ScoreRingLayout.contentDiameter < ScoreRingLayout.ringDiameter)
        #expect(ScoreRingLayout.estimatedTextStackHeight <= ScoreRingLayout.contentDiameter)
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
    @Test func mapViewModelRequestsLocationWhenInitialCoordinateIsMissing() async {
        let locationProvider = TestLocationProvider()
        let viewModel = MapViewModel(
            service: FixtureSurfDataService(),
            locationProvider: locationProvider,
            locationFailureGraceNanoseconds: nil
        )

        await viewModel.loadNearby()

        #expect(viewModel.phase == MapViewModel.Phase.locating)
        #expect(locationProvider.requestCount == 1)
        #expect(viewModel.summaries.isEmpty)
    }

    @MainActor
    @Test func mapViewModelDoesNotAdvertiseSantaCruzBeforeLocationResolves() async {
        let locationProvider = TestLocationProvider()
        let viewModel = MapViewModel(
            service: FixtureSurfDataService(),
            locationProvider: locationProvider,
            locationFailureGraceNanoseconds: nil
        )

        await viewModel.loadNearby()

        #expect(viewModel.phase == MapViewModel.Phase.locating)
        #expect(viewModel.localityName == "Current location")
    }

    @MainActor
    @Test func mapViewModelSurfacesRecoverableLocationFailureAfterGracePeriod() async {
        let locationProvider = TestLocationProvider()
        let viewModel = MapViewModel(
            service: FixtureSurfDataService(),
            locationProvider: locationProvider,
            locationFailureGraceNanoseconds: 0
        )

        await viewModel.loadNearby()

        #expect(viewModel.phase == MapViewModel.Phase.failed("We couldn't find your location yet."))
        #expect(viewModel.localityName == "Current location")
        #expect(viewModel.summaries.isEmpty)
    }

    @MainActor
    @Test func mapViewModelCanLoadNearbyFromExplicitMapCenter() async {
        let service = CountingSurfDataService()
        let locationProvider = TestLocationProvider(
            coordinateOnRequest: .init(latitude: 36.9741, longitude: -122.0308)
        )
        let viewModel = MapViewModel(
            service: service,
            locationProvider: locationProvider
        )
        let mapCenter = SurfCoordinate(latitude: 32.8328, longitude: -117.2713)

        await viewModel.loadNearby(near: mapCenter)

        let lastNearbyCoordinate = await service.lastNearbyCoordinate
        #expect(viewModel.phase == MapViewModel.Phase.loaded)
        #expect(lastNearbyCoordinate == mapCenter)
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

    @MainActor
    @Test func mapViewModelIgnoresCancellationErrors() async {
        let viewModel = MapViewModel(
            service: CancellingSurfDataService(),
            locationProvider: AppLocationProvider.previewSantaCruz
        )

        await viewModel.loadNearby()

        #expect(viewModel.phase == MapViewModel.Phase.loading)
        #expect(viewModel.summaries.isEmpty)
    }

    @MainActor
    @Test func mapViewModelOpeningBeachDetailPushesOntoNavigationPath() {
        let viewModel = MapViewModel(
            service: FixtureSurfDataService(),
            locationProvider: AppLocationProvider.previewSantaCruz
        )
        let summary = FixtureSurfDataService.sampleSummaries[1]

        viewModel.openDetail(for: summary)

        #expect(viewModel.selected?.beach.id == summary.beach.id)
        #expect(viewModel.detailSummary?.beach.id == summary.beach.id)
        #expect(viewModel.navigationPath == [.beachDetail(summary.beach.id)])
    }

    @MainActor
    @Test func beachDetailViewModelLoadsSurfReportForSelectedBeach() async {
        let summary = FixtureSurfDataService.sampleSummaries[1]
        let viewModel = BeachDetailViewModel(
            summary: summary,
            service: FixtureSurfDataService()
        )

        await viewModel.load()

        #expect(viewModel.phase == BeachDetailViewModel.Phase.loaded)
        #expect(viewModel.report?.location.name == "Steamer Lane")
        #expect(viewModel.report?.tide?.stationName == "Santa Cruz")
        #expect(viewModel.report?.hourly.count == 6)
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
    private(set) var lastNearbyCoordinate: SurfCoordinate?

    func nearbyBeaches(
        near coordinate: SurfCoordinate,
        radiusMeters: Double,
        limit: Int
    ) async throws -> [BeachSummary] {
        nearbyRequestCount += 1
        lastNearbyCoordinate = coordinate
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

private struct CancellingSurfDataService: SurfDataServing {
    func nearbyBeaches(
        near coordinate: SurfCoordinate,
        radiusMeters: Double,
        limit: Int
    ) async throws -> [BeachSummary] {
        throw CancellationError()
    }

    func searchBeaches(
        matching query: String,
        near coordinate: SurfCoordinate?,
        radiusMeters: Double?,
        limit: Int
    ) async throws -> [BeachSummary] {
        throw CancellationError()
    }

    func surfSummaries(
        for beaches: [BeachSummary],
        horizon: SurfForecastHorizon
    ) async throws -> [SurfSummary] {
        throw CancellationError()
    }

    func surfReport(
        for beach: BeachSummary,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport {
        throw CancellationError()
    }

    func surfReport(
        at coordinate: SurfCoordinate,
        named displayName: String?,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport {
        throw CancellationError()
    }
}
