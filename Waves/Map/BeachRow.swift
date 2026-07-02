import SwiftUI
import WavesDataService

struct BeachRow: View {
    let summary: SurfSummary
    var isSelected = false

    var body: some View {
        HStack(spacing: 12) {
            scoreBadge

            VStack(alignment: .leading, spacing: 4) {
                Text(summary.beach.name)
                    .font(.hanken(16, weight: .semibold))
                    .foregroundStyle(WavesColor.ink)
                    .lineLimit(1)

                Text(SurfFormat.beachRowLocationLine(for: summary))
                    .font(.hanken(13, weight: .medium))
                    .foregroundStyle(WavesColor.muted)
                    .lineLimit(1)

                Text(SurfFormat.beachRowConditionsLine(for: summary))
                    .font(.hanken(12.5, weight: .medium))
                    .foregroundStyle(WavesColor.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                Circle()
                    .fill(weather.color)
                    .frame(width: 8, height: 8)

                Text(SurfFormat.temperatureFahrenheit(summary.current.airTemperatureFahrenheit))
                    .font(.hanken(14, weight: .semibold))
                    .foregroundStyle(WavesColor.ink)
                    .lineLimit(1)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(hex: 0xC3D1D6))
            }
        }
        .frame(minHeight: 72)
        .padding(.horizontal, 8)
        .padding(.vertical, 12)
        .background(isSelected ? WavesColor.chip : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var scoreBadge: some View {
        VStack(spacing: 1) {
            Text("\(summary.score.value)")
                .font(.bricolage(18, weight: .bold))
                .monospacedDigit()

            Text(summary.score.tier.presentationLabel.uppercased())
                .font(.hanken(9.5, weight: .bold))
        }
        .foregroundStyle(summary.score.tier.presentationColor)
        .frame(width: 48, height: 48)
        .background(summary.score.tier.presentationTint)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var weather: WeatherPresentation {
        WeatherPresentation(code: summary.current.weatherCode)
    }
}
