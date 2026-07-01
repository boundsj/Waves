import Foundation
import Testing
@testable import WavesDataService

struct SurfScoreProviderTests {
    @Test func tierThresholdsMatchPrototype() {
        let provider = SurfScoreProvider()

        #expect(provider.tier(for: 80) == .epic)
        #expect(provider.tier(for: 65) == .good)
        #expect(provider.tier(for: 45) == .fair)
        #expect(provider.tier(for: 44) == .flat)
    }

    @Test func scoreUsesSurfInputsWithLowConfidence() {
        let provider = SurfScoreProvider()
        let score = provider.score(
            conditions: scoredCondition(
                at: Date(timeIntervalSince1970: 1_788_200_000),
                waveHeight: 4,
                swellPeriod: 14,
                windSpeed: 4
            )
        )

        #expect(score.value >= 80)
        #expect(score.tier == .epic)
        #expect(score.confidence == .low)
    }

    @Test func bestWindowUsesBestContiguousSpan() {
        let provider = SurfScoreProvider()
        let base = Date(timeIntervalSince1970: 1_788_200_000)
        let window = provider.bestWindow(from: [
            scoredCondition(at: base, waveHeight: 0.5, swellPeriod: 5, windSpeed: 20),
            scoredCondition(at: base.addingTimeInterval(3_600), waveHeight: 4, swellPeriod: 14, windSpeed: 4),
            scoredCondition(at: base.addingTimeInterval(7_200), waveHeight: 4.5, swellPeriod: 11, windSpeed: 7),
            scoredCondition(at: base.addingTimeInterval(10_800), waveHeight: 1, swellPeriod: 5, windSpeed: 20),
        ])

        #expect(window?.start == base.addingTimeInterval(3_600))
        #expect(window?.end == base.addingTimeInterval(10_800))
    }

    private func scoredCondition(
        at time: Date,
        waveHeight: Double?,
        swellPeriod: Double?,
        windSpeed: Double?
    ) -> SurfConditions {
        SurfConditions(
            time: time,
            wave: WaveComponent(heightFeet: waveHeight, directionDegrees: nil, periodSeconds: nil),
            primarySwell: WaveComponent(heightFeet: waveHeight, directionDegrees: nil, periodSeconds: swellPeriod),
            windWave: nil,
            seaSurfaceTemperatureCelsius: nil,
            oceanCurrent: nil,
            wind: DirectedSpeed(speed: windSpeed, unit: .milesPerHour, directionDegrees: nil),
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
