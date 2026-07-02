import SwiftUI
import WavesDataService

struct BeachRow: View {
    let summary: SurfSummary
    var isSelected = false

    var body: some View {
        HStack(spacing: 12) {
            scoreBadge

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(summary.beach.name)
                        .font(.hanken(15, weight: .semibold))
                        .foregroundStyle(WavesColor.ink)
                        .lineLimit(1)

                    if isSelected {
                        Circle()
                            .fill(summary.score.tier.presentationColor)
                            .frame(width: 6, height: 6)
                    }
                }

                Text(subtitle)
                    .font(.hanken(12, weight: .medium))
                    .foregroundStyle(WavesColor.muted)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 5) {
                Text(SurfFormat.waveRange(summary.waveHeightRange))
                    .font(.bricolage(15, weight: .bold))
                    .foregroundStyle(WavesColor.ink)
                    .lineLimit(1)

                Text(weather.label)
                    .font(.hanken(12, weight: .semibold))
                    .foregroundStyle(WavesColor.muted)
                    .lineLimit(1)
            }
        }
        .frame(minHeight: 62)
        .contentShape(Rectangle())
        .padding(.horizontal, 4)
        .padding(.vertical, 8)
    }

    private var scoreBadge: some View {
        Text("\(summary.score.value)")
            .font(.bricolage(18, weight: .bold))
            .foregroundStyle(summary.score.tier.presentationColor)
            .frame(width: 48, height: 48)
            .background(summary.score.tier.presentationTint)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var subtitle: String {
        let locality = summary.beach.locality ?? "Nearby"
        return "\(locality) · \(SurfFormat.distance(summary.beach.distanceMeters))"
    }

    private var weather: WeatherPresentation {
        WeatherPresentation(code: summary.current.weatherCode)
    }
}
