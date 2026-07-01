import Foundation
import Testing
@testable import WavesDataService

struct NOAACoopsTideClientTests {
    @Test func selectsNearestStationWithinMaximumDistance() throws {
        let stations = try NOAAStationSelector.stations(from: fixtureData("noaa_coops_stations"))
        let selector = NOAAStationSelector(stations: stations)
        let santaCruz = SurfCoordinate(latitude: 36.9516, longitude: -122.0269)

        #expect(selector.nearestStation(to: santaCruz, maximumDistanceMeters: 150_000)?.id == "9414290")
        #expect(selector.nearestStation(to: santaCruz, maximumDistanceMeters: 10_000) == nil)
    }

    @Test func throwsNoaaStationTooFarWhenNoStationIsWithinMaximumDistance() async throws {
        let queryDate = Date(timeIntervalSince1970: 1_782_941_400)
        let urlBuilder = NOAACoopsTideClient(httpClient: FakeHTTPClient(responses: [:]))
        let client = NOAACoopsTideClient(
            httpClient: FakeHTTPClient(responses: [
                urlBuilder.stationsURL(): try fixtureData("noaa_coops_stations"),
            ]),
            maximumStationDistanceMeters: 10_000
        )

        do {
            _ = try await client.tideReport(
                coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
                date: queryDate
            )
            Issue.record("Expected noaaStationTooFar")
        } catch SurfDataServiceError.noaaStationTooFar {
        } catch {
            Issue.record("Expected noaaStationTooFar, got \(error)")
        }
    }

    @Test func buildsExpectedNOAAURLs() throws {
        let client = NOAACoopsTideClient(httpClient: FakeHTTPClient(responses: [:]))
        let queryDate = Date(timeIntervalSince1970: 1_782_941_400)
        let eventsURL = try client.predictionsURL(stationID: "9414290", interval: .highLow, date: queryDate)
        let readingsURL = try client.predictionsURL(stationID: "9414290", interval: .hourly, date: queryDate)
        let stations = try #require(URLComponents(url: client.stationsURL(), resolvingAgainstBaseURL: false))
        let events = try #require(URLComponents(url: eventsURL, resolvingAgainstBaseURL: false))
        let readings = try #require(URLComponents(url: readingsURL, resolvingAgainstBaseURL: false))

        #expect(stations.queryItems?.first { $0.name == "type" }?.value == "tidepredictions")
        #expect(events.queryItems?.first { $0.name == "product" }?.value == "predictions")
        #expect(events.queryItems?.first { $0.name == "time_zone" }?.value == "gmt")
        #expect(events.queryItems?.first { $0.name == "interval" }?.value == "hilo")
        #expect(events.queryItems?.first { $0.name == "begin_date" }?.value == "20260630")
        #expect(events.queryItems?.first { $0.name == "range" }?.value == "72")
        #expect(readings.queryItems?.first { $0.name == "interval" }?.value == "h")
    }

    @Test func decodesTideReportAndInterpolatesCurrent() async throws {
        let queryDate = Date(timeIntervalSince1970: 1_782_941_400) // 2026-07-01 21:30:00 GMT
        let urlBuilder = NOAACoopsTideClient(httpClient: FakeHTTPClient(responses: [:]))
        let stationsURL = urlBuilder.stationsURL()
        let eventsURL = try urlBuilder.predictionsURL(stationID: "9414290", interval: .highLow, date: queryDate)
        let readingsURL = try urlBuilder.predictionsURL(stationID: "9414290", interval: .hourly, date: queryDate)
        let client = NOAACoopsTideClient(
            httpClient: FakeHTTPClient(responses: [
                stationsURL: try fixtureData("noaa_coops_stations"),
                eventsURL: try fixtureData("noaa_coops_tide_events"),
                readingsURL: try fixtureData("noaa_coops_tide_readings"),
            ])
        )

        let report = try await client.tideReport(
            coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            date: queryDate
        )

        #expect(report?.stationID == "9414290")
        #expect(report?.stationName == "San Francisco")
        #expect(report?.events.count == 2)
        #expect(report?.events.first?.kind == .high)
        #expect(report?.events.first?.heightFeet == 5.987)
        #expect(report?.events.first?.time == Date(timeIntervalSince1970: 1_782_889_800))
        #expect(report?.readings.count == 3)
        #expect(report?.current?.heightFeet == 4.95)
        #expect(report?.current?.trend == .rising)
    }

