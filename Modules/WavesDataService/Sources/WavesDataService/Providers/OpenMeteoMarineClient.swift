import Foundation

public struct OpenMeteoMarineClient: MarineForecastProviding {
    private static let marineVariables = [
        "wave_height",
        "wave_direction",
        "wave_period",
        "swell_wave_height",
        "swell_wave_direction",
        "swell_wave_period",
        "wind_wave_height",
        "wind_wave_direction",
        "wind_wave_period",
        "sea_surface_temperature",
        "ocean_current_velocity",
        "ocean_current_direction",
    ].joined(separator: ",")

    private let httpClient: any HTTPClient

    public init(httpClient: any HTTPClient = URLSessionHTTPClient()) {
        self.httpClient = httpClient
    }

    public func forecast(
        coordinate: SurfCoordinate,
        request: SurfForecastRequest
    ) async throws -> MarineForecast {
        let data = try await httpClient.data(from: try url(coordinate: coordinate, request: request))
        let response = try JSONDecoder().decode(OpenMeteoMarineResponse.self, from: data)
        return try response.toMarineForecast(filteredBy: request)
    }

    public func forecasts(
        coordinates: [SurfCoordinate],
        request: SurfForecastRequest
    ) async throws -> [SurfCoordinate: MarineForecast] {
        guard coordinates.isEmpty == false else {
            return [:]
        }

        let data = try await httpClient.data(from: try url(coordinates: coordinates, request: request))
        let envelope = try JSONDecoder().decode(OpenMeteoMarineEnvelope.self, from: data)
        guard envelope.responses.count == coordinates.count else {
            throw SurfDataServiceError.invalidResponse
        }
        let pairs = try zip(coordinates, envelope.responses).map { coordinate, response in
            (coordinate, try response.toMarineForecast(filteredBy: request))
        }

        return Dictionary(pairs, uniquingKeysWith: { existing, _ in existing })
    }

    func url(coordinate: SurfCoordinate, request: SurfForecastRequest) throws -> URL {
        try url(coordinates: [coordinate], request: request)
    }

    func url(coordinates: [SurfCoordinate], request: SurfForecastRequest) throws -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "marine-api.open-meteo.com"
        components.path = "/v1/marine"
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
            URLQueryItem(name: "current", value: Self.marineVariables),
            URLQueryItem(name: "hourly", value: Self.marineVariables),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "timeformat", value: "unixtime"),
            URLQueryItem(name: "length_unit", value: "imperial"),
            URLQueryItem(name: "cell_selection", value: "sea"),
        ]
    }

    private static func coordinateValue(_ value: Double) -> String {
        String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), value)
    }
}

private struct OpenMeteoMarineEnvelope: Decodable {
    let responses: [OpenMeteoMarineResponse]

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let responses = try? container.decode([OpenMeteoMarineResponse].self) {
            self.responses = responses
        } else {
            responses = [try container.decode(OpenMeteoMarineResponse.self)]
        }
    }
}

private struct OpenMeteoMarineResponse: Decodable {
    let timezone: String?
    let current: Current
    let hourly: Hourly

    func toMarineForecast(filteredBy request: SurfForecastRequest) throws -> MarineForecast {
        let hourly = hourly.conditions(timezoneIdentifier: timezone, request: request)
        return MarineForecast(
            current: current.condition,
            hourly: hourly,
            timezoneIdentifier: timezone
        )
    }
}

private extension OpenMeteoMarineResponse {
    struct Current: Decodable {
        let time: TimeInterval
        let waveHeight: Double?
        let waveDirection: Double?
        let wavePeriod: Double?
        let swellWaveHeight: Double?
        let swellWaveDirection: Double?
        let swellWavePeriod: Double?
        let windWaveHeight: Double?
        let windWaveDirection: Double?
        let windWavePeriod: Double?
        let seaSurfaceTemperature: Double?
        let oceanCurrentVelocity: Double?
        let oceanCurrentDirection: Double?

