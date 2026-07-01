import Foundation

public struct OpenMeteoWeatherClient: WeatherForecastProviding {
    private static let currentVariables = [
        "temperature_2m",
        "apparent_temperature",
        "precipitation",
        "weather_code",
        "cloud_cover",
        "wind_speed_10m",
        "wind_direction_10m",
        "wind_gusts_10m",
        "uv_index",
    ].joined(separator: ",")

    private static let hourlyVariables = [
        "temperature_2m",
        "precipitation_probability",
        "weather_code",
        "cloud_cover",
        "visibility",
        "wind_speed_10m",
        "wind_direction_10m",
        "wind_gusts_10m",
        "uv_index",
    ].joined(separator: ",")

    private let httpClient: any HTTPClient

    public init(httpClient: any HTTPClient = URLSessionHTTPClient()) {
        self.httpClient = httpClient
    }

    public func forecast(
        coordinate: SurfCoordinate,
        request: SurfForecastRequest
    ) async throws -> WeatherForecast {
        let data = try await httpClient.data(from: try url(coordinate: coordinate, request: request))
        let response = try JSONDecoder().decode(OpenMeteoWeatherResponse.self, from: data)
        return response.toWeatherForecast(filteredBy: request)
    }

    public func forecasts(
        coordinates: [SurfCoordinate],
        request: SurfForecastRequest
    ) async throws -> [SurfCoordinate: WeatherForecast] {
        guard coordinates.isEmpty == false else {
            return [:]
        }

        let data = try await httpClient.data(from: try url(coordinates: coordinates, request: request))
        let envelope = try JSONDecoder().decode(OpenMeteoWeatherEnvelope.self, from: data)
        guard envelope.responses.count == coordinates.count else {
            throw SurfDataServiceError.invalidResponse
        }
        let pairs = zip(coordinates, envelope.responses).map { coordinate, response in
            (coordinate, response.toWeatherForecast(filteredBy: request))
        }

        return Dictionary(pairs, uniquingKeysWith: { existing, _ in existing })
    }

    func url(coordinate: SurfCoordinate, request: SurfForecastRequest) throws -> URL {
        try url(coordinates: [coordinate], request: request)
    }

    func url(coordinates: [SurfCoordinate], request: SurfForecastRequest) throws -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.open-meteo.com"
        components.path = "/v1/forecast"
        components.queryItems = baseQueryItems(coordinates: coordinates) + request.openMeteoQueryItems

        guard let url = components.url else {
            throw SurfDataServiceError.invalidURL
        }
        return url
    }

    private func baseQueryItems(coordinates: [SurfCoordinate]) -> [URLQueryItem] {
        [
            URLQueryItem(
                name: "latitude",
                value: coordinates.map { Self.coordinateValue($0.latitude) }.joined(separator: ",")
            ),
            URLQueryItem(
                name: "longitude",
                value: coordinates.map { Self.coordinateValue($0.longitude) }.joined(separator: ",")
            ),
            URLQueryItem(name: "current", value: Self.currentVariables),
            URLQueryItem(name: "hourly", value: Self.hourlyVariables),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "timeformat", value: "unixtime"),
            URLQueryItem(name: "temperature_unit", value: "fahrenheit"),
            URLQueryItem(name: "wind_speed_unit", value: "mph"),
            URLQueryItem(name: "precipitation_unit", value: "inch"),
        ]
    }

    private static func coordinateValue(_ value: Double) -> String {
        String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), value)
    }
}

private struct OpenMeteoWeatherEnvelope: Decodable {
    let responses: [OpenMeteoWeatherResponse]

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let responses = try? container.decode([OpenMeteoWeatherResponse].self) {
            self.responses = responses
        } else {
            responses = [try container.decode(OpenMeteoWeatherResponse.self)]
        }
    }
}

private struct OpenMeteoWeatherResponse: Decodable {
    let timezone: String?
    let current: Current
    let hourly: Hourly

