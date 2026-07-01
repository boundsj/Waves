import CoreLocation
import Foundation

public actor NOAACoopsTideClient: TideProviding {
    private let httpClient: any HTTPClient
    private let maximumStationDistanceMeters: Double
    private let maximumStationAttempts: Int
    private var cachedStations: [NOAAStation]?

    public init(
        httpClient: any HTTPClient = URLSessionHTTPClient(),
        maximumStationDistanceMeters: Double = 150_000,
        maximumStationAttempts: Int = 3
    ) {
        self.httpClient = httpClient
        self.maximumStationDistanceMeters = maximumStationDistanceMeters
        self.maximumStationAttempts = max(maximumStationAttempts, 1)
    }

    public func tideReport(coordinate: SurfCoordinate, date: Date) async throws -> TideReport? {
        let stations = try await stations()
        let selector = NOAAStationSelector(stations: stations)
        var lastStationError: (any Error)?
        let candidateStations = selector.stationsByDistance(
            from: coordinate,
            maximumDistanceMeters: maximumStationDistanceMeters
        )
        guard candidateStations.isEmpty == false else {
            throw SurfDataServiceError.noaaStationTooFar
        }

        for station in candidateStations.prefix(maximumStationAttempts) {
            do {
                if let report = try await tideReport(station: station, date: date) {
                    return report
                }
            } catch {
                lastStationError = error
            }
        }

        if let lastStationError {
            throw lastStationError
        }

        return nil
    }

    private func tideReport(station: NOAAStation, date: Date) async throws -> TideReport? {
        let readingsData = try await httpClient.data(
            from: try predictionsURL(stationID: station.id, interval: .hourly, date: date)
        )
        let readings = NOAAPredictionsResponse
            .decodeReadings(from: readingsData)?
            .sorted { $0.time < $1.time } ?? []
        guard readings.isEmpty == false else {
            return nil
        }

        let eventsData = try await httpClient.data(
            from: try predictionsURL(stationID: station.id, interval: .highLow, date: date)
        )
        let events = try NOAAPredictionsResponse
            .decode(from: eventsData)
            .events()
            .sorted { $0.time < $1.time }

        return TideReport(
            stationID: station.id,
            stationName: station.name,
            events: events,
            readings: readings,
            current: Self.currentTide(at: date, readings: readings)
        )
    }

    nonisolated func stationsURL() -> URL {
        URL(string: "https://api.tidesandcurrents.noaa.gov/mdapi/prod/webapi/stations.json?type=tidepredictions")!
    }

    nonisolated func predictionsURL(
        stationID: String,
        interval: NOAAPredictionInterval,
        date: Date
    ) throws -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.tidesandcurrents.noaa.gov"
        components.path = "/api/prod/datagetter"
        components.queryItems = [
            URLQueryItem(name: "begin_date", value: Self.noaaDateString(Self.noaaWindowStartDate(for: date))),
            URLQueryItem(name: "range", value: "72"),
            URLQueryItem(name: "station", value: stationID),
            URLQueryItem(name: "product", value: "predictions"),
            URLQueryItem(name: "datum", value: "MLLW"),
            URLQueryItem(name: "time_zone", value: "gmt"),
            URLQueryItem(name: "units", value: "english"),
            URLQueryItem(name: "interval", value: interval.rawValue),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "application", value: "WavesApp"),
        ]

        guard let url = components.url else {
            throw SurfDataServiceError.invalidURL
        }
        return url
    }

    private func stations() async throws -> [NOAAStation] {
        if let cachedStations {
            return cachedStations
        }

        let data = try await httpClient.data(from: stationsURL())
        let stations = try NOAAStationSelector.stations(from: data)
        cachedStations = stations
        return stations
    }

    private static func currentTide(at date: Date, readings: [TideReading]) -> CurrentTide? {
        let sortedReadings = readings.sorted { $0.time < $1.time }
        guard let laterIndex = sortedReadings.firstIndex(where: { $0.time >= date }) else {
            return nil
        }

        let later = sortedReadings[laterIndex]
        if later.time == date {
            let previous = laterIndex > sortedReadings.startIndex
                ? sortedReadings[sortedReadings.index(before: laterIndex)]
                : nil
            let nextIndex = sortedReadings.index(after: laterIndex)
            let next = nextIndex < sortedReadings.endIndex
                ? sortedReadings[nextIndex]
                : nil

            return CurrentTide(
                time: date,
                heightFeet: later.heightFeet,
                trend: exactReadingTrend(previous: previous, current: later, next: next)
            )
        }

        guard laterIndex > sortedReadings.startIndex else {
            return nil
        }

        let earlier = sortedReadings[sortedReadings.index(before: laterIndex)]
        let duration = later.time.timeIntervalSince(earlier.time)
        guard duration > 0 else {
            return nil
        }

        let ratio = date.timeIntervalSince(earlier.time) / duration
        let height = earlier.heightFeet + ((later.heightFeet - earlier.heightFeet) * ratio)

        return CurrentTide(
            time: date,
            heightFeet: (height * 100).rounded() / 100,
            trend: trend(from: earlier, to: later)
        )
    }

    private nonisolated static func trend(from earlier: TideReading, to later: TideReading) -> TideTrend {
        let delta = later.heightFeet - earlier.heightFeet
        if delta > 0.05 {
            return .rising
        }
        if delta < -0.05 {
            return .falling
        }
        return .steady
    }

    private nonisolated static func exactReadingTrend(
        previous: TideReading?,
        current: TideReading,
        next: TideReading?
    ) -> TideTrend {
        if let previous, let next {
            return trend(from: previous, to: next)
        }
        if let next {
            return trend(from: current, to: next)
        }
        if let previous {
            return trend(from: previous, to: current)
        }
        return .steady
    }

    private nonisolated static func noaaDateString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)!
        formatter.dateFormat = "yyyyMMdd"
        return formatter.string(from: date)
    }

    private nonisolated static func noaaWindowStartDate(for date: Date) -> Date {
        date.addingTimeInterval(-86_400)
    }
}

