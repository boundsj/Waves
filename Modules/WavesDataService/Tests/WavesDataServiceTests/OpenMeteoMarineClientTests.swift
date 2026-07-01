import Foundation
import Testing
@testable import WavesDataService

struct OpenMeteoMarineClientTests {
    @Test func buildsExpectedMarineURL() throws {
        let client = OpenMeteoMarineClient(httpClient: FakeHTTPClient(responses: [:]))
        let url = try client.url(
            coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            request: SurfForecastRequest(
                horizon: .nextHours(6),
                referenceDate: Date(timeIntervalSince1970: 1_782_932_400)
            )
        )
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))

        #expect(url.host == "marine-api.open-meteo.com")
        #expect(components.query?.contains("cell_selection=sea") == true)
        #expect(components.query?.contains("length_unit=imperial") == true)
        #expect(components.query?.contains("timeformat=unixtime") == true)
        #expect(components.query?.contains("forecast_hours=6") == true)
    }

    @Test func buildsTodayMarineURLWithPastHours() throws {
        let client = OpenMeteoMarineClient(httpClient: FakeHTTPClient(responses: [:]))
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

    @Test func buildsBatchMarineURL() throws {
        let client = OpenMeteoMarineClient(httpClient: FakeHTTPClient(responses: [:]))
        let url = try client.url(
            coordinates: [
                SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
                SurfCoordinate(latitude: 37.7594, longitude: -122.5107),
            ],
            request: SurfForecastRequest(
                horizon: .nextHours(6),
                referenceDate: Date(timeIntervalSince1970: 1_782_932_400)
            )
        )
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let latitude = components.queryItems?.first { $0.name == "latitude" }?.value
        let longitude = components.queryItems?.first { $0.name == "longitude" }?.value

        #expect(latitude == "36.9516,37.7594")
        #expect(longitude == "-122.0269,-122.5107")
    }

    @Test func decodesMarineFixture() async throws {
        let request = SurfForecastRequest(
            horizon: .nextHours(6),
            referenceDate: Date(timeIntervalSince1970: 1_782_932_400)
        )
        let url = try OpenMeteoMarineClient(httpClient: FakeHTTPClient(responses: [:])).url(
            coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            request: request
        )
        let data = try fixtureData("open_meteo_marine_santa_cruz")
        let client = OpenMeteoMarineClient(httpClient: FakeHTTPClient(responses: [url: data]))

        let forecast = try await client.forecast(
            coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            request: request
        )

        #expect(forecast.current.wave?.heightFeet == 5.774)
        #expect(forecast.current.primarySwell?.directionDegrees == 297)
        #expect(forecast.current.oceanCurrent?.unit == .kilometersPerHour)
        #expect(forecast.timezoneIdentifier == "America/Los_Angeles")
        #expect(forecast.hourly.count == 2)
    }

    @Test func batchMarineForecastRejectsMismatchedResponseCount() async throws {
        let request = SurfForecastRequest(
            horizon: .nextHours(6),
            referenceDate: Date(timeIntervalSince1970: 1_782_932_400)
        )
        let coordinates = [
            SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            SurfCoordinate(latitude: 37.7594, longitude: -122.5107),
        ]
        let url = try OpenMeteoMarineClient(httpClient: FakeHTTPClient(responses: [:])).url(
            coordinates: coordinates,
            request: request
        )
        let client = OpenMeteoMarineClient(
            httpClient: FakeHTTPClient(responses: [
                url: try fixtureData("open_meteo_marine_santa_cruz"),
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
