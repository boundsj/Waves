import SwiftUI
import WavesDataService

struct BeachDetailScreen: View {
    @State private var viewModel: BeachDetailViewModel

    init(summary: SurfSummary, service: any SurfDataServing = SurfDataService()) {
        _viewModel = State(initialValue: BeachDetailViewModel(summary: summary, service: service))
    }

    var body: some View {
        ZStack(alignment: .top) {
            WavesColor.chip.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 13) {
                    heroHeader

                    if let report = viewModel.report {
                        loadedContent(report)
                    } else if case let .failed(message) = viewModel.phase {
                        DetailCard {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Unable to load surf report")
                                    .font(.bricolage(18, weight: .bold))
                                    .foregroundStyle(WavesColor.ink)
                                Text(message)
                                    .font(.hanken(14, weight: .medium))
                                    .foregroundStyle(WavesColor.muted)
                            }
                        }
                    } else {
                        DetailSkeleton()
                    }
                }
                .padding(.bottom, 44)
            }
            .ignoresSafeArea(edges: .top)
        }
        #if os(iOS)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Visibility.hidden, for: ToolbarPlacement.navigationBar)
        .toolbarColorScheme(ColorScheme.dark, for: ToolbarPlacement.navigationBar)
        #else
        .navigationTitle(viewModel.summary.beach.name)
        #endif
        .task {
            await viewModel.load()
        }
    }

    private var heroHeader: some View {
        let summary = viewModel.summary
        let current = viewModel.report?.current ?? summary.current
        let score = viewModel.report?.score ?? summary.score
        let weather = WeatherPresentation(code: current.weatherCode)
        let uv = UVPresentation(index: current.uvIndex)

        return ZStack {
            LinearGradient(
                colors: [Color(hex: 0x0D5578), Color(hex: 0x0B3B52), Color(hex: 0x0A2D40)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(WavesColor.sunny.opacity(0.24))
                .blur(radius: 34)
                .frame(width: 190, height: 190)
                .offset(x: 132, y: -108)

            WaveBand(color: Color(hex: 0x1A6D95).opacity(0.72), verticalOffset: 42)
            WaveBand(color: Color(hex: 0x2586B0).opacity(0.82), verticalOffset: 76)

            VStack {
                HStack {
                    Spacer()
                    GlassCircleButton(systemName: "heart") {}
                }
                .padding(.horizontal, 16)
                .padding(.top, 56)

                Spacer()

                HStack(alignment: .bottom, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 7) {
                            HeroChip {
                                Circle()
                                    .fill(weather.color)
                                    .frame(width: 7, height: 7)
                                Text(weather.label)
                            }
                            HeroChip {
                                Text(uv.displayText)
                            }
                        }

                        Text(summary.beach.name)
                            .font(.bricolage(30, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)

                        if let metadata = heroMetadata(for: summary) {
                            Text(metadata)
                                .font(.hanken(14.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.82))
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 8)

                    ScoreRing(score: score)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 22)
            }
        }
        .frame(height: 342)
    }

    private func heroMetadata(for summary: SurfSummary) -> String? {
        guard let locality = summary.beach.locality else { return nil }
        return "\(locality) · \(SurfFormat.distance(summary.beach.distanceMeters)) away"
    }

    @ViewBuilder
    private func loadedContent(_ report: SurfReport) -> some View {
        VStack(spacing: 13) {
            BlurbCard(score: report.score)
            StatTileRow(report: report)
            SurfRatingCard(report: report)
            TideCard(tide: report.tide)
            WaveForecastCard(hourly: report.hourly)
            AttributionFooter(attribution: report.attribution)
        }
        .padding(.horizontal, 16)
    }
}

private struct DetailCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: WavesColor.ink.opacity(0.05), radius: 3, y: 1)
            .padding(.horizontal, 16)
    }
}

private struct BlurbCard: View {
    let score: SurfScore

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(score.tier.presentationColor)
                .frame(width: 10, height: 10)
            Text(blurb)
                .font(.hanken(14.5, weight: .medium))
                .foregroundStyle(WavesColor.ink2)
                .lineSpacing(2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: WavesColor.ink.opacity(0.05), radius: 3, y: 1)
    }

    private var blurb: String {
        switch score.tier {
        case .epic:
            "Firing — clean, powerful sets. Get out there."
        case .good:
            "Fun, punchy lines with enough shape for a good session."
        case .fair:
            "Rideable but a touch inconsistent. Worth a look."
        case .flat:
            "Calm and gentle - better for a beach walk than a surf."
        }
    }
}

