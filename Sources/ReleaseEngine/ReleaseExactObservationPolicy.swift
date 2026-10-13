import Foundation

public struct ReleaseExactObservationPolicy: Sendable, Hashable {
    public let maximumObservationAgeSeconds: TimeInterval

    public init(maximumObservationAgeSeconds: TimeInterval) throws(ReleaseExactFactsValidationError) {
        guard maximumObservationAgeSeconds.isFinite, maximumObservationAgeSeconds > 0 else {
            throw .invalidObservationPolicy
        }
        self.maximumObservationAgeSeconds = maximumObservationAgeSeconds
    }
}
