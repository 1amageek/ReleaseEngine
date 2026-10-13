import CircuiteFoundation
import CircuiteFoundationCrypto
import DesignDatabaseCore
import Foundation
import ReleaseCore

struct ReleaseExactFactsValidator: Sendable {
    let policy: ReleaseExactObservationPolicy
    private let digester = SHA256ContentDigester()

    func validate(_ facts: ReleaseResolvedGraphFacts, bundle: ReleaseExactBundle, at date: Date) throws {
        try validateTime(start: facts.observationStartedAt, end: facts.observationCompletedAt, at: date)
        guard facts.rootRevision == bundle.rootRevision else {
            throw ReleaseExactFactsValidationError.rootRevisionMismatch
        }
        guard try DesignSemanticDependencyGraphDigest.root(facts.dependencyIdentity, using: digester)
            == bundle.semanticDependencyGraphDigest else {
            throw ReleaseExactFactsValidationError.dependencyGraphMismatch
        }
        var revisions: Set<DesignRevisionReference> = [facts.rootRevision]
        var artifacts = Set<ArtifactID>()
        for node in facts.dependencyIdentity.nodes {
            switch node.target {
            case .databaseRevision(let revision): revisions.insert(revision)
            case .artifactContent(let identity): artifacts.insert(identity)
            }
        }
        guard Set(facts.databaseRevisions.map(\.revision)) == revisions,
              facts.databaseRevisions.count == revisions.count,
              Set(facts.databaseRevisions) == Set(bundle.databaseRevisions),
              facts.databaseRevisions.count == bundle.databaseRevisions.count else {
            throw ReleaseExactFactsValidationError.databaseRevisionInventoryMismatch
        }
        let retained = Set(bundle.contentIdentities)
        guard artifacts.isSubset(of: retained),
              Set(facts.retainedEvidence.map(\.id)).isSubset(of: retained) else {
            throw ReleaseExactFactsValidationError.dependencyEvidenceMissing
        }
    }

    func validate(_ facts: ReleaseRetentionFacts, receipt: DesignRevisionRetentionReceipt, at date: Date) throws {
        try validateTime(start: facts.observedAt, end: facts.observedAt, at: date)
        let request = facts.retainedRequest
        let digest = try DesignRevisionRetentionDigest.retainingRequest(operationID: request.operationID,
            claimID: request.claimID, revision: request.revision, reason: request.reason,
            evidenceDigest: request.evidenceDigest, using: digester)
        guard digest == request.requestDigest,
              request.operationID == receipt.operation.operationID,
              request.claimID == receipt.claimID, request.revision == receipt.revision else {
            throw ReleaseExactFactsValidationError.retentionRequestMismatch
        }
        guard case .applied(let historical) = facts.operationStatus, historical == receipt,
              receipt.outcomeDigest == (try DesignRevisionRetentionDigest.appliedOutcome(
                operation: receipt.operation, requestDigest: digest, claimID: receipt.claimID,
                revision: receipt.revision, generation: receipt.generation,
                reachabilityGeneration: receipt.reachabilityGeneration, state: receipt.state,
                using: digester)) else {
            throw ReleaseExactFactsValidationError.historicalRetentionMismatch
        }
        guard let claim = facts.currentClaim, claim.claimID == receipt.claimID,
              claim.revision == receipt.revision,
              claim.ownerSubjectScopeID == receipt.operation.authorizationSubjectScopeID,
              claim.reason == request.reason, claim.evidenceDigest == request.evidenceDigest,
              claim.generation == receipt.generation, claim.state == .active else {
            throw ReleaseExactFactsValidationError.currentRetentionClaimMismatch
        }
    }

    func validateTime(start: Date, end: Date, at date: Date) throws {
        guard start.timeIntervalSince1970.isFinite, end.timeIntervalSince1970.isFinite,
              date.timeIntervalSince1970.isFinite, start <= end, end <= date,
              date.timeIntervalSince(start) <= policy.maximumObservationAgeSeconds else {
            throw ReleaseExactFactsValidationError.invalidObservationTime
        }
    }
}
