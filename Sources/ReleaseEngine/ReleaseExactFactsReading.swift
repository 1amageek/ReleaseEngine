import DesignDatabaseCore

/// An authenticated Host reader retains actual snapshots until authorization returns.
public protocol ReleaseExactFactsReading: Sendable {
    func readGraph() async throws -> ReleaseResolvedGraphFacts
    func readRetention(for receipt: DesignRevisionRetentionReceipt) async throws -> ReleaseRetentionFacts
}
