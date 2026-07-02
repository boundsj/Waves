import Foundation

struct SurfSpotCatalog: Sendable {
    static let live = SurfSpotCatalog(spots: [
        .spot("ocean-beach-sf", "Ocean Beach", 37.7594, -122.5107, "San Francisco"),
        .spot("linda-mar", "Linda Mar", 37.5987, -122.5035, "Pacifica"),
        .spot("rockaway-beach", "Rockaway Beach", 37.6096, -122.4997, "Pacifica"),
        .spot("mavericks", "Mavericks", 37.4937, -122.5008, "Half Moon Bay"),
        .spot("half-moon-bay-state-beach", "Half Moon Bay State Beach", 37.4669, -122.4455, "Half Moon Bay"),
        .spot("stinson-beach", "Stinson Beach", 37.9005, -122.6455, "Stinson Beach"),
        .spot("bolinas-beach", "Bolinas Beach", 37.9094, -122.6864, "Bolinas"),
        .spot("salmon-creek", "Salmon Creek", 38.3499, -123.0688, "Bodega Bay"),
        .spot("twin-lakes", "Twin Lakes Beach", 36.9628, -121.9985, "Santa Cruz"),
        .spot("steamer-lane", "Steamer Lane", 36.9517, -122.0264, "Santa Cruz"),
        .spot("pleasure-point", "Pleasure Point", 36.9565, -121.9707, "Santa Cruz"),
        .spot("capitola", "Capitola Beach", 36.9736, -121.9530, "Capitola"),
        .spot("natural-bridges", "Natural Bridges", 36.9519, -122.0579, "Santa Cruz"),
        .spot("manresa", "Manresa State Beach", 36.9262, -121.8641, "La Selva Beach"),
        .spot("morro-rock", "Morro Rock", 35.3712, -120.8678, "Morro Bay"),
        .spot("pismo-beach", "Pismo Beach", 35.1428, -120.6413, "Pismo Beach"),
        .spot("rincon", "Rincon", 34.3785, -119.4790, "Carpinteria"),
        .spot("ventura-point", "Ventura Point", 34.2741, -119.3027, "Ventura"),
        .spot("malibu-surfrider", "Malibu Surfrider", 34.0356, -118.6778, "Malibu"),
        .spot("el-porto", "El Porto", 33.9037, -118.4211, "Manhattan Beach"),
        .spot("huntington-pier", "Huntington Beach Pier", 33.6557, -118.0033, "Huntington Beach"),
        .spot("newport-56th", "Newport 56th Street", 33.6260, -117.9507, "Newport Beach"),
        .spot("salt-creek", "Salt Creek", 33.4752, -117.7234, "Dana Point"),
        .spot("san-clemente-pier", "San Clemente Pier", 33.4196, -117.6204, "San Clemente"),
        .spot("trestles", "Trestles", 33.3848, -117.5932, "San Clemente"),
        .spot("oceanside-harbor", "Oceanside Harbor", 33.2074, -117.3974, "Oceanside"),
        .spot("carlsbad-tamarack", "Tamarack State Beach", 33.1486, -117.3459, "Carlsbad"),
        .spot("ponto", "Ponto", 33.0879, -117.3148, "Carlsbad"),
        .spot("swamis", "Swami's", 33.0369, -117.2929, "Encinitas"),
        .spot("cardiff-reef", "Cardiff Reef", 33.0209, -117.2845, "Cardiff-by-the-Sea"),
        .spot("solana-beach", "Solana Beach", 32.9912, -117.2711, "Solana Beach"),
        .spot("del-mar", "Del Mar", 32.9595, -117.2680, "Del Mar"),
        .spot("blacks-beach", "Black's Beach", 32.8916, -117.2538, "La Jolla"),
        .spot("la-jolla-shores", "La Jolla Shores", 32.8572, -117.2566, "La Jolla"),
        .spot("windansea", "Windansea", 32.8309, -117.2814, "La Jolla"),
        .spot("pacific-beach", "Pacific Beach", 32.7978, -117.2578, "San Diego"),
        .spot("mission-beach", "Mission Beach", 32.7720, -117.2521, "San Diego"),
        .spot("ocean-beach-sd", "Ocean Beach", 32.7494, -117.2534, "San Diego"),
        .spot("coronado", "Coronado Beach", 32.6859, -117.1898, "Coronado"),
        .spot("imperial-beach", "Imperial Beach", 32.5790, -117.1359, "Imperial Beach"),
    ])

