import SwiftUI
import WavesDataService

struct ScoreAnnotation: View {
    let summary: SurfSummary
    var isSelected = false

    var body: some View {
        VStack(spacing: 0) {
            Text("\(summary.score.value)")
                .font(.bricolage(12, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: isSelected ? 34 : 30, height: isSelected ? 34 : 30)
                .background(summary.score.tier.presentationColor)
                .clipShape(Circle())
                .overlay {
                    Circle()
                        .stroke(.white, lineWidth: 2.5)
                }
                .shadow(color: WavesColor.ink.opacity(0.18), radius: 8, y: 4)

            Triangle()
                .fill(summary.score.tier.presentationColor)
                .frame(width: 13, height: 10)
                .offset(y: -2)
        }
        .accessibilityLabel("\(summary.beach.name), score \(summary.score.value)")
    }
}

private struct Triangle: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.closeSubpath()
        }
    }
}