private struct StatTileRow: View {
    let report: SurfReport

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: 4), spacing: 9) {
            StatTile(systemName: "water.waves", value: SurfFormat.waveRange(report.waveHeightRange), label: "Wave")
            StatTile(systemName: "wind", value: windSpeed, label: windLabel)
            StatTile(systemName: "drop", value: SurfFormat.temperatureFahrenheit(fromCelsius: report.current.seaSurfaceTemperatureCelsius), label: "Water")
            StatTile(systemName: "thermometer.medium", value: SurfFormat.temperatureFahrenheit(report.current.airTemperatureFahrenheit), label: "Air")
        }
    }

    private var windSpeed: String {
        guard let speed = report.current.wind?.speed else { return SurfFormat.fallback }
        return "\(Int(speed.rounded())) mph"
    }

    private var windLabel: String {
        let direction = SurfFormat.compass(report.current.wind?.directionDegrees)
        return direction.isEmpty ? "Wind" : "Wind \(direction)"
    }
}

private struct StatTile: View {
    let systemName: String
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 7) {
            Image(systemName: systemName)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(WavesColor.ocean)
                .frame(height: 24)
            Text(value)
                .font(.bricolage(16, weight: .bold))
                .foregroundStyle(WavesColor.ink)
                .minimumScaleFactor(0.72)
                .lineLimit(1)
            Text(label)
                .font(.hanken(11, weight: .semibold))
                .foregroundStyle(WavesColor.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 100)
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: WavesColor.ink.opacity(0.05), radius: 3, y: 1)
    }
}

private struct SurfRatingCard: View {
    let report: SurfReport

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("SURF RATING")
                    .font(.hanken(13, weight: .bold))
                    .foregroundStyle(WavesColor.muted)
                Spacer()
                Text("\(report.score.tier.presentationLabel) · \(report.score.value)/100")
                    .font(.bricolage(16, weight: .bold))
                    .foregroundStyle(report.score.tier.presentationColor)
                    .monospacedDigit()
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(WavesColor.chip)
                    Capsule()
                        .fill(report.score.tier.presentationColor)
                        .frame(width: proxy.size.width * CGFloat(report.score.value) / 100)
                }
            }
            .frame(height: 9)

            HStack(spacing: 24) {
                RatingFooterItem(title: "Primary swell", value: primarySwell)
                Rectangle()
                    .fill(WavesColor.chip)
                    .frame(width: 1, height: 42)
                RatingFooterItem(title: "Best window", value: bestWindow)
            }
            .padding(.top, 4)
        }
        .padding(16)
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: WavesColor.ink.opacity(0.05), radius: 3, y: 1)
    }

    private var primarySwell: String {
        guard let swell = report.current.primarySwell else { return SurfFormat.fallback }
        let direction = SurfFormat.compass(swell.directionDegrees)
        let period = swell.periodSeconds.map { "\(Int($0.rounded()))s" } ?? SurfFormat.fallback
        return direction.isEmpty ? period : "\(direction) · \(period)"
    }

    private var bestWindow: String {
        guard let window = report.bestWindow else { return SurfFormat.fallback }
        return TimeFormat.bestWindow(window)
    }
}

private struct RatingFooterItem: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.hanken(12, weight: .semibold))
                .foregroundStyle(WavesColor.muted)
            Text(value)
                .font(.bricolage(16, weight: .bold))
                .foregroundStyle(WavesColor.ink)
                .lineLimit(1)
        }
    }
}

