import Foundation

public protocol TideProviding: Sendable {
    func tideReport(coordinate: SurfCoordinate, date: Date) async throws -> TideReport?
}
