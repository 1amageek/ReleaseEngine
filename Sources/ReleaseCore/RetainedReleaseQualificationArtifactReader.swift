import CircuiteFoundation
import Foundation
import ToolQualification

/// Pins an exact availability set before ToolQualification reconstructs nested evidence.
public struct RetainedReleaseQualificationArtifactReader: ToolQualificationArtifactReading {
    private let bindings: [ReleaseArtifactBinding]
    private let reader: any ReleaseArtifactReading
    private let projectRoot: URL

    public init(bindings: [ReleaseArtifactBinding], reader: any ReleaseArtifactReading, projectRoot: URL) {
        self.bindings = bindings
        self.reader = reader
        self.projectRoot = projectRoot
    }

    public func verifiedData(for reference: ArtifactReference) async throws -> Data {
        let matches = bindings.filter { $0.reference == reference }
        guard matches.count == 1, let binding = matches.first else {
            throw ReleaseArtifactBindingError.missingBinding(reference.id)
        }
        return try await reader.load(binding, relativeTo: projectRoot)
    }
}
