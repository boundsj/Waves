import Foundation
import MapKit
import Testing
@testable import WavesDataService

struct BeachSearchMappingTests {
    @Test func mapsSearchResultIntoBeachSummary() {
        let summary = MapKitBeachSearchMapper.summary(
            identifier: "I123",
            name: "Ocean Beach",
            latitude: 37.7594,
            longitude: -122.5107,
            locality: "San Francisco",
            distanceMeters: 340
        )

        #expect(summary.id == "mapkit:I123")
        #expect(summary.name == "Ocean Beach")
        #expect(summary.coordinate.latitude == 37.7594)
        #expect(summary.coordinate.longitude == -122.5107)
        #expect(summary.locality == "San Francisco")
        #expect(summary.distanceMeters == 340)
        #expect(summary.source == .mapKit)
    }

    @Test func textSearchUsesUserQueryAndOptionalRegion() {
        let configuration = MapKitBeachSearchRequestConfiguration.textSearch(
            query: "Santa Cruz",
            near: SurfCoordinate(latitude: 36.9516, longitude: -122.0269),
            radiusMeters: 25_000
        )

        #expect(configuration.naturalLanguageQuery == "Santa Cruz beach")
        #expect(configuration.radiusMeters == 25_000)
        #expect(configuration.region?.center.latitude == 36.9516)
        #expect(configuration.region?.center.longitude == -122.0269)
    }

    @Test func textSearchDoesNotDuplicateBeachSuffix() {
        let configuration = MapKitBeachSearchRequestConfiguration.textSearch(
            query: "Ocean Beach",
            near: nil,
            radiusMeters: nil
        )

        #expect(configuration.naturalLanguageQuery == "Ocean Beach")
        #expect(configuration.region == nil)
    }

    @Test func nearbySearchUsesBeachQueryAndRegion() {
        let configuration = MapKitBeachSearchRequestConfiguration.nearbyBeachSearch(
            near: SurfCoordinate(latitude: 37.7594, longitude: -122.5107),
            radiusMeters: 10_000
        )

        #expect(configuration.naturalLanguageQuery == "beach")
        #expect(configuration.radiusMeters == 10_000)
        #expect(configuration.region?.center.latitude == 37.7594)
        #expect(configuration.region?.center.longitude == -122.5107)
    }
}
