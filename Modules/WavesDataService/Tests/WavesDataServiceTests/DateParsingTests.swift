import Foundation
import Testing
@testable import WavesDataService

struct DateParsingTests {
    @Test func parsesNOAAGMTDateTime() throws {
        let date = try SurfDateParser.noaaGMT.date(from: "2026-07-01 21:41")
        #expect(date == Date(timeIntervalSince1970: 1_782_942_060))
    }

    @Test func mapsOpenMeteoUnixTimeDirectly() {
        #expect(SurfDateParser.openMeteoUnixDate(1_782_932_400) == Date(timeIntervalSince1970: 1_782_932_400))
    }
}
