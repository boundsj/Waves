import Foundation
import Testing
@testable import WavesDataService

struct HTTPClientTests {
    @Test func fakeHTTPClientReturnsConfiguredData() async throws {
        let url = URL(string: "https://example.com/report.json")!
        let client = FakeHTTPClient(responses: [url: Data(#"{"ok":true}"#.utf8)])
        let data = try await client.data(from: url)
        #expect(String(decoding: data, as: UTF8.self) == #"{"ok":true}"#)
    }
}

struct FakeHTTPClient: HTTPClient {
    var responses: [URL: Data]

    func data(from url: URL) async throws -> Data {
        guard let data = responses[url] else {
            throw SurfDataServiceError.httpStatus(404)
        }
        return data
    }
}
