import Foundation

public protocol SurfDataServing: Sendable {
    func nearbyBeaches(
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

    func surfSummaries(
        for beaches: [BeachSummary],
        horizon: SurfForecastHorizon
    ) async throws -> [SurfSummary]

    func surfReport(
        for beach: BeachSummary,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport

    func surfReport(
        at coordinate: SurfCoordinate,
        named displayName: String?,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport
}

public protocol SurfClock: Sendable {
    func now() -> Date
}

public struct SystemSurfClock: SurfClock {
    public init() {}

    public func now() -> Date {
        Date()
    }
}