    @Test func skipsNearestStationWhenHourlyPredictionsAreUnsupported() async throws {
        let queryDate = Date(timeIntervalSince1970: 1_782_941_400)
        let urlBuilder = NOAACoopsTideClient(httpClient: FakeHTTPClient(responses: [:]))
        let nearestReadingsURL = try urlBuilder.predictionsURL(
            stationID: "9413745",
            interval: .hourly,
            date: queryDate
        )
        let sanFranciscoEventsURL = try urlBuilder.predictionsURL(
            stationID: "9414290",
            interval: .highLow,
            date: queryDate
        )
        let sanFranciscoReadingsURL = try urlBuilder.predictionsURL(
            stationID: "9414290",
            interval: .hourly,
            date: queryDate
        )
        let client = NOAACoopsTideClient(
            httpClient: FakeHTTPClient(responses: [
                urlBuilder.stationsURL(): try fixtureData("noaa_coops_stations_with_subordinate"),
                nearestReadingsURL: Data(#"{"error":{"message":"No hourly predictions available"}}"#.utf8),
                sanFranciscoEventsURL: try fixtureData("noaa_coops_tide_events"),
                sanFranciscoReadingsURL: try fixtureData("noaa_coops_tide_readings"),
            ])
        )

        let report = try await client.tideReport(
            coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            date: queryDate
        )

        #expect(report?.stationID == "9414290")
        #expect(report?.current?.heightFeet == 4.95)
    }

    @Test func skipsNearestStationWhenHourlyTransportFails() async throws {
        let queryDate = Date(timeIntervalSince1970: 1_782_941_400)
        let urlBuilder = NOAACoopsTideClient(httpClient: FakeHTTPClient(responses: [:]))
        let sanFranciscoEventsURL = try urlBuilder.predictionsURL(
            stationID: "9414290",
            interval: .highLow,
            date: queryDate
        )
        let sanFranciscoReadingsURL = try urlBuilder.predictionsURL(
            stationID: "9414290",
            interval: .hourly,
            date: queryDate
        )
        let client = NOAACoopsTideClient(
            httpClient: FakeHTTPClient(responses: [
                urlBuilder.stationsURL(): try fixtureData("noaa_coops_stations_with_subordinate"),
                sanFranciscoEventsURL: try fixtureData("noaa_coops_tide_events"),
                sanFranciscoReadingsURL: try fixtureData("noaa_coops_tide_readings"),
            ])
        )

        let report = try await client.tideReport(
            coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            date: queryDate
        )

        #expect(report?.stationID == "9414290")
        #expect(report?.current?.heightFeet == 4.95)
    }

    @Test func exactHourlyReadingStillUsesNeighboringTrend() async throws {
        let queryDate = Date(timeIntervalSince1970: 1_782_939_600) // 2026-07-01 21:00:00 GMT
        let urlBuilder = NOAACoopsTideClient(httpClient: FakeHTTPClient(responses: [:]))
        let client = NOAACoopsTideClient(
            httpClient: FakeHTTPClient(responses: [
                urlBuilder.stationsURL(): try fixtureData("noaa_coops_stations"),
                try urlBuilder.predictionsURL(
                    stationID: "9414290",
                    interval: .highLow,
                    date: queryDate
                ): try fixtureData("noaa_coops_tide_events"),
                try urlBuilder.predictionsURL(
                    stationID: "9414290",
                    interval: .hourly,
                    date: queryDate
                ): try fixtureData("noaa_coops_tide_readings"),
            ])
        )

        let report = try await client.tideReport(
            coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            date: queryDate
        )

        #expect(report?.current?.heightFeet == 4.8)
        #expect(report?.current?.trend == .rising)
    }

    @Test func throwsWhenHighLowEventsFail() async throws {
        let queryDate = Date(timeIntervalSince1970: 1_782_941_400)
        let urlBuilder = NOAACoopsTideClient(httpClient: FakeHTTPClient(responses: [:]))
        let client = NOAACoopsTideClient(
            httpClient: FakeHTTPClient(responses: [
                urlBuilder.stationsURL(): try fixtureData("noaa_coops_stations"),
                try urlBuilder.predictionsURL(
                    stationID: "9414290",
                    interval: .hourly,
                    date: queryDate
                ): try fixtureData("noaa_coops_tide_readings"),
            ])
        )

        do {
            _ = try await client.tideReport(
                coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
                date: queryDate
            )
            Issue.record("Expected high/low event transport error")
        } catch SurfDataServiceError.httpStatus(404) {
        } catch {
            Issue.record("Expected httpStatus(404), got \(error)")
        }
    }

    @Test func throwsHourlyTransportFailures() async throws {
        let queryDate = Date(timeIntervalSince1970: 1_782_941_400)
        let urlBuilder = NOAACoopsTideClient(httpClient: FakeHTTPClient(responses: [:]))
        let client = NOAACoopsTideClient(
            httpClient: FakeHTTPClient(responses: [
                urlBuilder.stationsURL(): try fixtureData("noaa_coops_stations"),
            ])
        )

        do {
            _ = try await client.tideReport(
                coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
                date: queryDate
            )
            Issue.record("Expected transport error")
        } catch SurfDataServiceError.httpStatus(404) {
        } catch {
            Issue.record("Expected httpStatus(404), got \(error)")
        }
    }

    @Test func capsStationFallbackAttempts() async throws {
        let queryDate = Date(timeIntervalSince1970: 1_782_941_400)
        let urlBuilder = NOAACoopsTideClient(httpClient: FakeHTTPClient(responses: [:]))
        let recordingHTTPClient = RecordingHTTPClient(responses: [
            urlBuilder.stationsURL(): Self.manyNearbyStationsData(),
        ])
        let client = NOAACoopsTideClient(
            httpClient: recordingHTTPClient,
            maximumStationAttempts: 3
        )

        do {
            _ = try await client.tideReport(
                coordinate: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
                date: queryDate
            )
            Issue.record("Expected transport error")
        } catch SurfDataServiceError.httpStatus(404) {
        } catch {
            Issue.record("Expected httpStatus(404), got \(error)")
        }

        let attemptedStationIDs = await recordingHTTPClient.requestedURLs().compactMap { url -> String? in
            guard
                let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
                components.queryItems?.first(where: { $0.name == "product" })?.value == "predictions",
                components.queryItems?.first(where: { $0.name == "interval" })?.value == "h"
            else {
                return nil
            }
            return components.queryItems?.first(where: { $0.name == "station" })?.value
        }

        #expect(attemptedStationIDs == ["9413001", "9413002", "9413003"])
    }

    private static func manyNearbyStationsData() -> Data {
        Data(
            #"""
            {
              "count": 5,
              "stations": [
                { "id": "9413001", "name": "Nearest One", "lat": "36.9520", "lng": "-122.0270" },
                { "id": "9413002", "name": "Nearest Two", "lat": "36.9600", "lng": "-122.0200" },
                { "id": "9413003", "name": "Nearest Three", "lat": "37.0000", "lng": "-122.0000" },
                { "id": "9413004", "name": "Nearest Four", "lat": "37.1000", "lng": "-122.1000" },
                { "id": "9413005", "name": "Nearest Five", "lat": "37.2000", "lng": "-122.2000" }
              ]
            }
            """#.utf8
        )
    }
}

private actor RecordingHTTPClient: HTTPClient {
    private let responses: [URL: Data]
    private var urls: [URL] = []

    init(responses: [URL: Data]) {
        self.responses = responses
    }

    func data(from url: URL) async throws -> Data {
        urls.append(url)
        guard let data = responses[url] else {
            throw SurfDataServiceError.httpStatus(404)
        }
        return data
    }

    func requestedURLs() -> [URL] {
        urls
    }
}
