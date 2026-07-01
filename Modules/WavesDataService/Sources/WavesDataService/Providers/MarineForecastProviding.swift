import Foundation

public struct MarineForecast: Equatable, Sendable {
    public let current: SurfConditions
    public let hourly: [SurfConditions]
    public let timezoneIdentifier: String?

    public init(
        current: SurfConditions,
        hourly: [SurfConditions],
        timezoneIdentifier: String?
    ) {
        self.current = current
        self.hourly = hourly
        self.timezoneIdentifier = timezoneIdentifier
    }
}

public protocol MarineForecastProviding: Sendable {
    func forecast(
        coordinate: SurfCoordinate,
        request: SurfForecastRequest
    ) async throws -> MarineForecast

    func forecasts(
        coordinates: [SurfCoordinate],
        request: SurfForecastRequest
    ) async throws -> [SurfCoordinate: MarineForecast]
}
