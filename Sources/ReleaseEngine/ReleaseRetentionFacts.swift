import DesignDatabaseCore
import Foundation

public struct ReleaseRetentionFacts: Sendable, Hashable {
    public let retainedRequest: DesignRevisionRetentionRequest
    public let operationStatus: DesignRevisionRetentionStatus
    public let currentClaim: DesignRevisionRetentionClaim?
    public let observedAt: Date

    public init(retainedRequest: DesignRevisionRetentionRequest,
        operationStatus: DesignRevisionRetentionStatus,
        currentClaim: DesignRevisionRetentionClaim?, observedAt: Date) {
        self.retainedRequest = retainedRequest
        self.operationStatus = operationStatus
        self.currentClaim = currentClaim
        self.observedAt = observedAt
    }
}
