import SwiftUI
import Playgrounds
import WavesDataService

@main struct MyApp: App {
    @StateObject private var locationProvider = AppLocationProvider()

    var body: some Scene {
        WindowGroup {
            ContentView(locationProvider: locationProvider)
                .task {
                    locationProvider.requestOnAppStart()
                }
        }
    }
}

struct ContentView: View {
    private static let oceanBeach = BeachSummary(
        id: "manual:ocean-beach-sf",
        name: "Ocean Beach",
        coordinate: SurfCoordinate(latitude: 37.7594, longitude: -122.5107),
        distanceMeters: nil,
        locality: "San Francisco",
        source: .manualCoordinate
    )

    private let service: any SurfDataServing
    @ObservedObject private var locationProvider: AppLocationProvider
    @State private var selectedBeach = Self.oceanBeach
    @State private var beaches: [BeachSummary] = []
    @State private var summaries: [SurfSummary] = []
    @State private var report: SurfReport?
    @State private var status = "Ready"
    @State private var errorMessage: String?
    @State private var isLoading = false

    init(
        service: any SurfDataServing = SurfDataService(),
        locationProvider: AppLocationProvider = AppLocationProvider()
    ) {
        self.service = service
        self._locationProvider = ObservedObject(wrappedValue: locationProvider)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    controls

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.callout)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    }

                    if beaches.isEmpty == false {
                        beachResults
                    }

                    if summaries.isEmpty == false {
                        summaryResults
                    }

                    if let report {
                        reportSection(report)
                    }
                }
                .padding()
                .frame(maxWidth: 720, alignment: .leading)
            }
            .navigationTitle("Surf API")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(selectedBeach.name)
                .font(.title.bold())
            Text("\(coordinateText(selectedBeach.coordinate)) \(selectedBeach.locality ?? "")")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(status)
                .font(.callout)
                .foregroundStyle(isLoading ? .secondary : .primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button {
                Task { await loadNearbyBeaches() }
            } label: {
                Label("Nearby", systemImage: "map")
            }
            .buttonStyle(.borderedProminent)
            .disabled(locationProvider.searchCoordinate == nil)

            Button {
                Task { await loadReport(for: selectedBeach) }
            } label: {
                Label("Report", systemImage: "water.waves")
            }
            .buttonStyle(.bordered)
        }
        .disabled(isLoading)
    }

    private var beachResults: some View {
        section("Nearby Beaches") {
            VStack(spacing: 0) {
                ForEach(beaches) { beach in
                    Button {
                        selectedBeach = beach
                        Task { await loadReport(for: beach) }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(beach.name)
                                    .font(.headline)
                                Text(beach.locality ?? coordinateText(beach.coordinate))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let distance = beach.distanceMeters {
                                Text(distanceText(distance))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)

                    if beach.id != beaches.last?.id {
                        Divider()
                    }
                }
            }
        }
    }

    private var summaryResults: some View {
        section("Today Summary") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                ForEach(summaries, id: \.beach.id) { summary in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(summary.beach.name)
                            .font(.headline)
                            .lineLimit(2)
                        Text(summary.score.tier.rawValue.capitalized)
                            .font(.subheadline.weight(.semibold))
                        metric("Score", "\(summary.score.value)")
                        metric("Wave", rangeText(summary.waveHeightRange))
                        metric("UV", numberText(summary.current.uvIndex))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }

    private func reportSection(_ report: SurfReport) -> some View {
        section("Current Report") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(report.score.tier.rawValue.capitalized)
                        .font(.title3.bold())
                    Spacer()
                    Text("Score \(report.score.value)")
                        .font(.headline)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 12)], spacing: 12) {
                    metric("Wave", feetText(report.current.wave?.heightFeet))
                    metric("Swell", secondsText(report.current.primarySwell?.periodSeconds))
                    metric("Wind", speedText(report.current.wind?.speed))
                    metric("UV", numberText(report.current.uvIndex))
                    metric("Air", temperatureText(report.current.airTemperatureFahrenheit))
                    metric("Tide", feetText(report.tide?.current?.heightFeet))
                }

                if let bestWindow = report.bestWindow {
                    Text("Best window \(timeText(bestWindow.start)) - \(timeText(bestWindow.end))")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                if let tide = report.tide {
                    Text("Tide station \(tide.stationName ?? tide.stationID)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                Text("Providers \(report.attribution.map(\.rawValue).joined(separator: ", "))")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if report.dataWarnings.isEmpty == false {
                    Text("Warnings \(report.dataWarnings.map(\.rawValue).joined(separator: ", "))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func section<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 8))
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.body.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func loadNearbyBeaches() async {
        isLoading = true
        errorMessage = nil
        status = "Searching beaches"
        defer { isLoading = false }

        do {
            guard let center = locationProvider.searchCoordinate else {
                status = "Finding your location"
                locationProvider.requestOnAppStart()
                return
            }

            let found = try await service.nearbyBeaches(
                near: center,
                radiusMeters: 25_000,
                limit: 8
            )
            beaches = found
            summaries = try await service.surfSummaries(for: Array(found.prefix(4)), horizon: .today)
            status = "Loaded \(found.count) beaches"
        } catch {
            errorMessage = error.localizedDescription
            status = "Beach search failed"
        }
    }

    private func loadReport(for beach: BeachSummary) async {
        isLoading = true
        errorMessage = nil
        status = "Loading report"
        defer { isLoading = false }

        do {
            selectedBeach = beach
            report = try await service.surfReport(for: beach, horizon: .today)
            status = "Loaded \(beach.name)"
        } catch {
            errorMessage = error.localizedDescription
            status = "Report failed"
        }
    }

    private func coordinateText(_ coordinate: SurfCoordinate) -> String {
        "\(numberText(coordinate.latitude)), \(numberText(coordinate.longitude))"
    }

    private func distanceText(_ meters: Double) -> String {
        let miles = meters / 1_609.344
        return "\(numberText(miles)) mi"
    }

    private func rangeText(_ range: WaveHeightRange?) -> String {
        guard let range, let min = range.minFeet, let max = range.maxFeet else {
            return "--"
        }
        return "\(numberText(min))-\(numberText(max)) ft"
    }

    private func feetText(_ value: Double?) -> String {
        guard let value else { return "--" }
        return "\(numberText(value)) ft"
    }

    private func secondsText(_ value: Double?) -> String {
        guard let value else { return "--" }
        return "\(numberText(value)) sec"
    }

    private func speedText(_ value: Double?) -> String {
        guard let value else { return "--" }
        return "\(numberText(value)) mph"
    }

    private func temperatureText(_ value: Double?) -> String {
        guard let value else { return "--" }
        return "\(numberText(value)) F"
    }

    private func numberText(_ value: Double?) -> String {
        guard let value else { return "--" }
        return value.formatted(.number.precision(.fractionLength(1)))
    }

    private func timeText(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }
}

private struct PreviewSurfDataService: SurfDataServing {
    private static let beach = BeachSummary(
        id: "preview:ocean-beach",
        name: "Ocean Beach",
        coordinate: SurfCoordinate(latitude: 37.7594, longitude: -122.5107),
        distanceMeters: 700,
        locality: "San Francisco",
        source: .manualCoordinate
    )

    func nearbyBeaches(
        near coordinate: SurfCoordinate,
        radiusMeters: Double,
        limit: Int
    ) async throws -> [BeachSummary] {
        [Self.beach]
    }

    func searchBeaches(
        matching query: String,
        near coordinate: SurfCoordinate?,
        radiusMeters: Double?,
        limit: Int
    ) async throws -> [BeachSummary] {
        [Self.beach]
    }

    func surfSummaries(
        for beaches: [BeachSummary],
        horizon: SurfForecastHorizon
    ) async throws -> [SurfSummary] {
        beaches.map { beach in
            SurfSummary(
                beach: beach,
                fetchedAt: .now,
                current: Self.conditions,
                waveHeightRange: WaveHeightRange(minFeet: 3.2, maxFeet: 5.1),
                score: SurfScore(value: 66, tier: .good, confidence: .low),
                attribution: [.openMeteo],
                dataWarnings: [.lowConfidenceSurfScore]
            )
        }
    }

    func surfReport(
        for beach: BeachSummary,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport {
        try await report(for: beach)
    }

    func surfReport(
        at coordinate: SurfCoordinate,
        named displayName: String?,
        horizon: SurfForecastHorizon
    ) async throws -> SurfReport {
        let beach = BeachSummary(
            id: "preview:manual",
            name: displayName ?? "Manual Spot",
            coordinate: coordinate,
            distanceMeters: nil,
            locality: nil,
            source: .manualCoordinate
        )
        return try await report(for: beach)
    }

    private func report(for beach: BeachSummary) async throws -> SurfReport {
        SurfReport(
            location: SurfReportLocation(name: beach.name, coordinate: beach.coordinate),
            fetchedAt: .now,
            current: Self.conditions,
            hourly: [Self.conditions],
            score: SurfScore(value: 66, tier: .good, confidence: .low),
            bestWindow: SurfBestWindow(start: .now, end: .now.addingTimeInterval(7_200)),
            tide: TideReport(
                stationID: "9414290",
                stationName: "San Francisco",
                events: [],
                readings: [],
                current: CurrentTide(time: .now, heightFeet: 3.8, trend: .rising)
            ),
            attribution: [.openMeteo, .noaaCoops],
            dataWarnings: [.lowConfidenceSurfScore]
        )
    }

    private static var conditions: SurfConditions {
        SurfConditions(
            time: .now,
            wave: WaveComponent(heightFeet: 4.1, directionDegrees: 285, periodSeconds: 10),
            primarySwell: WaveComponent(heightFeet: 4.1, directionDegrees: 295, periodSeconds: 11),
            windWave: nil,
            seaSurfaceTemperatureCelsius: 15.2,
            oceanCurrent: nil,
            wind: DirectedSpeed(speed: 7, unit: .milesPerHour, directionDegrees: 280),
            windGustMph: 11,
            airTemperatureFahrenheit: 64,
            apparentTemperatureFahrenheit: 63,
            precipitationProbability: 10,
            cloudCover: 30,
            visibilityMeters: 20_000,
            uvIndex: 6.1,
            weatherCode: 1
        )
    }
}

#Preview {
    ContentView(service: PreviewSurfDataService())
}

#Playground {
    _ = 1 + 2
}