    func toWeatherForecast(filteredBy request: SurfForecastRequest) -> WeatherForecast {
        WeatherForecast(
            current: current.condition,
            hourly: hourly.conditions(timezoneIdentifier: timezone, request: request),
            attribution: [.openMeteo],
            timezoneIdentifier: timezone
        )
    }
}

private extension OpenMeteoWeatherResponse {
    struct Current: Decodable {
        let time: TimeInterval
        let temperature2m: Double?
        let apparentTemperature: Double?
        let weatherCode: Int?
        let cloudCover: Double?
        let windSpeed10m: Double?
        let windDirection10m: Double?
        let windGusts10m: Double?
        let uvIndex: Double?

        var condition: SurfConditions {
            SurfConditions(
                time: SurfDateParser.openMeteoUnixDate(time),
                wave: nil,
                primarySwell: nil,
                windWave: nil,
                seaSurfaceTemperatureCelsius: nil,
                oceanCurrent: nil,
                wind: DirectedSpeed(
                    speed: windSpeed10m,
                    unit: .milesPerHour,
                    directionDegrees: windDirection10m
                ),
                windGustMph: windGusts10m,
                airTemperatureFahrenheit: temperature2m,
                apparentTemperatureFahrenheit: apparentTemperature,
                precipitationProbability: nil,
                cloudCover: cloudCover,
                visibilityMeters: nil,
                uvIndex: uvIndex,
                weatherCode: weatherCode
            )
        }

        enum CodingKeys: String, CodingKey {
            case time
            case temperature2m = "temperature_2m"
            case apparentTemperature = "apparent_temperature"
            case weatherCode = "weather_code"
            case cloudCover = "cloud_cover"
            case windSpeed10m = "wind_speed_10m"
            case windDirection10m = "wind_direction_10m"
            case windGusts10m = "wind_gusts_10m"
            case uvIndex = "uv_index"
        }
    }

    struct Hourly: Decodable {
        let time: [TimeInterval]
        let temperature2m: [Double?]?
        let precipitationProbability: [Double?]?
        let weatherCode: [Int?]?
        let cloudCover: [Double?]?
        let visibility: [Double?]?
        let windSpeed10m: [Double?]?
        let windDirection10m: [Double?]?
        let windGusts10m: [Double?]?
        let uvIndex: [Double?]?

        func conditions(
            timezoneIdentifier: String?,
            request: SurfForecastRequest
        ) -> [SurfConditions] {
            time.enumerated().compactMap { index, timestamp in
                let date = SurfDateParser.openMeteoUnixDate(timestamp)
                guard request.includes(date: date, timezoneIdentifier: timezoneIdentifier) else {
                    return nil
                }

                return SurfConditions(
                    time: date,
                    wave: nil,
                    primarySwell: nil,
                    windWave: nil,
                    seaSurfaceTemperatureCelsius: nil,
                    oceanCurrent: nil,
                    wind: DirectedSpeed(
                        speed: value(windSpeed10m, at: index),
                        unit: .milesPerHour,
                        directionDegrees: value(windDirection10m, at: index)
                    ),
                    windGustMph: value(windGusts10m, at: index),
                    airTemperatureFahrenheit: value(temperature2m, at: index),
                    apparentTemperatureFahrenheit: nil,
                    precipitationProbability: value(precipitationProbability, at: index),
                    cloudCover: value(cloudCover, at: index),
                    visibilityMeters: value(visibility, at: index),
                    uvIndex: value(uvIndex, at: index),
                    weatherCode: value(weatherCode, at: index)
                )
            }
        }

        enum CodingKeys: String, CodingKey {
            case time
            case temperature2m = "temperature_2m"
            case precipitationProbability = "precipitation_probability"
            case weatherCode = "weather_code"
            case cloudCover = "cloud_cover"
            case visibility
            case windSpeed10m = "wind_speed_10m"
            case windDirection10m = "wind_direction_10m"
            case windGusts10m = "wind_gusts_10m"
            case uvIndex = "uv_index"
        }
    }
}

private func value<T>(_ values: [T?]?, at index: Int) -> T? {
    guard let values, values.indices.contains(index) else {
        return nil
    }
    return values[index]
}