        var condition: SurfConditions {
            SurfConditions(
                time: SurfDateParser.openMeteoUnixDate(time),
                wave: WaveComponent(
                    heightFeet: waveHeight,
                    directionDegrees: waveDirection,
                    periodSeconds: wavePeriod
                ),
                primarySwell: WaveComponent(
                    heightFeet: swellWaveHeight,
                    directionDegrees: swellWaveDirection,
                    periodSeconds: swellWavePeriod
                ),
                windWave: WaveComponent(
                    heightFeet: windWaveHeight,
                    directionDegrees: windWaveDirection,
                    periodSeconds: windWavePeriod
                ),
                seaSurfaceTemperatureCelsius: seaSurfaceTemperature,
                oceanCurrent: DirectedSpeed(
                    speed: oceanCurrentVelocity,
                    unit: .kilometersPerHour,
                    directionDegrees: oceanCurrentDirection
                ),
                wind: nil,
                windGustMph: nil,
                airTemperatureFahrenheit: nil,
                apparentTemperatureFahrenheit: nil,
                precipitationProbability: nil,
                cloudCover: nil,
                visibilityMeters: nil,
                uvIndex: nil,
                weatherCode: nil
            )
        }

        enum CodingKeys: String, CodingKey {
            case time
            case waveHeight = "wave_height"
            case waveDirection = "wave_direction"
            case wavePeriod = "wave_period"
            case swellWaveHeight = "swell_wave_height"
            case swellWaveDirection = "swell_wave_direction"
            case swellWavePeriod = "swell_wave_period"
            case windWaveHeight = "wind_wave_height"
            case windWaveDirection = "wind_wave_direction"
            case windWavePeriod = "wind_wave_period"
            case seaSurfaceTemperature = "sea_surface_temperature"
            case oceanCurrentVelocity = "ocean_current_velocity"
            case oceanCurrentDirection = "ocean_current_direction"
        }
    }

    struct Hourly: Decodable {
        let time: [TimeInterval]
        let waveHeight: [Double?]?
        let waveDirection: [Double?]?
        let wavePeriod: [Double?]?
        let swellWaveHeight: [Double?]?
        let swellWaveDirection: [Double?]?
        let swellWavePeriod: [Double?]?
        let windWaveHeight: [Double?]?
        let windWaveDirection: [Double?]?
        let windWavePeriod: [Double?]?
        let seaSurfaceTemperature: [Double?]?
        let oceanCurrentVelocity: [Double?]?
        let oceanCurrentDirection: [Double?]?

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
                    wave: WaveComponent(
                        heightFeet: value(waveHeight, at: index),
                        directionDegrees: value(waveDirection, at: index),
                        periodSeconds: value(wavePeriod, at: index)
                    ),
                    primarySwell: WaveComponent(
                        heightFeet: value(swellWaveHeight, at: index),
                        directionDegrees: value(swellWaveDirection, at: index),
                        periodSeconds: value(swellWavePeriod, at: index)
                    ),
                    windWave: WaveComponent(
                        heightFeet: value(windWaveHeight, at: index),
                        directionDegrees: value(windWaveDirection, at: index),
                        periodSeconds: value(windWavePeriod, at: index)
                    ),
                    seaSurfaceTemperatureCelsius: value(seaSurfaceTemperature, at: index),
                    oceanCurrent: DirectedSpeed(
                        speed: value(oceanCurrentVelocity, at: index),
                        unit: .kilometersPerHour,
                        directionDegrees: value(oceanCurrentDirection, at: index)
                    ),
                    wind: nil,
                    windGustMph: nil,
                    airTemperatureFahrenheit: nil,
                    apparentTemperatureFahrenheit: nil,
                    precipitationProbability: nil,
                    cloudCover: nil,
                    visibilityMeters: nil,
                    uvIndex: nil,
                    weatherCode: nil
                )
            }
        }

        enum CodingKeys: String, CodingKey {
            case time
            case waveHeight = "wave_height"
            case waveDirection = "wave_direction"
            case wavePeriod = "wave_period"
            case swellWaveHeight = "swell_wave_height"
            case swellWaveDirection = "swell_wave_direction"
            case swellWavePeriod = "swell_wave_period"
            case windWaveHeight = "wind_wave_height"
            case windWaveDirection = "wind_wave_direction"
            case windWavePeriod = "wind_wave_period"
            case seaSurfaceTemperature = "sea_surface_temperature"
            case oceanCurrentVelocity = "ocean_current_velocity"
            case oceanCurrentDirection = "ocean_current_direction"
        }
    }
}

private func value(_ values: [Double?]?, at index: Int) -> Double? {
    guard let values, values.indices.contains(index) else {
        return nil
    }
    return values[index]
}
