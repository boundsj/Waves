import Foundation

public protocol HTTPClient: Sendable {
    func data(from url: URL) async throws -> Data
}

public struct URLSessionHTTPClient: HTTPClient {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func data(from url: URL) async throws -> Data {
        let (data, response) = try await session.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SurfDataServiceError.invalidResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw SurfDataServiceError.httpStatus(httpResponse.statusCode)
        }
        return data
    }
}

public enum SurfDataServiceError: Error, Equatable {
    case invalidResponse
    case httpStatus(Int)
    case invalidURL
    case dateParsingFailed(String)
    case missingRequiredField(String)
    case noaaStationTooFar
}
