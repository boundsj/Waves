import Foundation

struct SurfScoreProvider: Sendable {
    func score(conditions: SurfConditions) -> SurfScore {
        let value = min(max(rawScore(for: conditions), 0), 100)
        return SurfScore(
            value: value,
            tier: tier(for: value),
            confidence: .low
        )
    }

    func tier(for value: Int) -> SurfScoreTier {
        if value >= 80 {
            return .epic
        }
        if value >= 65 {
            return .good
        }
        if value >= 45 {
            return .fair
        }
        return .flat
    }

    func bestWindow(from hourly: [SurfConditions]) -> SurfBestWindow? {
        let scored = hourly
            .filter(isScorable)
            .map { (conditions: $0, score: score(conditions: $0).value) }
            .sorted { $0.conditions.time < $1.conditions.time }
        guard scored.count >= 2 else {
            return nil
        }

        var best: (startIndex: Int, endIndex: Int, average: Double)?
        for spanLength in [2, 3] where scored.count >= spanLength {
            for startIndex in 0...(scored.count - spanLength) {
                let endIndex = startIndex + spanLength - 1
                let total = scored[startIndex...endIndex].reduce(0) { $0 + $1.score }
                let average = Double(total) / Double(spanLength)
                if
                    best == nil ||
                    average > best!.average ||
                    (average == best!.average && spanLength > (best!.endIndex - best!.startIndex + 1))
                {
                    best = (startIndex, endIndex, average)
                }
            }
        }

        guard let best else {
            return nil
        }

        let start = scored[best.startIndex].conditions.time
        let end = scored[best.endIndex].conditions.time.addingTimeInterval(
            endPadding(for: scored.map(\.conditions.time), at: best.endIndex)
        )
        return SurfBestWindow(start: start, end: end)
    }

    private func rawScore(for conditions: SurfConditions) -> Int {
        var score = 0

        if let height = conditions.wave?.heightFeet {
            if height < 1 {
                score += 5
            } else if height < 2 {
                score += 15
            } else if height <= 6 {
                score += 30
            } else if height <= 10 {
                score += 20
            } else {
                score += 10
            }
        }

        if let period = conditions.primarySwell?.periodSeconds {
            if period >= 14 {
                score += 35
            } else if period >= 10 {
                score += 20
            } else if period >= 7 {
                score += 10
            }
        }

        if let windSpeed = conditions.wind?.speed {
            if windSpeed <= 6 {
                score += 25
            } else if windSpeed <= 12 {
                score += 12
            } else if windSpeed <= 20 {
                score += 4
            } else {
                score -= 10
            }
        }

        if let gust = conditions.windGustMph {
            if gust > 40 {
                score -= 20
            } else if gust > 30 {
                score -= 10
            }
        }

        return score
    }

    private func isScorable(_ conditions: SurfConditions) -> Bool {
        conditions.wave?.heightFeet != nil ||
            conditions.primarySwell?.periodSeconds != nil ||
            conditions.wind?.speed != nil
    }

    private func endPadding(for times: [Date], at index: Int) -> TimeInterval {
        if index > times.startIndex {
            let previous = times[times.index(before: index)]
            let current = times[index]
            let interval = current.timeIntervalSince(previous)
            if interval > 0 {
                return interval
            }
        }

        let nextIndex = times.index(after: index)
        if nextIndex < times.endIndex {
            let interval = times[nextIndex].timeIntervalSince(times[index])
            if interval > 0 {
                return interval
            }
        }

        return 3_600
    }
}
