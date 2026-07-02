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
    @ObservationIgnored private let locationFailureGraceNanoseconds: UInt64?

    var phase: Phase = .idle
    var summaries: [SurfSummary] = []
    var selected: SurfSummary?
    var detailSummary: SurfSummary?
    var navigationPath: [NavigationRoute] = []
    var localityName = "Current location"

    @ObservationIgnored private var activeLoadCenter: SurfCoordinate?

    init(
        service: any SurfDataServing = SurfDataService(),
        locationProvider: any SurfLocationProviding,
        locationFailureGraceNanoseconds: UInt64? = 1_500_000_000
    ) {
        self.service = service
        self.locationProvider = locationProvider
        self.locationFailureGraceNanoseconds = locationFailureGraceNanoseconds
    }

    func loadNearby() async {
        guard let center = locationProvider.searchCoordinate else {
            phase = .locating
            localityName = "Current location"
            locationProvider.requestOnAppStart()
            if let center = locationProvider.searchCoordinate {
                await loadNearby(near: center)
                return
            }
            guard let locationFailureGraceNanoseconds else { return }

            do {
                try await Task.sleep(nanoseconds: locationFailureGraceNanoseconds)
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            if let center = locationProvider.searchCoordinate {
                await loadNearby(near: center)
            } else {
                phase = .failed("We couldn't find your location yet.")
            }
            return
        }

        await loadNearby(near: center)
    }

    func loadNearby(near center: SurfCoordinate) async {
        phase = .loading
        activeLoadCenter = center
        do {
            let beaches = try await service.nearbyBeaches(
                near: center,
                radiusMeters: 80_467,
                limit: 6
            )
            guard !Task.isCancelled, activeLoadCenter == center else { return }

            let loaded = try await service.surfSummaries(for: beaches, horizon: .today)
                .sorted { lhs, rhs in
                    (lhs.beach.distanceMeters ?? .infinity) < (rhs.beach.distanceMeters ?? .infinity)
                }
            guard !Task.isCancelled, activeLoadCenter == center else { return }

            summaries = loaded
            selected = loaded.first
            localityName = loaded.first?.beach.locality ?? "Nearby coast"
            phase = loaded.isEmpty ? .empty : .loaded
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled, activeLoadCenter == center else { return }
            phase = .failed(error.localizedDescription)
        }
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

}