    private let spots: [BeachSummary]

    init(spots: [BeachSummary]) {
        self.spots = spots
    }

    func beaches(
        near coordinate: SurfCoordinate,
        radiusMeters: Double,
        limit: Int
    ) -> [BeachSummary] {
        spots
            .compactMap { spot -> BeachSummary? in
                let distance = Self.distanceMeters(from: coordinate, to: spot.coordinate)
                guard distance <= radiusMeters else { return nil }
                return spot.replacingDistance(distance)
            }
            .sorted {
                ($0.distanceMeters ?? .greatestFiniteMagnitude) <
                    ($1.distanceMeters ?? .greatestFiniteMagnitude)
            }
            .prefix(max(0, limit))
            .map { $0 }
    }

    func searchBeaches(
        matching query: String,
        near coordinate: SurfCoordinate?,
        radiusMeters: Double?,
        limit: Int
    ) -> [BeachSummary] {
        let tokens = Self.normalizedSearchText(query)
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
        guard tokens.isEmpty == false else { return [] }

        return spots
            .filter { spot in
                let haystack = [spot.name, spot.locality]
                    .compactMap { $0.map(Self.normalizedSearchText) }
                    .joined(separator: " ")
                return tokens.allSatisfy { haystack.contains($0) }
            }
            .compactMap { spot -> BeachSummary? in
                guard let coordinate else { return spot }
                let distance = Self.distanceMeters(from: coordinate, to: spot.coordinate)
                if let radiusMeters, distance > radiusMeters { return nil }
                return spot.replacingDistance(distance)
            }
            .sorted {
                ($0.distanceMeters ?? .greatestFiniteMagnitude) <
                    ($1.distanceMeters ?? .greatestFiniteMagnitude)
            }
            .prefix(max(0, limit))
            .map { $0 }
    }

    private static func distanceMeters(from origin: SurfCoordinate, to destination: SurfCoordinate) -> Double {
        let earthRadiusMeters = 6_371_000.0
        let lat1 = origin.latitude.radians
        let lat2 = destination.latitude.radians
        let deltaLat = (destination.latitude - origin.latitude).radians
        let deltaLon = (destination.longitude - origin.longitude).radians

        let a = sin(deltaLat / 2) * sin(deltaLat / 2)
            + cos(lat1) * cos(lat2) * sin(deltaLon / 2) * sin(deltaLon / 2)
        return earthRadiusMeters * 2 * atan2(sqrt(a), sqrt(1 - a))
    }

    private static func normalizedSearchText(_ text: String) -> String {
        let folded = text.folding(
            options: [.caseInsensitive, .diacriticInsensitive],
            locale: Locale(identifier: "en_US_POSIX")
        )
        let allowedScalars = folded.unicodeScalars.map { scalar in
            CharacterSet.alphanumerics.contains(scalar) || CharacterSet.whitespacesAndNewlines.contains(scalar)
                ? Character(scalar)
                : nil
        }
        return String(allowedScalars.compactMap(\.self))
    }
}

private extension BeachSummary {
    static func spot(
        _ id: String,
        _ name: String,
        _ latitude: Double,
        _ longitude: Double,
        _ locality: String
    ) -> BeachSummary {
        BeachSummary(
            id: "surfspot:\(id)",
            name: name,
            coordinate: SurfCoordinate(latitude: latitude, longitude: longitude),
            distanceMeters: nil,
            locality: locality,
            source: .surfSpotCatalog
        )
    }

    func replacingDistance(_ distanceMeters: Double?) -> BeachSummary {
        BeachSummary(
            id: id,
            name: name,
            coordinate: coordinate,
            distanceMeters: distanceMeters,
            locality: locality,
            source: source
        )
    }
}

private extension Double {
    var radians: Double {
        self * .pi / 180
    }
}
