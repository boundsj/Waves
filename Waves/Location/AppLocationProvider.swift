import Combine
import CoreLocation
import Foundation
import WavesDataService

@MainActor
protocol SurfLocationProviding: AnyObject {
    var searchCoordinate: SurfCoordinate? { get }
    var coordinateUpdates: AnyPublisher<SurfCoordinate?, Never> { get }

    func requestOnAppStart()
}

@MainActor
final class AppLocationProvider: NSObject, ObservableObject, SurfLocationProviding {
    enum Mode {
        case live
        case fixed
    }

    static let santaCruzFallback = SurfCoordinate(latitude: 36.9741, longitude: -122.0308)

    static var previewSantaCruz: AppLocationProvider {
        let provider = AppLocationProvider()
        provider.coordinate = santaCruzFallback
        return provider
    }

    static var fixedSantaCruz: AppLocationProvider {
        let provider = AppLocationProvider(mode: .fixed)
        provider.coordinate = santaCruzFallback
        return provider
    }

    static var unavailablePreview: AppLocationProvider {
        let provider = AppLocationProvider()
        provider.isUsingFallback = true
        provider.coordinate = santaCruzFallback
        return provider
    }

    @Published private(set) var coordinate: SurfCoordinate?
    @Published private(set) var authorizationStatus: CLAuthorizationStatus

    private let manager: CLLocationManager
    private let fallback: SurfCoordinate
    private let mode: Mode
    private var isUsingFallback = false

    var currentOrFallbackCoordinate: SurfCoordinate {
        coordinate ?? fallback
    }

    var searchCoordinate: SurfCoordinate? {
        coordinate ?? (isUsingFallback ? fallback : nil)
    }

    var visibleUserCoordinate: SurfCoordinate? {
        mode == .fixed || !isUsingFallback ? coordinate : nil
    }

    var visibleUserLocationName: String {
        mode == .fixed ? "Simulated location" : "You"
    }

    var visibleUserLocationAccessibilityLabel: String {
        mode == .fixed ? "Simulated location" : "Your location"
    }

    var coordinateUpdates: AnyPublisher<SurfCoordinate?, Never> {
        $coordinate.eraseToAnyPublisher()
    }

    init(
        manager: CLLocationManager = CLLocationManager(),
        fallback: SurfCoordinate = AppLocationProvider.santaCruzFallback,
        mode: Mode = .live
    ) {
        self.manager = manager
        self.fallback = fallback
        self.mode = mode
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func requestOnAppStart() {
        guard mode == .live else {
            isUsingFallback = true
            coordinate = fallback
            return
        }

        switch authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
        case .denied, .restricted:
            isUsingFallback = true
            coordinate = fallback
        @unknown default:
            isUsingFallback = true
            coordinate = fallback
        }
    }
}

extension AppLocationProvider: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            guard mode == .live else { return }
            authorizationStatus = status
            requestOnAppStart()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        let coordinate = SurfCoordinate(
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude
        )
        Task { @MainActor in
            guard mode == .live else { return }
            isUsingFallback = false
            self.coordinate = coordinate
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            guard mode == .live else { return }
            switch authorizationStatus {
            case .denied, .restricted:
                isUsingFallback = true
                coordinate = fallback
            default:
                if isUsingFallback {
                    coordinate = nil
                }
                isUsingFallback = false
            }
        }
    }
}
