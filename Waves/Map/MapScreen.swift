import Combine
import MapKit
import SwiftUI
import WavesDataService

struct MapScreen: View {
    @ObservedObject private var locationProvider: AppLocationProvider
    private let service: any SurfDataServing
    private let mapReloadDistanceThresholdMeters: CLLocationDistance = 1_609
    @State private var viewModel: MapViewModel
    @State private var cameraPosition: MapCameraPosition
    @State private var sheetDetent = PresentationDetent.fraction(0.22)
    @State private var loadTask: Task<Void, Never>?
    @State private var shouldRecenterOnUserWhenAvailable = false
    @State private var selectedMapBeachID: String?
    @State private var lastRequestedMapCenter: SurfCoordinate?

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
                switch mapSurfaceState {
                case .loading:
                    loadingSurface
                        .transition(.opacity)
                case .locationUnavailable:
                    loadingSurface
                        .transition(.opacity)
                case .map:
                    map
                        .transition(.opacity)
                    topControls
                        .transition(.opacity)
                }
            }
            .background(WavesColor.chip)
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 0.24), value: mapSurfaceState)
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
                        get: { viewModel.navigationPath.isEmpty && mapSurfaceState == .map },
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

    private var mapSurfaceState: MapSurfaceState {
        MapSurfaceState.resolve(
            phase: viewModel.phase,
            hasSearchCoordinate: locationProvider.searchCoordinate != nil
        )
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
        .onMapCameraChange(frequency: .onEnd) { context in
            loadBeachesForMapCenter(context.region.center)
        }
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

    private var loadingSurface: some View {
        ZStack {
            LinearGradient(
                colors: [
                    WavesColor.ocean2.opacity(0.16),
                    WavesColor.chip,
                    .white
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(spacing: 14) {
                if locationRecoveryMessage == nil {
                    ProgressView()
                        .controlSize(.large)
                        .tint(WavesColor.ocean)
                } else {
                    Image(systemName: "location.slash")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(WavesColor.ocean)
                }

                VStack(spacing: 4) {
                    Text(locationRecoveryMessage == nil ? "Finding your coast" : "Location unavailable")
                        .font(.bricolage(22, weight: .bold))
                        .foregroundStyle(WavesColor.ink)
                    Text(locationRecoveryMessage ?? "Loading nearby surf reports")
                        .font(.hanken(13, weight: .semibold))
                        .foregroundStyle(WavesColor.muted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }

                if locationRecoveryMessage != nil {
                    Button {
                        scheduleLoadNearby(recenterOnSelection: false)
                    } label: {
                        Label("Try again", systemImage: "location.fill")
                            .font(.hanken(14, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(WavesColor.ocean)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.bottom, 34)
        }
    }

    private var locationRecoveryMessage: String? {
        guard locationProvider.searchCoordinate == nil else { return nil }
        if case .failed(let message) = viewModel.phase {
            return message
        }
        return nil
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
        if viewModel.summaries.isEmpty, let userCoordinate = locationProvider.visibleUserCoordinate {
            shouldRecenterOnUserWhenAvailable = false
            recenterOnUser()
            scheduleLoadNearby(near: userCoordinate, recenterOnSelection: false)
            return
        }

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

    private func scheduleLoadNearby(near center: SurfCoordinate? = nil, recenterOnSelection: Bool = true) {
        loadTask?.cancel()
        if let center {
            lastRequestedMapCenter = center
        }
        loadTask = Task {
            if let center {
                await viewModel.loadNearby(near: center)
            } else {
                await viewModel.loadNearby()
            }
            guard !Task.isCancelled else { return }
            if recenterOnSelection {
                recenterOnSelectionIfNeeded()
            }
        }
    }

    private func refreshNearby() async {
        loadTask?.cancel()
        if let center = MapRefreshPolicy.centerForRefresh(lastRequestedMapCenter: lastRequestedMapCenter) {
            await viewModel.loadNearby(near: center)
        } else {
            await viewModel.loadNearby()
        }
        guard !Task.isCancelled else { return }
        if MapRefreshPolicy.shouldRecenterAfterRefresh(lastRequestedMapCenter: lastRequestedMapCenter) {
            recenterOnSelectionIfNeeded()
        }
    }

    private func loadBeachesForMapCenter(_ mapCenter: CLLocationCoordinate2D) {
        let center = SurfCoordinate(latitude: mapCenter.latitude, longitude: mapCenter.longitude)
        guard MapCameraReloadPolicy.shouldReload(
            mapSurfaceState: mapSurfaceState,
            navigationPathIsEmpty: viewModel.navigationPath.isEmpty,
            positionedByUser: cameraPosition.positionedByUser,
            lastRequestedCenter: lastRequestedMapCenter,
            newCenter: center,
            distanceThresholdMeters: mapReloadDistanceThresholdMeters
        ) else { return }

        scheduleLoadNearby(near: center, recenterOnSelection: false)
    }

    private func requestRecenterOnUser() {
        locationProvider.requestOnAppStart()
        if let coordinate = locationProvider.visibleUserCoordinate {
            shouldRecenterOnUserWhenAvailable = false
            recenterOnUser()
            scheduleLoadNearby(near: coordinate, recenterOnSelection: false)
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
        if isPresented {
            content
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    sheet
                        .frame(height: 320)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                        .shadow(color: WavesColor.ink.opacity(0.16), radius: 28, y: -8)
                        .padding(.horizontal, 12)
                }
        } else {
            content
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

enum MapSurfaceState: Equatable {
    case loading
    case locationUnavailable
    case map

    static func resolve(phase: MapViewModel.Phase, hasSearchCoordinate: Bool) -> MapSurfaceState {
        if hasSearchCoordinate {
            return .map
        }

        switch phase {
        case .idle, .locating, .loading:
            return .loading
        case .failed:
            return .locationUnavailable
        case .loaded, .empty:
            return .map
        }
    }
}

enum MapCameraReloadPolicy {
    static func shouldReload(
        mapSurfaceState: MapSurfaceState,
        navigationPathIsEmpty: Bool,
        positionedByUser: Bool,
        lastRequestedCenter: SurfCoordinate?,
        newCenter: SurfCoordinate,
        distanceThresholdMeters: CLLocationDistance
    ) -> Bool {
        guard mapSurfaceState == .map, navigationPathIsEmpty, positionedByUser else {
            return false
        }

        if let lastRequestedCenter,
           lastRequestedCenter.distance(to: newCenter) < distanceThresholdMeters {
            return false
        }

        return true
    }
}

enum MapRefreshPolicy {
    static func centerForRefresh(lastRequestedMapCenter: SurfCoordinate?) -> SurfCoordinate? {
        lastRequestedMapCenter
    }

    static func shouldRecenterAfterRefresh(lastRequestedMapCenter: SurfCoordinate?) -> Bool {
        lastRequestedMapCenter == nil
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

    func distance(to other: SurfCoordinate) -> CLLocationDistance {
        CLLocation(latitude: latitude, longitude: longitude)
            .distance(from: CLLocation(latitude: other.latitude, longitude: other.longitude))
    }
}
