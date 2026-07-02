import SwiftUI
import WavesDataService

enum SurfFormat {
    static let fallback = "—"

    static func distance(_ meters: Double?) -> String {
        guard let meters else { return fallback }
        return String(format: "%.1f mi", meters / 1_609.34)
    }

    static func temperatureFahrenheit(fromCelsius celsius: Double?) -> String {
        guard let celsius else { return fallback }
        return "\(Int((celsius * 9 / 5 + 32).rounded()))°"
    }

    static func temperatureFahrenheit(_ fahrenheit: Double?) -> String {
        guard let fahrenheit else { return fallback }
        return "\(Int(fahrenheit.rounded()))°"
    }

    static func waveRange(_ range: WaveHeightRange?) -> String {
        guard let min = range?.minFeet, let max = range?.maxFeet else {
            return fallback
        }
        return "\(Int(min.rounded()))–\(Int(max.rounded())) ft"
    }

    static func wind(_ wind: DirectedSpeed?) -> String {
        guard let speed = wind?.speed else { return fallback }
        let unit = wind?.unit == .kilometersPerHour ? "km/h" : "mph"
        let direction = compass(wind?.directionDegrees)
        return direction.isEmpty
            ? "\(Int(speed.rounded())) \(unit)"
            : "\(Int(speed.rounded())) \(unit) \(direction)"
    }

    static func nearbySheetSubtitle(count: Int) -> String {
        let noun = count == 1 ? "spot" : "spots"
        return "\(count) \(noun) · sorted by distance"
    }

    static func beachRowLocationLine(for summary: SurfSummary) -> String {
        let locality = summary.beach.locality ?? "Nearby"
        return "\(locality) · \(distance(summary.beach.distanceMeters))"
    }

    static func beachRowConditionsLine(for summary: SurfSummary) -> String {
        [
            waveRange(summary.waveHeightRange),
            wind(summary.current.wind),
            temperatureFahrenheit(fromCelsius: summary.current.seaSurfaceTemperatureCelsius),
        ].joined(separator: " · ")
    }

    static func compass(_ degrees: Double?) -> String {
        guard let degrees else { return "" }
        let points = [
            "N", "NNE", "NE", "ENE",
            "E", "ESE", "SE", "SSE",
            "S", "SSW", "SW", "WSW",
            "W", "WNW", "NW", "NNW",
        ]
        let normalized = degrees.truncatingRemainder(dividingBy: 360)
        let positive = normalized < 0 ? normalized + 360 : normalized
        return points[Int((positive / 22.5).rounded()) % points.count]
    }
}

struct WeatherPresentation: Equatable {
    let label: String
    let symbolName: String
    let color: Color

    init(code: Int?) {
        switch code ?? Int.min {
        case 0, 1:
            label = "Sunny"
            symbolName = "sun.max.fill"
            color = WavesColor.sunny
        case 2:
            label = "Partly cloudy"
            symbolName = "cloud.sun.fill"
            color = WavesColor.cloudy
        case 3:
            label = "Overcast"
            symbolName = "cloud.fill"
            color = WavesColor.overcast
        case 45, 48:
            label = "Fog"
            symbolName = "cloud.fog.fill"
            color = WavesColor.overcast
        case 51...67, 80...82:
            label = "Rain"
            symbolName = "cloud.rain.fill"
            color = WavesColor.overcast
        case 71...77, 85...86:
            label = "Snow"
            symbolName = "cloud.snow.fill"
            color = WavesColor.cloudy
        case 95...99:
            label = "Storm"
            symbolName = "cloud.bolt.fill"
            color = WavesColor.overcast
        default:
            label = SurfFormat.fallback
            symbolName = "cloud.fill"
            color = WavesColor.overcast
        }
    }
}

struct UVPresentation: Equatable {
    let valueText: String
    let label: String

    var displayText: String {
        label.isEmpty ? "UV \(valueText)" : "UV \(valueText) · \(label)"
    }

    init(index: Double?) {
        guard let index else {
            valueText = SurfFormat.fallback
            label = ""
            return
        }

        let rounded = Int(index.rounded())
        valueText = "\(rounded)"
        switch rounded {
        case ...2:
            label = "Low"
        case 3...5:
            label = "Moderate"
        case 6...7:
            label = "High"
        case 8...10:
            label = "Very high"
        default:
            label = "Extreme"
        }
    }
}

extension SurfScoreTier {
    var presentationLabel: String {
        switch self {
        case .epic: "Epic"
        case .good: "Good"
        case .fair: "Fair"
        case .flat: "Flat"
        }
    }

    var presentationColor: Color {
        switch self {
        case .epic: WavesColor.tierEpic
        case .good: WavesColor.tierGood
        case .fair: WavesColor.tierFair
        case .flat: WavesColor.tierFlat
        }
    }

    var presentationTint: Color {
        switch self {
        case .epic: WavesColor.tierEpicTint
        case .good: WavesColor.tierGoodTint
        case .fair: WavesColor.tierFairTint
        case .flat: WavesColor.tierFlatTint
        }
    }
}
