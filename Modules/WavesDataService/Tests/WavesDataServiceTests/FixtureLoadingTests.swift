import Foundation
import Testing

struct FixtureLoadingTests {
    @Test func loadsJSONFixtureFromTestBundle() throws {
        let data = try fixtureData("fixture_probe")
        #expect(data.isEmpty == false)
    }
}
