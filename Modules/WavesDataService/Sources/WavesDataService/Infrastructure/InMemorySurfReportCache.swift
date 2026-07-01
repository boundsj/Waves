import Foundation

struct SurfReportCacheKey: Hashable, Sendable {
    let beachID: String?
    let roundedLatitudeThousandths: Int
    let roundedLongitudeThousandths: Int
    let horizon: SurfForecastHorizon
    let localDayStart: Date?

    init(
        beachID: String?,
        coordinate: SurfCoordinate,
        horizon: SurfForecastHorizon,
        referenceDate: Date,
        calendar: Calendar = .current
    ) {
        self.beachID = beachID
        self.roundedLatitudeThousandths = Int((coordinate.latitude * 1_000).rounded())
        self.roundedLongitudeThousandths = Int((coordinate.longitude * 1_000).rounded())
        self.horizon = horizon
        switch horizon {
        case .today:
            self.localDayStart = calendar.startOfDay(for: referenceDate)
        case .nextHours:
            self.localDayStart = nil
        }
    }
}

actor InMemorySurfReportCache {
    private struct Entry {
        let report: SurfReport
        let expiresAt: Date
    }

    private let ttl: TimeInterval
    private var reports: [SurfReportCacheKey: Entry] = [:]
    private var inFlightTasks: [SurfReportCacheKey: Task<SurfReport, Error>] = [:]

    init(ttl: TimeInterval = 600) {
        self.ttl = ttl
    }

    func value(
        for key: SurfReportCacheKey,
        now: Date,
        load: @Sendable @escaping () async throws -> SurfReport
    ) async throws -> SurfReport {
        if let entry = reports[key], entry.expiresAt > now {
            return entry.report
        }
        reports[key] = nil

        if let task = inFlightTasks[key] {
            return try await task.value
        }

        let task = Task {
            try await load()
        }
        inFlightTasks[key] = task

        do {
            let report = try await task.value
            reports[key] = Entry(report: report, expiresAt: now.addingTimeInterval(ttl))
            inFlightTasks[key] = nil
            return report
        } catch {
            inFlightTasks[key] = nil
            throw error
        }
    }
}