enum NOAAPredictionInterval: String, Sendable {
    case highLow = "hilo"
    case hourly = "h"
}

struct NOAAStation: Equatable, Sendable {
    let id: String
    let name: String?
    let coordinate: SurfCoordinate
}

struct NOAAStationSelector: Sendable {
    let stations: [NOAAStation]

    static func stations(from data: Data) throws -> [NOAAStation] {
        try JSONDecoder().decode(NOAAStationResponse.self, from: data).stations.compactMap { station in
            guard
                let latitude = station.lat.doubleValue,
                let longitude = station.lng.doubleValue
            else {
                return nil
            }

            return NOAAStation(
                id: station.id,
                name: station.name,
                coordinate: SurfCoordinate(latitude: latitude, longitude: longitude)
            )
        }
    }

    func nearestStation(
        to coordinate: SurfCoordinate,
        maximumDistanceMeters: Double
    ) -> NOAAStation? {
        stationsByDistance(from: coordinate, maximumDistanceMeters: maximumDistanceMeters).first
    }

    func stationsByDistance(
        from coordinate: SurfCoordinate,
        maximumDistanceMeters: Double
    ) -> [NOAAStation] {
        let origin = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        return stations
            .map { station in
                (
                    station: station,
                    distance: origin.distance(from: CLLocation(
                        latitude: station.coordinate.latitude,
                        longitude: station.coordinate.longitude
                    ))
                )
            }
            .filter { $0.distance <= maximumDistanceMeters }
            .sorted { $0.distance < $1.distance }
            .map { $0.station }
    }
}

private struct NOAAStationResponse: Decodable {
    let stations: [Station]

    struct Station: Decodable {
        let id: String
        let name: String?
        let lat: FlexibleDouble
        let lng: FlexibleDouble
    }
}

private struct NOAAPredictionsResponse: Decodable {
    let predictions: [Prediction]

    static func decode(from data: Data) throws -> NOAAPredictionsResponse {
        try JSONDecoder().decode(NOAAPredictionsResponse.self, from: data)
    }

    static func decodeReadings(from data: Data) -> [TideReading]? {
        try? decode(from: data).readings()
    }

    func events() throws -> [TideEvent] {
        try predictions.compactMap { prediction in
            guard let kind = prediction.eventKind else {
                return nil
            }

            return TideEvent(
                time: try SurfDateParser.noaaGMT.date(from: prediction.t),
                heightFeet: try prediction.heightFeet(),
                kind: kind
            )
        }
    }

    func readings() throws -> [TideReading] {
        try predictions.map { prediction in
            TideReading(
                time: try SurfDateParser.noaaGMT.date(from: prediction.t),
                heightFeet: try prediction.heightFeet()
            )
        }
    }

    struct Prediction: Decodable {
        let t: String
        let v: String
        let type: String?

        var eventKind: TideEventKind? {
            switch type {
            case "H":
                return .high
            case "L":
                return .low
            default:
                return nil
            }
        }

        func heightFeet() throws -> Double {
            guard let height = Double(v) else {
                throw SurfDataServiceError.missingRequiredField("NOAA prediction height")
            }
            return height
        }
    }
}

private struct FlexibleDouble: Decodable, Sendable {
    let doubleValue: Double?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let double = try? container.decode(Double.self) {
            doubleValue = double
        } else if let string = try? container.decode(String.self) {
            doubleValue = Double(string)
        } else {
            doubleValue = nil
        }
    }
}
