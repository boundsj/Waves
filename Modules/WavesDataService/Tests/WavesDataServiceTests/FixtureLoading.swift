import Foundation

final class BundleToken {}

enum FixtureError: Error, Equatable {
    case missing(String)
}

func fixtureData(_ name: String) throws -> Data {
    guard let url = Bundle(for: BundleToken.self).url(forResource: name, withExtension: "json") else {
        throw FixtureError.missing(name)
    }
    return try Data(contentsOf: url)
}
