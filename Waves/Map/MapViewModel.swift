import Combine
import Foundation
import Observation
import WavesDataService

@MainActor
@Observable
final class MapViewModel {
    enum Phase: Equatable {
        case idle
        case locating
        case loading
        case loaded
        case empty
        case failed(String)
    }

    @ObservationIgnored private let service: any SurfDataServing
    @ObservationIgnored private let locationProvider: any SurfLocationProviding
    @ObservationIgnored private var locationCancellable: AnyCancellable?

    var phase: Phase = .idle
    var summaries: [SurfSummary] = []
    var selected: SurfSummary?
    var localityName = "Santa Cruz"

    init(
        service: any SurfDataServing = SurfDataService(),
        locationProvider: any SurfLocationProviding
    ) {
        self.service = service
        self.locationProvider = locationProvider
    }

    func loadNearby() async {
        guard let center = locationProvider.searchCoordinate else {
            phase = .locating
            observeNextUsableLocation()
            locationProvider.requestOnAppStart()
            if let center = locationProvider.searchCoordinate {
                await loadNearby(near: center)
            }
            return
        }

        await loadNearby(near: center)
    }

    private func observeNextUsableLocation() {
        guard locationCancellable == nil else { return }

        locationCancellable = locationProvider.coordinateUpdates
            .compactMap { [weak self] _ in self?.locationProvider.searchCoordinate }
            .first()
            .sink { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.phase == .locating else { return }
                    await self.loadNearby()
                }
            }
    }

    private func loadNearby(near center: SurfCoordinate) async {
        locationCancellable = nil
        phase = .loading
        do {
            let beaches = try await service.nearbyBeaches(
                near: center,
                radiusMeters: 40_000,
                limit: 6
            )
            let loaded = try await service.surfSummaries(for: beaches, horizon: .today)
                .sorted { lhs, rhs in
                    (lhs.beach.distanceMeters ?? .infinity) < (rhs.beach.distanceMeters ?? .infinity)
                }
            summaries = loaded
            selected = loaded.first
            localityName = loaded.first?.beach.locality ?? "Santa Cruz"
            phase = loaded.isEmpty ? .empty : .loaded
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}
