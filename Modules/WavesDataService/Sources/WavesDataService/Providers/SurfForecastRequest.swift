import Foundation

public struct SurfForecastRequest: Hashable, Sendable {
    public let horizon: SurfForecastHorizon
    public let referenceDate: Date

    public init(horizon: SurfForecastHorizon, referenceDate: Date) {
        self.horizon = horizon
        self.referenceDate = referenceDate
    }
}

extension SurfForecastRequest {
    var openMeteoQueryItems: [URLQueryItem] {
        switch horizon {
        case .nextHours(let hours):
            let boundedHours = min(max(hours, 1), 72)
            return [URLQueryItem(name: "forecast_hours", value: String(boundedHours))]
        case .today:
            return [
                URLQueryItem(name: "past_hours", value: "24"),
                URLQueryItem(name: "forecast_hours", value: "36"),
            ]
        }
    }

    func includes(date: Date, timezoneIdentifier: String?) -> Bool {
        guard horizon == .today else {
            return true
        }

        var calendar = Calendar(identifier: .gregorian)
        if
            let timezoneIdentifier,
            let timeZone = TimeZone(identifier: timezoneIdentifier)
        {
            calendar.timeZone = timeZone
        } else {
            calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        }

        return calendar.isDate(date, inSameDayAs: referenceDate)
    }
}
