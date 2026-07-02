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

    enum NavigationRoute: Hashable {
        case beachDetail(String)
    }

    @ObservationIgnored private let service: any SurfDataServing
    @ObservationIgnored private let locationProvider: any SurfLocationProviding

    var phase: Phase = .idle
    var summaries: [SurfSummary] = []
    var selected: SurfSummary?
    var detailSummary: SurfSummary?
    var navigationPath: [NavigationRoute] = []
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
            locationProvider.requestOnAppStart()
            if let center = locationProvider.searchCoordinate {
                await loadNearby(near: center)
            }
            return
        }

        await loadNearby(near: center)
    }

    func openDetail(for summary: SurfSummary) {
        selected = summary
        detailSummary = summary
        navigationPath = [.beachDetail(summary.beach.id)]
    }

    func detailSummary(for route: NavigationRoute) -> SurfSummary? {
        switch route {
        case let .beachDetail(id):
            if detailSummary?.beach.id == id {
                return detailSummary
            }
            return summaries.first { $0.beach.id == id }
        }
    }

    private func loadNearby(near center: SurfCoordinate) async {
        phase = .loading
        do {
            let beaches = try await service.nearbyBeaches(
                near: center,
                radiusMeters: 80_467,
                limit: 6
            )
            guard !Task.isCancelled, locationProvider.searchCoordinate == center else { return }

            let loaded = try await service.surfSummaries(for: beaches, horizon: .today)
                .sorted { lhs, rhs in
                    (lhs.beach.distanceMeters ?? .infinity) < (rhs.beach.distanceMeters ?? .infinity)
                }
            guard !Task.isCancelled, locationProvider.searchCoordinate == center else { return }

            summaries = loaded
            selected = loaded.first
            localityName = loaded.first?.beach.locality ?? "Santa Cruz"
            phase = loaded.isEmpty ? .empty : .loaded
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled, locationProvider.searchCoordinate == center else { return }
            phase = .failed(error.localizedDescription)
        }
    }
}
