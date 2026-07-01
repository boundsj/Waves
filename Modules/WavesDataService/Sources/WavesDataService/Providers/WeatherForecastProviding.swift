import Foundation

public struct WeatherForecast: Equatable, Sendable {
    public let current: SurfConditions
    public let hourly: [SurfConditions]
    public let attribution: [DataAttribution]
    public let timezoneIdentifier: String?

    public init(
        current: SurfConditions,
        hourly: [SurfConditions],
        attribution: [DataAttribution],
        timezoneIdentifier: String?
    ) {
        self.current = current
        self.hourly = hourly
        self.attribution = attribution
        self.timezoneIdentifier = timezoneIdentifier
    }
}

public protocol WeatherForecastProviding: Sendable {
    func forecast(
        coordinate: SurfCoordinate,
        request: SurfForecastRequest
    ) async throws -> WeatherForecast

    func forecasts(
        coordinates: [SurfCoordinate],
        request: SurfForecastRequest
    ) async throws -> [SurfCoordinate: WeatherForecast]
}
