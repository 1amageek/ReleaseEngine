import CircuiteFoundation
import DesignDatabaseCore
import ReleaseCore
import CircuiteFoundationCrypto
import Foundation
import ReleaseEngine

func makeTestReleaseExactBundle(
    contentArtifacts: [ArtifactReference],
    approvalArtifacts: [ArtifactReference],
    qualificationArtifacts: [ArtifactReference]
) throws -> ReleaseExactBundle {
    let databaseID = try DesignDatabaseID(high: 0, low: 1)
    let revision = DesignRevisionReference(
        databaseID: databaseID,
        revisionID: DesignRevisionID(high: 0, low: 1)
    )
    let operation = DesignDatabaseOperationReference(
        databaseID: databaseID,
        authorizationSubjectScopeID: try DesignAuthorizationSubjectScopeID(
            high: 0,
            low: 1
        ),
        operationID: try DesignDatabaseOperationID(
            rawValue: "release-fixture-retention"
        )
    )
    let retention = DesignRevisionRetentionReceipt(
        operation: operation,
        claimID: try DesignRevisionRetentionID(rawValue: "release-fixture"),
        revision: revision,
        generation: 1,
        reachabilityGeneration: 1,
        state: .active,
        outcomeDigest: try ContentDigest(
            algorithm: .sha256,
            hexadecimalValue: String(repeating: "e", count: 64)
        )
    )
    return ReleaseExactBundle(
        rootRevision: revision,
        databaseRevisions: [
            ReleaseDatabaseRevisionBinding(
                databaseRole: "design",
                revision: revision
            )
        ],
        semanticDependencyGraphDigest: try ContentDigest(
            algorithm: .sha256,
            hexadecimalValue: String(repeating: "d", count: 64)
        ),
        contentIdentities: Array(Set(contentArtifacts.map(\.id))),
        approvalContentIdentities: Array(Set(approvalArtifacts.map(\.id))),
        qualificationContentIdentities: Array(Set(qualificationArtifacts.map(\.id))),
        retentionReceipts: [retention]
    )
}

func makeTestReleaseRetentionRequest(revision: DesignRevisionReference) throws -> DesignRevisionRetentionRequest {
    let operationID = try DesignDatabaseOperationID(rawValue: "release-fixture-retention")
    let claimID = try DesignRevisionRetentionID(rawValue: "release-fixture")
    let evidenceDigest = try ContentDigest(algorithm: .sha256, hexadecimalValue: String(repeating: "a", count: 64))
    return try DesignRevisionRetentionRequest(operationID: operationID, claimID: claimID,
        revision: revision, reason: DesignRevisionRetentionReason(rawValue: "release-evidence"), evidenceDigest: evidenceDigest,
        requestDigest: try DesignRevisionRetentionDigest.retainingRequest(operationID: operationID,
            claimID: claimID, revision: revision, reason: DesignRevisionRetentionReason(rawValue: "release-evidence"), evidenceDigest: evidenceDigest,
            using: SHA256ContentDigester()))
}

func makeTestReleaseRetention(revision: DesignRevisionReference) throws -> DesignRevisionRetentionReceipt {
    let request = try makeTestReleaseRetentionRequest(revision: revision)
    let operation = DesignDatabaseOperationReference(databaseID: revision.databaseID,
        authorizationSubjectScopeID: try DesignAuthorizationSubjectScopeID(high: 0, low: 1),
        operationID: request.operationID)
    return DesignRevisionRetentionReceipt(operation: operation, claimID: request.claimID,
        revision: revision, generation: 1, reachabilityGeneration: 1, state: .active,
        outcomeDigest: try DesignRevisionRetentionDigest.appliedOutcome(operation: operation,
            requestDigest: request.requestDigest, claimID: request.claimID, revision: revision,
            generation: 1, reachabilityGeneration: 1, state: .active, using: SHA256ContentDigester()))
}

