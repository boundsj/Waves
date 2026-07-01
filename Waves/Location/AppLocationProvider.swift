import Combine
import CoreLocation
import Foundation
import WavesDataService

@MainActor
final class AppLocationProvider: NSObject, ObservableObject {
    static let santaCruzFallback = SurfCoordinate(latitude: 36.9741, longitude: -122.0308)

    @Published private(set) var coordinate: SurfCoordinate?
    @Published private(set) var authorizationStatus: CLAuthorizationStatus

    private let manager: CLLocationManager
    private let fallback: SurfCoordinate
    private var isUsingFallback = false

    var currentOrFallbackCoordinate: SurfCoordinate {
        coordinate ?? fallback
    }

    var searchCoordinate: SurfCoordinate? {
        coordinate ?? (isUsingFallback ? fallback : nil)
    }

    init(
        manager: CLLocationManager = CLLocationManager(),
        fallback: SurfCoordinate = AppLocationProvider.santaCruzFallback
    ) {
        self.manager = manager
        self.fallback = fallback
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func requestOnAppStart() {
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
            isUsingFallback = false
            self.coordinate = coordinate
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            isUsingFallback = true
            coordinate = fallback
        }
    }
}