private struct TideCard: View {
    let tide: TideReport?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("TIDE")
                    .font(.hanken(13, weight: .bold))
                    .foregroundStyle(WavesColor.muted)
                Spacer()
                Text(title)
                    .font(.bricolage(16, weight: .bold))
                    .foregroundStyle(WavesColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            if let tide, tide.readings.isEmpty == false {
                TideCurveView(tide: tide)
                    .frame(height: 118)
            } else {
                Text("No nearby tide station")
                    .font(.hanken(14, weight: .semibold))
                    .foregroundStyle(WavesColor.muted)
                    .frame(maxWidth: .infinity, minHeight: 92, alignment: .center)
                    .background(WavesColor.chip.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(16)
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: WavesColor.ink.opacity(0.05), radius: 3, y: 1)
    }

    private var title: String {
        guard let current = tide?.current else { return "No nearby station" }
        return "\(current.trend.presentationLabel) · \(String(format: "%.1f", current.heightFeet)) ft now"
    }
}

private struct TideCurveView: View {
    let tide: TideReport
    private let eventLabelWidth: CGFloat = 64

    var body: some View {
        GeometryReader { proxy in
            let points = normalizedPoints(in: proxy.size)

            ZStack(alignment: .topLeading) {
                Path { path in
                    path.move(to: CGPoint(x: 8, y: proxy.size.height - 24))
                    path.addLine(to: CGPoint(x: proxy.size.width - 8, y: proxy.size.height - 24))
                }
                .stroke(WavesColor.chip, lineWidth: 1.5)

                if let first = points.first, let last = points.last {
                    Path { path in
                        path.move(to: first)
                        for point in points.dropFirst() {
                            path.addLine(to: point)
                        }
                        path.addLine(to: CGPoint(x: last.x, y: proxy.size.height - 24))
                        path.addLine(to: CGPoint(x: first.x, y: proxy.size.height - 24))
                        path.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x8FD0E6).opacity(0.55), Color(hex: 0x8FD0E6).opacity(0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    Path { path in
                        path.move(to: first)
                        for point in points.dropFirst() {
                            path.addLine(to: point)
                        }
                    }
                    .stroke(WavesColor.ocean2, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                }

                if let currentPoint = currentPoint(in: proxy.size) {
                    Path { path in
                        path.move(to: CGPoint(x: currentPoint.x, y: currentPoint.y))
                        path.addLine(to: CGPoint(x: currentPoint.x, y: proxy.size.height - 24))
                    }
                    .stroke(WavesColor.ink.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                    Circle()
                        .fill(WavesColor.ink)
                        .overlay(Circle().stroke(.white, lineWidth: 2.5))
                        .frame(width: 10, height: 10)
                        .position(currentPoint)
                }

                ForEach(tide.events.prefix(4), id: \.time) { event in
                    let isNext = event.time == nextEvent?.time
                    Text("\(event.kind.abbreviation) \(TimeFormat.tideTime.string(from: event.time))")
                        .font(.hanken(11, weight: isNext ? .bold : .semibold))
                        .foregroundStyle(isNext ? WavesColor.ocean2 : WavesColor.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(width: eventLabelWidth)
                        .position(
                            x: labelXPosition(for: event.time, in: proxy.size),
                            y: proxy.size.height - 8
                        )
                }
            }
        }
    }

    private var nextEvent: TideEvent? {
        let now = tide.current?.time ?? Date()
        return tide.events
            .filter { $0.time > now }
            .min { $0.time < $1.time }
    }

    private var heightRange: (min: Double, span: Double) {
        let readings = tide.readings
        let minHeight = readings.map(\.heightFeet).min() ?? 0
        let maxHeight = readings.map(\.heightFeet).max() ?? 1
        return (minHeight, max(maxHeight - minHeight, 0.1))
    }

    private func normalizedPoints(in size: CGSize) -> [CGPoint] {
        let readings = tide.readings
        return readings.map { reading in
            CGPoint(
                x: xPosition(for: reading.time, in: size),
                y: yPosition(for: reading.heightFeet, in: size)
            )
        }
    }

    private func currentPoint(in size: CGSize) -> CGPoint? {
        guard let current = tide.current,
              let first = tide.readings.first?.time,
              let last = tide.readings.last?.time,
              current.time >= first,
              current.time <= last
        else {
            return nil
        }

        return CGPoint(
            x: xPosition(for: current.time, in: size),
            y: yPosition(for: current.heightFeet, in: size)
        )
    }

    private func xPosition(for time: Date, in size: CGSize) -> CGFloat {
        guard let first = tide.readings.first?.time, let last = tide.readings.last?.time else { return 8 }
        let timeSpan = max(last.timeIntervalSince(first), 1)
        let progress = min(max(time.timeIntervalSince(first) / timeSpan, 0), 1)
        return 8 + progress * max(size.width - 16, 1)
    }

    private func labelXPosition(for time: Date, in size: CGSize) -> CGFloat {
        min(max(xPosition(for: time, in: size), eventLabelWidth / 2), max(size.width - eventLabelWidth / 2, eventLabelWidth / 2))
    }

    private func yPosition(for heightFeet: Double, in size: CGSize) -> CGFloat {
        let range = heightRange
        let yRatio = min(max((heightFeet - range.min) / range.span, 0), 1)
        return 14 + (1 - yRatio) * max(size.height - 46, 1)
    }
}

private struct WaveForecastCard: View {
    let hourly: [SurfConditions]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("WAVE FORECAST · TODAY")
                .font(.hanken(13, weight: .bold))
                .foregroundStyle(WavesColor.muted)

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(sampledHours, id: \.time) { condition in
                    ForecastBar(condition: condition, maxHeight: maxWaveHeight)
                }
            }
            .frame(height: 104)
        }
        .padding(16)
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: WavesColor.ink.opacity(0.05), radius: 3, y: 1)
    }

