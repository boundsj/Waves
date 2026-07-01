import Foundation

public protocol BeachSearching: Sendable {
    func beaches(
        near coordinate: SurfCoordinate,
        radiusMeters: Double,
        limit: Int
    ) async throws -> [BeachSummary]

    func searchBeaches(
        matching query: String,
        near coordinate: SurfCoordinate?,
        radiusMeters: Double?,
        limit: Int
    ) async throws -> [BeachSummary]
}
