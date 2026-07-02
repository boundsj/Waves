import SwiftUI
import WavesDataService

struct NearbySheet: View {
    let phase: MapViewModel.Phase
    let localityName: String
    let summaries: [SurfSummary]
    let onRefresh: () async -> Void
    let onSelect: (SurfSummary) -> Void

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()
                .overlay(WavesColor.chip)

            ScrollView {
                LazyVStack(spacing: 8) {
                    content
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .refreshable {
                await onRefresh()
            }
        }
        .background(.white)
    }

    private var header: some View {
        VStack(spacing: 14) {
            Capsule()
                .fill(WavesColor.sheetHandle)
                .frame(width: 40, height: 5)

            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Nearby beaches")
                        .font(.bricolage(22, weight: .bold))
                        .foregroundStyle(WavesColor.ink)

                    Text(headerSubtitle)
                        .font(.hanken(12, weight: .semibold))
                        .foregroundStyle(WavesColor.muted)
                }

                Spacer(minLength: 12)

                HStack(spacing: 5) {
                    Image(systemName: "mappin")
                        .font(.system(size: 11, weight: .semibold))
                    Text(localityName)
                        .font(.hanken(12, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .foregroundStyle(WavesColor.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(WavesColor.chip)
                .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 14)
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .idle, .locating, .loading:
            skeletonRows
        case .empty:
            emptyState
        case .failed(let message):
            failureState(message)
        case .loaded:
            rows
        }
    }

    private var rows: some View {
        ForEach(summaries, id: \.beach.id) { summary in
            Button {
                onSelect(summary)
            } label: {
                BeachRow(summary: summary)
            }
            .buttonStyle(BeachRowButtonStyle())
        }
    }

    private var skeletonRows: some View {
        ForEach(0..<6, id: \.self) { _ in
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 13)
                    .fill(WavesColor.chip)
                    .frame(width: 48, height: 48)

                VStack(alignment: .leading, spacing: 8) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(WavesColor.chip)
                        .frame(width: 150, height: 13)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(WavesColor.chip)
                        .frame(width: 96, height: 10)
                }

                Spacer()

                RoundedRectangle(cornerRadius: 4)
                    .fill(WavesColor.chip)
                    .frame(width: 52, height: 13)
            }
            .frame(height: 72)
            .redacted(reason: .placeholder)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 9) {
            Image(systemName: "water.waves")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(WavesColor.ocean2)
            Text("No beaches found nearby")
                .font(.hanken(15, weight: .semibold))
                .foregroundStyle(WavesColor.ink)
            Text("Try again closer to the coast.")
                .font(.hanken(13, weight: .medium))
                .foregroundStyle(WavesColor.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
    }

    private func failureState(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Could not load beaches")
                .font(.hanken(15, weight: .semibold))
                .foregroundStyle(WavesColor.ink)
            Text(message)
                .font(.hanken(13, weight: .medium))
                .foregroundStyle(WavesColor.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 24)
    }

    private var headerSubtitle: String {
        switch phase {
        case .idle, .locating:
            "Finding your coast"
        case .loading:
            "Loading \(localityName)"
        case .failed:
            "Needs another try"
        case .empty:
            localityName
        case .loaded:
            SurfFormat.nearbySheetSubtitle(count: summaries.count)
        }
    }
}

private struct BeachRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? WavesColor.chip : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
