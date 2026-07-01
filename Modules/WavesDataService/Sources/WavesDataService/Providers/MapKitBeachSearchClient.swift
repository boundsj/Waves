import CoreLocation
import Foundation
import MapKit

public struct MapKitBeachSearchClient: BeachSearching {
    public init() {}

    public func beaches(
        near coordinate: SurfCoordinate,
        radiusMeters: Double,
        limit: Int
    ) async throws -> [BeachSummary] {
        try await performSearch(
            configuration: .nearbyBeachSearch(near: coordinate, radiusMeters: radiusMeters),
            origin: coordinate,
            radiusMeters: radiusMeters,
            limit: limit
        )
    }

    public func searchBeaches(
        matching query: String,
        near coordinate: SurfCoordinate?,
        radiusMeters: Double?,
        limit: Int
    ) async throws -> [BeachSummary] {
        try await performSearch(
            configuration: .textSearch(query: query, near: coordinate, radiusMeters: radiusMeters),
            origin: coordinate,
            radiusMeters: radiusMeters,
            limit: limit
        )
    }

    private func performSearch(
        configuration: MapKitBeachSearchRequestConfiguration,
        origin: SurfCoordinate?,
        radiusMeters: Double?,
        limit: Int
    ) async throws -> [BeachSummary] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = configuration.naturalLanguageQuery
        if let region = configuration.region {
            request.region = region
        }
        request.resultTypes = [.physicalFeature, .pointOfInterest]

        let response = try await MKLocalSearch(request: request).start()
        let originLocation = origin.map {
            CLLocation(latitude: $0.latitude, longitude: $0.longitude)
        }

        return response.mapItems
            .compactMap { item in
                guard let name = item.name else {
                    return nil
                }

                let coordinate = item.location.coordinate
                let itemLocation = CLLocation(
                    latitude: coordinate.latitude,
                    longitude: coordinate.longitude
                )
                let distance = originLocation?.distance(from: itemLocation)
                if let distance, let radiusMeters, distance > radiusMeters {
                    return nil
                }

                return MapKitBeachSearchMapper.summary(
                    identifier: identifier(for: item, name: name),
                    name: name,
                    latitude: coordinate.latitude,
                    longitude: coordinate.longitude,
                    locality: item.addressRepresentations?.cityName,
                    distanceMeters: distance
                )
            }
            .sorted {
                ($0.distanceMeters ?? .greatestFiniteMagnitude) <
                    ($1.distanceMeters ?? .greatestFiniteMagnitude)
            }
            .prefix(max(0, limit))
            .map { $0 }
    }

    private func identifier(for item: MKMapItem, name: String) -> String {
        if let identifier = item.identifier?.rawValue {
            return identifier
        }

        let coordinate = item.location.coordinate
        return [
            String(format: "%.5f", locale: Locale(identifier: "en_US_POSIX"), coordinate.latitude),
            String(format: "%.5f", locale: Locale(identifier: "en_US_POSIX"), coordinate.longitude),
            name,
        ].joined(separator: ",")
    }
}

struct MapKitBeachSearchRequestConfiguration {
    let naturalLanguageQuery: String
    let region: MKCoordinateRegion?
    let radiusMeters: Double?

    static func nearbyBeachSearch(
        near coordinate: SurfCoordinate,
        radiusMeters: Double
    ) -> MapKitBeachSearchRequestConfiguration {
        let center = CLLocationCoordinate2D(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude
        )
        return MapKitBeachSearchRequestConfiguration(
            naturalLanguageQuery: "beach",
            region: MKCoordinateRegion(
                center: center,
                latitudinalMeters: radiusMeters * 2,
                longitudinalMeters: radiusMeters * 2
            ),
            radiusMeters: radiusMeters
        )
    }

    static func textSearch(
        query: String,
        near coordinate: SurfCoordinate?,
        radiusMeters: Double?
    ) -> MapKitBeachSearchRequestConfiguration {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let searchText = trimmed.localizedCaseInsensitiveContains("beach")
            ? trimmed
            : "\(trimmed) beach"
        let region = coordinate.flatMap { coordinate -> MKCoordinateRegion? in
            guard let radiusMeters else {
                return nil
            }

            let center = CLLocationCoordinate2D(
                latitude: coordinate.latitude,
                longitude: coordinate.longitude
            )
            return MKCoordinateRegion(
                center: center,
                latitudinalMeters: radiusMeters * 2,
                longitudinalMeters: radiusMeters * 2
            )
        }

        return MapKitBeachSearchRequestConfiguration(
            naturalLanguageQuery: searchText,
            region: region,
            radiusMeters: radiusMeters
        )
    }
}

enum MapKitBeachSearchMapper {
    static func summary(
        identifier: String,
        name: String,
        latitude: Double,
        longitude: Double,
        locality: String?,
        distanceMeters: Double?
    ) -> BeachSummary {
        BeachSummary(
            id: "mapkit:\(identifier)",
            name: name,
            coordinate: SurfCoordinate(latitude: latitude, longitude: longitude),
            distanceMeters: distanceMeters,
            locality: locality,
            source: .mapKit
        )
    }
}
