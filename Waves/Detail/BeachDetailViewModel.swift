import Foundation
import Observation
import WavesDataService

@MainActor
@Observable
final class BeachDetailViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    let summary: SurfSummary
    var phase: Phase = .idle
    var report: SurfReport?

    @ObservationIgnored private let service: any SurfDataServing

    init(summary: SurfSummary, service: any SurfDataServing = SurfDataService()) {
        self.summary = summary
        self.service = service
    }

    func load() async {
        guard phase != .loaded else { return }

        phase = .loading
        do {
            report = try await service.surfReport(for: summary.beach, horizon: .today)
            guard !Task.isCancelled else { return }
            phase = .loaded
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            phase = .failed(error.localizedDescription)
        }
    }
}