/// Unit comparison fixture only; Host tests own authenticated resolver and snapshot behavior.
actor TestReleaseExactFactsReader: ReleaseExactFactsReading {
    enum Fault: Sendable, CaseIterable {
        case none, root, graph, roles, missingDependencyEvidence, stale, future,
            historicalMissing, claimMissing, released, generation, owner, reason, evidence,
            originalRequest, releasedOnFinalRead, unreadable
    }
    let bundle: ReleaseExactBundle
    let date: Date
    let fault: Fault
    private var retentionReadCount = 0

    init(bundle: ReleaseExactBundle, date: Date, fault: Fault = .none) throws {
        self.bundle = bundle
        self.date = date
        self.fault = fault
    }

    func readGraph() async throws -> ReleaseResolvedGraphFacts {
        if fault == .unreadable { throw ReleaseExactFactsValidationError.dependencyGraphMismatch }
        let root = fault == .root ? DesignRevisionReference(databaseID: bundle.rootRevision.databaseID,
            revisionID: DesignRevisionID(high: 99, low: 99)) : bundle.rootRevision
        var nodes: [DesignSemanticDependencyGraphIdentity.Node] = []
        if fault == .graph {
            nodes.append(try .init(target: .artifactContent(bundle.contentIdentities[0])))
        }
        let expected = try makeTestReleaseDependencyIdentity(rootRevision: bundle.rootRevision, bindings: bundle.databaseRevisions)
        let identity = try DesignSemanticDependencyGraphIdentity(nodes: expected.nodes + nodes, edges: expected.edges)
        let start = fault == .stale ? date.addingTimeInterval(-31) : fault == .future ? date.addingTimeInterval(1) : date
        return ReleaseResolvedGraphFacts(rootRevision: root, dependencyIdentity: identity,
            databaseRevisions: fault == .roles ? [ReleaseDatabaseRevisionBinding(databaseRole: "wrong", revision: root)] : bundle.databaseRevisions,
            retainedEvidence: fault == .missingDependencyEvidence ? [try ArtifactReference(
                digest: ContentDigest(algorithm: .sha256, hexadecimalValue: String(repeating: "f", count: 64)),
                byteCount: 1, descriptor: ArtifactDescriptor(role: .input, kind: .evidence, format: .json))] : [],
            observationStartedAt: start, observationCompletedAt: start)
    }

    func readRetention(for receipt: DesignRevisionRetentionReceipt) async throws -> ReleaseRetentionFacts {
        retentionReadCount += 1
        let request = try makeTestReleaseRetentionRequest(revision: receipt.revision)
        let shouldRelease = fault == .released || (fault == .releasedOnFinalRead && retentionReadCount > 1)
        let claim = try DesignRevisionRetentionClaim(claimID: receipt.claimID, revision: receipt.revision,
            ownerSubjectScopeID: fault == .owner ? DesignAuthorizationSubjectScopeID(high: 9, low: 9) : receipt.operation.authorizationSubjectScopeID,
            reason: fault == .reason ? DesignRevisionRetentionReason(rawValue: "dependency-lock") : request.reason,
            evidenceDigest: fault == .evidence ? bundle.semanticDependencyGraphDigest : request.evidenceDigest,
            generation: fault == .generation ? receipt.generation + 1 : receipt.generation,
            state: shouldRelease ? .released : .active)
        let supplied = fault == .originalRequest ? DesignRevisionRetentionRequest(operationID: request.operationID,
            claimID: request.claimID, revision: request.revision, reason: request.reason,
            evidenceDigest: request.evidenceDigest, requestDigest: bundle.semanticDependencyGraphDigest) : request
        return ReleaseRetentionFacts(retainedRequest: supplied,
            operationStatus: fault == .historicalMissing ? .notRecorded : .applied(receipt),
            currentClaim: fault == .claimMissing ? nil : claim, observedAt: date)
    }
}

func makeTestReleaseDependencyIdentity(rootRevision: DesignRevisionReference,
    bindings: [ReleaseDatabaseRevisionBinding]) throws -> DesignSemanticDependencyGraphIdentity {
    let digest = try ContentDigest(algorithm: .sha256, hexadecimalValue: String(repeating: "a", count: 64))
    var nodes: [DesignSemanticDependencyGraphIdentity.Node] = []
    var edges: [DesignSemanticDependencyGraphIdentity.Edge] = []
    for binding in bindings where binding.revision != rootRevision {
        nodes.append(try .init(target: .databaseRevision(binding.revision), stateDigest: digest,
            designSchemaBundleDigest: digest))
        edges.append(.init(source: .root, dependency: try DesignDependencyLockEntry(
            dependencyID: DesignDependencyID(rawValue: binding.databaseRole), semanticRole: binding.databaseRole,
            target: .databaseRevision(binding.revision), interfaceDigest: digest, retentionContractIdentity: "retained-fixture")))
    }
    return try DesignSemanticDependencyGraphIdentity(nodes: nodes, edges: edges)
}
