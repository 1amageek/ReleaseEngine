import Foundation
import SignoffToolSupport

/// Raw failure and any still-live child/group remain owned by the caller.
/// When cleanupHandle is nonnil, close it before removing retainedWorkspace.
public struct GeometricXORProcessError: Error, Sendable {
    public let processError: TimedProcessError
    public let retainedWorkspace: URL?
    public let workspaceCleanupIssue: String?

    public init(processError: TimedProcessError, retainedWorkspace: URL?, workspaceCleanupIssue: String?) {
        self.processError = processError
        self.retainedWorkspace = retainedWorkspace
        self.workspaceCleanupIssue = workspaceCleanupIssue
    }
}