    private var sampledHours: [SurfConditions] {
        guard hourly.count > 6 else { return hourly }
        let targetHours = [6, 9, 12, 15, 18, 21]
        var usedTimes = Set<Date>()

        let samples = targetHours.compactMap { targetHour -> SurfConditions? in
            guard let condition = hourly.min(by: {
                hourDistance(from: $0.time, to: targetHour) < hourDistance(from: $1.time, to: targetHour)
            }) else { return nil }
            guard usedTimes.insert(condition.time).inserted else { return nil }
            return condition
        }

        return samples.count >= 3
            ? samples
            : stride(from: 0, to: hourly.count, by: max(hourly.count / 6, 1)).prefix(6).map { hourly[$0] }
    }

    private var maxWaveHeight: Double {
        max(sampledHours.compactMap(\.wave?.heightFeet).max() ?? 1, 7)
    }

    private func hourDistance(from date: Date, to targetHour: Int) -> Int {
        abs(Calendar.current.component(.hour, from: date) - targetHour)
    }
}

private struct ForecastBar: View {
    let condition: SurfConditions
    let maxHeight: Double

    var body: some View {
        let height = condition.wave?.heightFeet ?? 0

        VStack(spacing: 5) {
            Text("\(Int(height.rounded()))′")
                .font(.bricolage(12, weight: .bold))
                .foregroundStyle(WavesColor.ink)
                .monospacedDigit()
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x4FB4D6), Color(hex: 0x0B4F6C)], startPoint: .top, endPoint: .bottom))
                .frame(width: 20, height: max(6, CGFloat(height / maxHeight) * 66))
            Text(TimeFormat.forecastTime.string(from: condition.time))
                .font(.hanken(11, weight: .medium))
                .foregroundStyle(WavesColor.muted)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct AttributionFooter: View {
    let attribution: [DataAttribution]

    var body: some View {
        Text("Data from \(attribution.map(\.presentationLabel).joined(separator: " · "))")
            .font(.hanken(11, weight: .medium))
            .foregroundStyle(WavesColor.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 2)
    }
}

private struct DetailSkeleton: View {
    var body: some View {
        VStack(spacing: 13) {
            ForEach(0..<4, id: \.self) { index in
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(.white.opacity(index == 0 ? 1 : 0.82))
                    .frame(height: index == 0 ? 56 : 132)
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(WavesColor.chip)
                            .frame(width: index == 0 ? 230 : 180, height: 10)
                            .padding(16)
                    }
                    .shadow(color: WavesColor.ink.opacity(0.05), radius: 3, y: 1)
            }
        }
        .padding(.horizontal, 16)
    }
}

enum ScoreRingLayout {
    static let controlDiameter: CGFloat = 96
    static let ringDiameter: CGFloat = 96
    static let strokeWidth: CGFloat = 9
    static let contentDiameter: CGFloat = 66
    static let scoreFontSize: CGFloat = 30
    static let tierFontSize: CGFloat = 10.5
    static let textSpacing: CGFloat = -3
    static let estimatedTextStackHeight: CGFloat = scoreFontSize + tierFontSize + textSpacing
}

private struct ScoreRing: View {
    let score: SurfScore

