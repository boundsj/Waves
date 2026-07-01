import Foundation
import Testing
@testable import WavesDataService

struct SurfModelTests {
    @Test func beachSummaryHasStableID() {
        let beach = BeachSummary(
            id: "mapkit:abc",
            name: "Cowell Beach",
            coordinate: SurfCoordinate(latitude: 36.9614, longitude: -122.0255),
            distanceMeters: 1200,
            locality: "Santa Cruz",
            source: .mapKit
        )

        #expect(beach.id == "mapkit:abc")
        #expect(beach.coordinate.latitude == 36.9614)
        #expect(beach.source == .mapKit)
    }

    @Test func reportCarriesAttributionAndWarnings() {
        let score = SurfScore(value: 78, tier: .good, confidence: .low)
        let report = SurfReport(
            location: SurfReportLocation(
                name: "Cowell Beach",
                coordinate: SurfCoordinate(latitude: 36.9614, longitude: -122.0255)
            ),
            fetchedAt: Date(timeIntervalSince1970: 1_788_200_000),
            current: SurfConditions.empty(at: Date(timeIntervalSince1970: 1_788_200_000)),
            hourly: [],
            score: score,
            bestWindow: nil,
            tide: nil,
            attribution: [.openMeteo],
            dataWarnings: [.tideUnavailable, .lowConfidenceSurfScore]
        )

        #expect(report.score == score)
        #expect(report.attribution == [.openMeteo])
        #expect(report.dataWarnings.contains(.lowConfidenceSurfScore))
    }

    @Test func summaryCarriesBeachScoreAndUVContext() {
        let summary = SurfSummary(
            beach: BeachSummary(
                id: "mapkit:abc",
                name: "Cowell Beach",
                coordinate: SurfCoordinate(latitude: 36.9614, longitude: -122.0255),
                distanceMeters: 1200,
                locality: "Santa Cruz",
                source: .mapKit
            ),
            fetchedAt: Date(timeIntervalSince1970: 1_788_200_000),
            current: SurfConditions.empty(at: Date(timeIntervalSince1970: 1_788_200_000)),
            waveHeightRange: WaveHeightRange(minFeet: 3, maxFeet: 5),
            score: SurfScore(value: 72, tier: .good, confidence: .low),
            attribution: [.openMeteo],
            dataWarnings: [.lowConfidenceSurfScore]
        )

        #expect(summary.score.value == 72)
        #expect(summary.waveHeightRange?.maxFeet == 5)
    }
}
