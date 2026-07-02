import Combine
import MapKit
import SwiftUI
import WavesDataService

struct MapScreen: View {
    @ObservedObject private var locationProvider: AppLocationProvider
    private let service: any SurfDataServing
    @State private var viewModel: MapViewModel
    @State private var cameraPosition: MapCameraPosition
    @State private var sheetDetent = PresentationDetent.fraction(0.22)
    @State private var loadTask: Task<Void, Never>?
    @State private var shouldRecenterOnUserWhenAvailable = false
    @State private var selectedMapBeachID: String?

    init(
        service: any SurfDataServing = SurfDataService(),
        locationProvider: AppLocationProvider = AppLocationProvider()
    ) {
        let center = locationProvider.currentOrFallbackCoordinate.mapCoordinate
        self.service = service
        _locationProvider = ObservedObject(wrappedValue: locationProvider)
        _viewModel = State(initialValue: MapViewModel(service: service, locationProvider: locationProvider))
        _cameraPosition = State(initialValue: .region(Self.region(center: center)))
    }

    var body: some View {
        NavigationStack(path: Binding(
            get: { viewModel.navigationPath },
            set: { viewModel.navigationPath = $0 }
        )) {
            ZStack(alignment: .top) {
                map
                topControls
            }
            .background(WavesColor.chip)
            .ignoresSafeArea()
            .task {
                scheduleLoadNearby()
            }
            .onReceive(locationProvider.coordinateUpdates.dropFirst()) { _ in
                handleLocationUpdate()
            }
            .onDisappear {
                loadTask?.cancel()
            }
            .modifier(
                NearbySheetPresenter(
                    isPresented: Binding(
                        get: { viewModel.navigationPath.isEmpty },
                        set: { _ in }
                    ),
                    detent: $sheetDetent,
                    sheet: sheet
                )
            )
            .navigationDestination(for: MapViewModel.NavigationRoute.self) { route in
                if let detailSummary = viewModel.detailSummary(for: route) {
                    BeachDetailScreen(summary: detailSummary, service: service)
                }
            }
        }
    }

    private var map: some View {
        Map(position: $cameraPosition, selection: $selectedMapBeachID) {
            ForEach(viewModel.summaries, id: \.beach.id) { summary in
                Annotation("", coordinate: summary.beach.coordinate.mapCoordinate) {
                    ScoreAnnotation(
                        summary: summary,
                        isSelected: viewModel.selected?.beach.id == summary.beach.id
                    )
                    .frame(width: 52, height: 58)
                    .contentShape(Rectangle())
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction {
                        openBeach(summary)
                    }
                }
                .tag(summary.beach.id)
            }

            if let coordinate = locationProvider.visibleUserCoordinate {
                Annotation(locationProvider.visibleUserLocationName, coordinate: coordinate.mapCoordinate) {
                    UserPulseMarker(accessibilityLabel: locationProvider.visibleUserLocationAccessibilityLabel)
                }
            }
        }
        .mapStyle(.standard(elevation: .realistic))
        .onChange(of: selectedMapBeachID) { _, beachID in
            guard let beachID,
                  let summary = viewModel.summaries.first(where: { $0.beach.id == beachID })
            else {
                return
            }
            selectedMapBeachID = nil
            openBeach(summary)
        }
    }

    private var topControls: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(WavesColor.muted)

