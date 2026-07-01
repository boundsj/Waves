import Foundation

enum SurfDateParser {
    static let noaaGMT = FixedZoneDateParser(
        format: "yyyy-MM-dd HH:mm",
        timeZone: TimeZone(secondsFromGMT: 0)!
    )

    static func openMeteoUnixDate(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSince1970: seconds)
    }
}

struct FixedZoneDateParser: Sendable {
    let format: String
    let timeZone: TimeZone

    func date(from value: String) throws -> Date {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = format

        guard let date = formatter.date(from: value) else {
            throw SurfDataServiceError.dateParsingFailed(value)
        }
        return date
    }
}
