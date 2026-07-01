import Foundation
import Testing
@testable import WavesDataService

struct OpenMeteoWeatherClientTests {
    @Test func buildsExpectedWeatherURLWithCurrentUV() throws {
        let client = OpenMeteoWeatherClient(httpClient: FakeHTTPClient(responses: [:]))
        let url = try client.url(
            coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            request: SurfForecastRequest(
                horizon: .nextHours(24),
                referenceDate: Date(timeIntervalSince1970: 1_782_932_400)
            )
        )
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let current = components.queryItems?.first { $0.name == "current" }?.value
        let hourly = components.queryItems?.first { $0.name == "hourly" }?.value

        #expect(url.host == "api.open-meteo.com")
        #expect(components.query?.contains("temperature_unit=fahrenheit") == true)
        #expect(components.query?.contains("wind_speed_unit=mph") == true)
        #expect(components.query?.contains("precipitation_unit=inch") == true)
        #expect(components.query?.contains("timeformat=unixtime") == true)
        #expect(components.query?.contains("forecast_hours=24") == true)
        #expect(current?.split(separator: ",").contains("uv_index") == true)
        #expect(hourly?.split(separator: ",").contains("uv_index") == true)
    }

    @Test func buildsTodayWeatherURLWithPastHours() throws {
        let client = OpenMeteoWeatherClient(httpClient: FakeHTTPClient(responses: [:]))
        let url = try client.url(
            coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            request: SurfForecastRequest(
                horizon: .today,
                referenceDate: Date(timeIntervalSince1970: 1_782_932_400)
            )
        )
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))

        #expect(components.query?.contains("past_hours=24") == true)
        #expect(components.query?.contains("forecast_hours=36") == true)
    }

    @Test func buildsBatchWeatherURL() throws {
        let client = OpenMeteoWeatherClient(httpClient: FakeHTTPClient(responses: [:]))
        let url = try client.url(
            coordinates: [
                SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
                SurfCoordinate(latitude: 37.7594, longitude: -122.5107),
            ],
            request: SurfForecastRequest(
                horizon: .nextHours(24),
                referenceDate: Date(timeIntervalSince1970: 1_782_932_400)
            )
        )
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let latitude = components.queryItems?.first { $0.name == "latitude" }?.value
        let longitude = components.queryItems?.first { $0.name == "longitude" }?.value

        #expect(latitude == "36.9516,37.7594")
        #expect(longitude == "-122.0269,-122.5107")
    }

    @Test func decodesWeatherFixtureWithCurrentUV() async throws {
        let request = SurfForecastRequest(
            horizon: .nextHours(24),
            referenceDate: Date(timeIntervalSince1970: 1_782_932_400)
        )
        let url = try OpenMeteoWeatherClient(httpClient: FakeHTTPClient(responses: [:])).url(
            coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            request: request
        )
        let data = try fixtureData("open_meteo_weather_santa_cruz")
        let client = OpenMeteoWeatherClient(httpClient: FakeHTTPClient(responses: [url: data]))

        let forecast = try await client.forecast(
            coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            request: request
        )

        #expect(forecast.current.wind?.speed == 12.4)
        #expect(forecast.current.wind?.unit == .milesPerHour)
        #expect(forecast.current.uvIndex == 6.1)
        #expect(forecast.hourly.first?.precipitationProbability == 20)
        #expect(forecast.hourly.first?.uvIndex == 6.1)
        #expect(forecast.attribution == [.openMeteo])
        #expect(forecast.timezoneIdentifier == "America/Los_Angeles")
    }

    @Test func batchWeatherForecastRejectsMismatchedResponseCount() async throws {
        let request = SurfForecastRequest(
            horizon: .nextHours(24),
            referenceDate: Date(timeIntervalSince1970: 1_782_932_400)
        )
        let coordinates = [
            SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            SurfCoordinate(latitude: 37.7594, longitude: -122.5107),
        ]
        let url = try OpenMeteoWeatherClient(httpClient: FakeHTTPClient(responses: [:])).url(
            coordinates: coordinates,
            request: request
        )
        let client = OpenMeteoWeatherClient(
            httpClient: FakeHTTPClient(responses: [
                url: try fixtureData("open_meteo_weather_santa_cruz"),
            ])
        )

        do {
            _ = try await client.forecasts(coordinates: coordinates, request: request)
            Issue.record("Expected invalidResponse")
        } catch SurfDataServiceError.invalidResponse {
        } catch {
            Issue.record("Expected invalidResponse, got \(error)")
        }
    }
}
