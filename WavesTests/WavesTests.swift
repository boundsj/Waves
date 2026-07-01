import Testing
import WavesDataService
@testable import Waves

@MainActor
struct WavesTests {
    @Test func contentViewCanBeCreated() {
        _ = ContentView()
    }

    @Test func formattersMatchDesignHandoffExamples() {
        #expect(SurfFormat.distance(1_287.472) == "0.8 mi")
        #expect(SurfFormat.temperatureFahrenheit(fromCelsius: 15) == "59°")
        #expect(SurfFormat.temperatureFahrenheit(68.2) == "68°")
        #expect(SurfFormat.waveRange(WaveHeightRange(minFeet: 3.6, maxFeet: 5.7)) == "4–6 ft")
        #expect(SurfFormat.compass(315) == "NW")
    }

    @Test func optionalFormattersUseEmDashFallbacks() {
        #expect(SurfFormat.distance(nil) == "—")
        #expect(SurfFormat.temperatureFahrenheit(fromCelsius: nil) == "—")
        #expect(SurfFormat.waveRange(nil) == "—")
        #expect(SurfFormat.wind(nil) == "—")
    }

    @Test func weatherAndUvPresentationMatchesHandoffBands() {
        #expect(WeatherPresentation(code: 0).label == "Sunny")
        #expect(WeatherPresentation(code: 2).symbolName == "cloud.sun.fill")
        #expect(WeatherPresentation(code: 45).label == "Fog")
        #expect(WeatherPresentation(code: 80).label == "Rain")
        #expect(WeatherPresentation(code: 95).symbolName == "cloud.bolt.fill")
        #expect(UVPresentation(index: 8.2).label == "Very high")
        #expect(UVPresentation(index: nil).displayText == "UV —")
    }

    @Test func surfScoreTierPresentationUsesServiceTier() {
        #expect(SurfScoreTier.epic.presentationLabel == "Epic")
        #expect(SurfScoreTier.good.presentationLabel == "Good")
        #expect(SurfScoreTier.fair.presentationLabel == "Fair")
        #expect(SurfScoreTier.flat.presentationLabel == "Flat")
    }
}
