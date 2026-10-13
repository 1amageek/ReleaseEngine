import CircuiteFoundation
import DesignDatabaseCore
import Foundation
import ReleaseCore

public struct ReleaseResolvedGraphFacts: Sendable, Hashable {
    public let rootRevision: DesignRevisionReference
    public let dependencyIdentity: DesignSemanticDependencyGraphIdentity
    public let databaseRevisions: [ReleaseDatabaseRevisionBinding]
    public let retainedEvidence: [ArtifactReference]
    public let observationStartedAt: Date
    public let observationCompletedAt: Date

    public init(rootRevision: DesignRevisionReference,
        dependencyIdentity: DesignSemanticDependencyGraphIdentity,
        databaseRevisions: [ReleaseDatabaseRevisionBinding], retainedEvidence: [ArtifactReference],
        observationStartedAt: Date, observationCompletedAt: Date) {
        self.rootRevision = rootRevision
        self.dependencyIdentity = dependencyIdentity
        self.databaseRevisions = databaseRevisions
        self.retainedEvidence = retainedEvidence
        self.observationStartedAt = observationStartedAt
        self.observationCompletedAt = observationCompletedAt
    }
}