                Text("Search beaches or towns")
                    .font(.hanken(15, weight: .medium))
                    .foregroundStyle(WavesColor.searchPlaceholder)
                    .lineLimit(1)
            }
            .frame(height: 48)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .glassControlBackground(cornerRadius: 15)

            Button {
                requestRecenterOnUser()
            } label: {
                Image(systemName: "location.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(WavesColor.ocean)
                    .frame(width: 48, height: 48)
                    .glassControlBackground(cornerRadius: 15)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Recenter map")
        }
        .padding(.horizontal, 16)
        .padding(.top, 56)
    }

    private var sheet: some View {
        NearbySheet(
            phase: viewModel.phase,
            localityName: viewModel.localityName,
            summaries: viewModel.summaries,
            onRefresh: refreshNearby
        ) { summary in
            openBeach(summary)
        }
    }

    private func openBeach(_ summary: SurfSummary) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            viewModel.openDetail(for: summary)
            cameraPosition = .region(Self.region(center: summary.beach.coordinate.mapCoordinate))
        }
    }

    private func recenterOnSelectionIfNeeded() {
        if let selected = viewModel.selected {
            cameraPosition = .region(Self.region(center: selected.beach.coordinate.mapCoordinate))
        }
    }

    private func handleLocationUpdate() {
        if shouldRecenterOnUserWhenAvailable, locationProvider.visibleUserCoordinate != nil {
            shouldRecenterOnUserWhenAvailable = false
            scheduleLoadNearby(recenterOnSelection: false)
            recenterOnUser()
            return
        }

        if shouldRecenterOnUserWhenAvailable, locationProvider.searchCoordinate != nil {
            shouldRecenterOnUserWhenAvailable = false
        }
        scheduleLoadNearby()
    }

    private func scheduleLoadNearby(recenterOnSelection: Bool = true) {
        loadTask?.cancel()
        loadTask = Task {
            await viewModel.loadNearby()
            guard !Task.isCancelled else { return }
            if recenterOnSelection {
                recenterOnSelectionIfNeeded()
            }
        }
    }

    private func refreshNearby() async {
        loadTask?.cancel()
        await viewModel.loadNearby()
        guard !Task.isCancelled else { return }
        recenterOnSelectionIfNeeded()
    }

    private func requestRecenterOnUser() {
        locationProvider.requestOnAppStart()
        if recenterOnUser() {
            shouldRecenterOnUserWhenAvailable = false
        } else if locationProvider.searchCoordinate == nil {
            shouldRecenterOnUserWhenAvailable = true
        }
    }

    @discardableResult
    private func recenterOnUser() -> Bool {
        guard let coordinate = locationProvider.visibleUserCoordinate else { return false }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            cameraPosition = .region(Self.region(center: coordinate.mapCoordinate))
        }
        return true
    }

    private static func region(center: CLLocationCoordinate2D) -> MKCoordinateRegion {
        MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: 0.16, longitudeDelta: 0.18)
        )
    }
}

private struct NearbySheetPresenter<Sheet: View>: ViewModifier {
    @Binding var isPresented: Bool
    @Binding var detent: PresentationDetent
    let sheet: Sheet

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .sheet(isPresented: $isPresented) {
                sheet
                    .presentationDetents([.fraction(0.22), .fraction(0.5), .large], selection: $detent)
                    .presentationDragIndicator(.hidden)
                    .presentationCornerRadius(26)
                    .presentationBackgroundInteraction(.enabled(upThrough: .fraction(0.5)))
                    .interactiveDismissDisabled()
            }
        #else
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                sheet
                    .frame(height: 320)
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .shadow(color: WavesColor.ink.opacity(0.16), radius: 28, y: -8)
                    .padding(.horizontal, 12)
            }
        #endif
    }
}

private struct UserPulseMarker: View {
    let accessibilityLabel: String
    @State private var isPulsing = false

    var body: some View {
        ZStack {
            Circle()
                .fill(WavesColor.ocean2.opacity(0.18))
                .frame(width: 42, height: 42)
                .scaleEffect(isPulsing ? 2.4 : 1)
                .opacity(isPulsing ? 0 : 1)
            Circle()
                .fill(WavesColor.ocean2.opacity(0.24))
                .frame(width: 28, height: 28)
            Circle()
                .fill(WavesColor.ocean)
                .frame(width: 14, height: 14)
                .overlay {
                    Circle()
                        .stroke(.white, lineWidth: 3)
                }
        }
        .accessibilityLabel(accessibilityLabel)
        .onAppear {
            isPulsing = true
        }
        .animation(.easeOut(duration: 2.6).repeatForever(autoreverses: false), value: isPulsing)
    }
}

private extension View {
    func glassControlBackground(cornerRadius: CGFloat) -> some View {
        background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.white.opacity(0.82))
        }
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(.white.opacity(0.55), lineWidth: 0.5)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .shadow(color: WavesColor.ink.opacity(0.12), radius: 16, y: 4)
    }
}

private extension SurfCoordinate {
    var mapCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
