public enum ReleaseExactFactsValidationError: Error, Sendable, Hashable {
    case invalidObservationPolicy
    case invalidObservationTime
    case rootRevisionMismatch
    case dependencyGraphMismatch
    case databaseRevisionInventoryMismatch
    case dependencyEvidenceMissing
    case retentionRequestMismatch
    case historicalRetentionMismatch
    case currentRetentionClaimMismatch
}