    var body: some View {
        ZStack {
            Circle()
                .stroke(.white.opacity(0.22), lineWidth: ScoreRingLayout.strokeWidth)
            Circle()
                .trim(from: 0, to: CGFloat(score.value) / 100)
                .stroke(
                    score.tier.presentationColor,
                    style: StrokeStyle(lineWidth: ScoreRingLayout.strokeWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            VStack(spacing: ScoreRingLayout.textSpacing) {
                Text("\(score.value)")
                    .font(.bricolage(ScoreRingLayout.scoreFontSize, weight: .bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Text(score.tier.presentationLabel.uppercased())
                    .font(.hanken(ScoreRingLayout.tierFontSize, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .foregroundStyle(.white)
            .frame(width: ScoreRingLayout.contentDiameter, height: ScoreRingLayout.contentDiameter)
        }
        .frame(width: ScoreRingLayout.ringDiameter, height: ScoreRingLayout.ringDiameter)
        .frame(width: ScoreRingLayout.controlDiameter, height: ScoreRingLayout.controlDiameter)
    }
}

private struct GlassCircleButton: View {
    let systemName: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(.white.opacity(0.18))
                .clipShape(Circle())
                .overlay(Circle().stroke(.white.opacity(0.3), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
    }
}

private struct HeroChip<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 5) {
            content
        }
        .font(.hanken(11.5, weight: .semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(.white.opacity(0.16))
        .clipShape(Capsule())
    }
}

private struct WaveBand: View {
    let color: Color
    let verticalOffset: CGFloat

    var body: some View {
        GeometryReader { proxy in
            Path { path in
                let height = proxy.size.height
                let width = proxy.size.width
                let y = height - verticalOffset
                path.move(to: CGPoint(x: 0, y: y))
                path.addCurve(
                    to: CGPoint(x: width, y: y + 6),
                    control1: CGPoint(x: width * 0.28, y: y - 34),
                    control2: CGPoint(x: width * 0.58, y: y + 30)
                )
                path.addLine(to: CGPoint(x: width, y: height))
                path.addLine(to: CGPoint(x: 0, y: height))
                path.closeSubpath()
            }
            .fill(color)
        }
        .allowsHitTesting(false)
    }
}

private enum TimeFormat {
    static let shortTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "ha"
        formatter.amSymbol = "a"
        formatter.pmSymbol = "p"
        return formatter
    }()

    static let tideTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "h:mma"
        formatter.amSymbol = "a"
        formatter.pmSymbol = "p"
        return formatter
    }()

    static let forecastTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "ha"
        formatter.amSymbol = "a"
        formatter.pmSymbol = "p"
        return formatter
    }()

    static func bestWindow(_ window: SurfBestWindow) -> String {
        let calendar = Calendar.current
        let startHour = calendar.component(.hour, from: window.start)
        let endHour = calendar.component(.hour, from: window.end)
        let startPeriod = startHour < 12 ? "AM" : "PM"
        let endPeriod = endHour < 12 ? "AM" : "PM"
        let start = displayHour(startHour)
        let end = displayHour(endHour)

        if startPeriod == endPeriod {
            return "\(start)–\(end) \(endPeriod)"
        }
        return "\(start) \(startPeriod)–\(end) \(endPeriod)"
    }

    private static func displayHour(_ hour: Int) -> Int {
        let display = hour % 12
        return display == 0 ? 12 : display
    }
}

private extension SurfReport {
    var waveHeightRange: WaveHeightRange? {
        let heights = hourly.compactMap(\.wave?.heightFeet)
        guard let min = heights.min(), let max = heights.max() else {
            return nil
        }
        return WaveHeightRange(minFeet: min, maxFeet: max)
    }
}

private extension TideTrend {
    var presentationLabel: String {
        switch self {
        case .rising: "Rising"
        case .falling: "Falling"
        case .steady: "Steady"
        }
    }
}

private extension TideEventKind {
    var abbreviation: String {
        switch self {
        case .high: "H"
        case .low: "L"
        }
    }
}

private extension DataAttribution {
    var presentationLabel: String {
        switch self {
        case .openMeteo: "Open-Meteo"
        case .noaaCoops: "NOAA CO-OPS"
        case .mapKit: "Apple Maps"
        }
    }
}
