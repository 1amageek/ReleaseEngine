import Foundation
import CircuiteFoundation
import CircuiteFoundationCrypto
import CircuiteFoundationFoundation
import ReleaseCore
import SignoffToolSupport
import ToolQualification

public struct QualifiedGeometricXORExecutor: LayoutXORComparing {
    private let configuration: GeometricXORToolConfiguration
    private let artifactPersister: any ReleaseArtifactPersisting
    private let digester: SHA256ContentDigester
    private let processRunner: any TimedProcessRunning
    private let now: @Sendable () -> Date

    public init(
        configuration: GeometricXORToolConfiguration,
        artifactPersister: any ReleaseArtifactPersisting = LocalReleaseArtifactStore(),
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.configuration = configuration
        self.artifactPersister = artifactPersister
        self.digester = SHA256ContentDigester()
        self.processRunner = TimedProcessRunner(timeoutSeconds: configuration.timeoutSeconds,
            maximumOutputByteCount: configuration.maximumOutputByteCount,
            cleanupTimeoutSeconds: configuration.cleanupTimeoutSeconds)
        self.now = now
    }

    public init(
        configuration: GeometricXORToolConfiguration,
        artifactPersister: any ReleaseArtifactPersisting,
        processRunner: any TimedProcessRunning,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.configuration = configuration
        self.artifactPersister = artifactPersister
        self.digester = SHA256ContentDigester()
        self.processRunner = processRunner
        self.now = now
    }

    public func compare(
        source: ReleaseArtifactBinding,
        streamed: ReleaseArtifactBinding,
        pdkDigest: String,
        projectRoot: URL?
    ) async throws -> LayoutXORResult {
        let startedAt = now()
        let qualification = configuration.qualification
        let sourceReference = source.reference
        let streamedReference = streamed.reference
        let sourceDigest = sourceReference.digest.hexadecimalValue
        let streamedDigest = streamedReference.digest.hexadecimalValue

        guard let projectRoot else {
            return result(
                status: .blocked,
                executionStatus: .notExecuted,
                sourceDigest: sourceDigest,
                streamedDigest: streamedDigest,
                message: "A project root is required for qualified geometric XOR."
            )
        }
        guard Self.isStandardLayout(sourceReference),
              Self.isStandardLayout(streamedReference) else {
            return result(
                status: .blocked,
                executionStatus: .notExecuted,
                sourceDigest: sourceDigest,
                streamedDigest: streamedDigest,
                message: "Qualified geometric XOR accepts only GDSII or OASIS layout artifacts."
            )
        }
        let sourceData: Data
        let streamedData: Data
        do {
            sourceData = try await artifactPersister.load(source, relativeTo: projectRoot)
            streamedData = try await artifactPersister.load(streamed, relativeTo: projectRoot)
        } catch {
            return result(
                status: .blocked,
                executionStatus: .notExecuted,
                sourceDigest: sourceDigest,
                streamedDigest: streamedDigest,
                message: "Qualified geometric XOR requires integrity-verified input layouts."
            )
        }
        guard qualification.isQualified(at: startedAt, requirePDKScope: true) else {
            return result(
                status: .blocked,
                executionStatus: .unqualified,
                sourceDigest: sourceDigest,
                streamedDigest: streamedDigest,
                message: "The configured geometric XOR process is not production-qualified."
            )
        }
        guard qualification.scope.pdkDigest?
            .caseInsensitiveCompare(pdkDigest) == .orderedSame else {
            return result(
                status: .blocked,
                executionStatus: .unqualified,
                sourceDigest: sourceDigest,
                streamedDigest: streamedDigest,
                message: "The qualified geometric XOR scope does not match the requested PDK digest."
            )
        }

        do {
            try await ToolProcessQualificationEvidenceValidator().validate(qualification,
                reading: RetainedReleaseQualificationArtifactReader(bindings: configuration.qualificationBindings,
                    reader: artifactPersister, projectRoot: projectRoot), at: startedAt)
        } catch {
            return result(status: .blocked, executionStatus: .unqualified,
                sourceDigest: sourceDigest, streamedDigest: streamedDigest,
                message: "Retained XOR qualification failed independent reconstruction: \(String(describing: error))")
        }

        let executableArtifact = qualification.identityArtifacts.toolExecutable
        guard executableArtifact.digest.hexadecimalValue.caseInsensitiveCompare(
                qualification.scope.binaryDigest
              ) == .orderedSame,
              let executableBinding = configuration.qualificationBindings.first(where: {
                  $0.reference == executableArtifact
              }) else {
            return result(
                status: .blocked,
                executionStatus: .unqualified,
                sourceDigest: sourceDigest,
                streamedDigest: streamedDigest,
                message: "The qualified executable identity does not match its retained artifact."
            )
        }
        let producer: ProducerIdentity
        let executableData: Data
        do {
            producer = try ProducerIdentity(
                kind: .tool,
                identifier: qualification.scope.implementationID,
                version: qualification.scope.toolVersion,
                build: qualification.scope.binaryDigest
            )
            executableData = try await artifactPersister.load(
                executableBinding,
                relativeTo: projectRoot
            )
        } catch {
            return result(
                status: .blocked,
                executionStatus: .notExecuted,
                sourceDigest: sourceDigest,
                streamedDigest: streamedDigest,
                message: "The qualified executable binding could not be verified."
            )
        }

        let workspace: GeometricXORExecutionWorkspace
        do {
            workspace = try GeometricXORExecutionWorkspace.create(
                executable: executableArtifact,
                executableData: executableData,
                source: sourceReference,
                sourceData: sourceData,
                streamed: streamedReference,
                streamedData: streamedData
            )
        } catch {
            return result(
                status: .blocked,
                executionStatus: .artifactPersistenceFailed,
                sourceDigest: sourceDigest,
                streamedDigest: streamedDigest,
                message: "A private temporary workspace for geometric XOR could not be created."
            )
        }

        let arguments = configuration.arguments + [
            "--source-layout", workspace.sourceURL.path,
            "--streamed-layout", workspace.streamedURL.path,
            "--report", workspace.reportURL.path,
        ]
        let invocation: ExecutionInvocation
        let environmentFingerprint: ExecutionEnvironmentFingerprint
        do {
            invocation = try ExecutionInvocation.externalProcess(
                executable: workspace.executableURL.path,
                arguments: arguments,
                workingDirectory: workspace.directoryURL.path
            )
            environmentFingerprint = try makeEnvironmentFingerprint()
        } catch {
            return cleanupFailureOrResult(
                temporaryDirectory: workspace.directoryURL,
                fallback: result(
                    status: .blocked,
                    executionStatus: .notExecuted,
                    sourceDigest: sourceDigest,
                    streamedDigest: streamedDigest,
                    message: "Geometric XOR invocation provenance is invalid."
                ),
                sourceDigest: sourceDigest,
                streamedDigest: streamedDigest
            )
        }

        let process = Process()
        process.executableURL = workspace.executableURL
        process.arguments = arguments
        process.environment = configuration.environment
        process.currentDirectoryURL = workspace.directoryURL

        let processResult: TimedProcessResult
        do {
            processResult = try await processRunner.run(process: process, control: nil)
        } catch let error as TimedProcessError {
            // A pending child/group owns the workspace until the caller closes it.
            if case .executionFailed(let failure) = error, failure.cleanupHandle != nil {
                throw GeometricXORProcessError(processError: error,
                    retainedWorkspace: workspace.directoryURL, workspaceCleanupIssue: nil)
            }
            do {
                try workspace.remove()
            } catch let cleanupError {
                throw GeometricXORProcessError(processError: error,
                    retainedWorkspace: workspace.directoryURL,
                    workspaceCleanupIssue: String(describing: cleanupError))
            }
            throw GeometricXORProcessError(processError: error,
                retainedWorkspace: nil, workspaceCleanupIssue: nil)
        } catch {
            let failure = TimedProcessError.launchFailed(executablePath: workspace.executableURL.path,
                message: String(describing: error))
            do {
                try workspace.remove()
            } catch let cleanupError {
                throw GeometricXORProcessError(processError: failure,
                    retainedWorkspace: workspace.directoryURL,
                    workspaceCleanupIssue: String(describing: cleanupError))
            }
            throw GeometricXORProcessError(processError: failure,
                retainedWorkspace: nil, workspaceCleanupIssue: nil)
        }

        guard processResult.exitCode == 0 else {
            return cleanupFailureOrResult(
                temporaryDirectory: workspace.directoryURL,
                fallback: result(
                    status: .failed,
                    executionStatus: .exitedWithFailure,
                    sourceDigest: sourceDigest,
                    streamedDigest: streamedDigest,
                    message: "The qualified geometric XOR process exited unsuccessfully.",
                    exitCode: processResult.exitCode,
                    standardOutputData: processResult.standardOutputData,
                    standardErrorData: processResult.standardErrorData
                ),
                sourceDigest: sourceDigest,
                streamedDigest: streamedDigest
            )
        }

        let reportData: Data
        let report: LayoutXORReport
        do {
            reportData = try Data(contentsOf: workspace.reportURL, options: .mappedIfSafe)
            report = try JSONDecoder().decode(LayoutXORReport.self, from: reportData)
            guard try report.canonicalData() == reportData else {
                throw LayoutXORReportError.nonCanonicalEncoding
            }
        } catch {
            return cleanupFailureOrResult(
                temporaryDirectory: workspace.directoryURL,
                fallback: result(
                    status: .blocked,
                    executionStatus: .invalidReport,
                    sourceDigest: sourceDigest,
                    streamedDigest: streamedDigest,
                    message: "The geometric XOR tool did not produce a canonical typed report.",
                    exitCode: processResult.exitCode
                ),
                sourceDigest: sourceDigest,
                streamedDigest: streamedDigest
            )
        }

        do {
            guard workspace.verify() else {
                return cleanupFailureOrResult(
                    temporaryDirectory: workspace.directoryURL,
                    fallback: result(
                        status: .blocked,
                        executionStatus: .invalidReport,
                        sourceDigest: sourceDigest,
                        streamedDigest: streamedDigest,
                        message: "A private geometric XOR execution snapshot changed during execution.",
                        exitCode: processResult.exitCode
                    ),
                    sourceDigest: sourceDigest,
                    streamedDigest: streamedDigest
                )
            }
            try workspace.remove()
        } catch {
            return result(
                status: .blocked,
                executionStatus: .artifactPersistenceFailed,
                sourceDigest: sourceDigest,
                streamedDigest: streamedDigest,
                message: "The private geometric XOR workspace could not be removed.",
                exitCode: processResult.exitCode
            )
        }

        do {
            let reportDigest = try digester.digest(data: reportData)
            let evidence = try await artifactPersister.persist(
                ReleaseArtifactPersistenceRequest(
                    logicalID: "geometric-xor-report",
                    destination: configuration.reportOutput,
                    bytes: reportData,
                    producer: producer
                ),
                relativeTo: projectRoot
            )
            let retainedReport = try await artifactPersister.load(evidence, relativeTo: projectRoot)
            guard evidence.reference.digest == reportDigest,
                  evidence.reference.byteCount == UInt64(reportData.count),
                  retainedReport == reportData else {
                return result(
                    status: .blocked,
                    executionStatus: .artifactPersistenceFailed,
                    sourceDigest: sourceDigest,
                    streamedDigest: streamedDigest,
                    message: "Persisted geometric XOR evidence failed read-back verification.",
                    exitCode: processResult.exitCode
                )
            }
            let provenance = try ExecutionProvenance(
                producer: producer,
                inputs: [sourceReference, streamedReference],
                invocation: invocation,
                environment: environmentFingerprint,
                startedAt: startedAt,
                completedAt: now()
            )
            let hasDifferences = report.differenceCount != 0
                || report.differenceAreaSquareMicrometers != 0
            return LayoutXORResult(
                status: hasDifferences ? .failed : .passed,
                method: .geometricXOR,
                sourceDigest: sourceDigest,
                streamedDigest: streamedDigest,
                message: hasDifferences
                    ? "Geometric XOR found layout differences."
                    : "Qualified geometric XOR found no layout differences.",
                evidenceBinding: evidence,
                processQualification: qualification,
                qualificationBindings: configuration.qualificationBindings,
                executionStatus: .completed,
                exitCode: processResult.exitCode,
                differenceCount: report.differenceCount,
                differenceAreaSquareMicrometers: report.differenceAreaSquareMicrometers,
                rawReportDigest: reportDigest,
                provenance: provenance
            )
        } catch {
            return result(
                status: .blocked,
                executionStatus: .artifactPersistenceFailed,
                sourceDigest: sourceDigest,
                streamedDigest: streamedDigest,
                message: "Geometric XOR evidence could not be persisted or provenanced.",
                exitCode: processResult.exitCode
            )
        }
    }

    private func makeEnvironmentFingerprint() throws -> ExecutionEnvironmentFingerprint {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let digest = try digester.digest(data: encoder.encode(configuration.environment))
        return try ExecutionEnvironmentFingerprint(
            platform: Self.platform,
            architecture: Self.architecture,
            toolchain: "external-process",
            environmentDigest: digest
        )
    }

    private func cleanupFailureOrResult(
        temporaryDirectory: URL,
        fallback: LayoutXORResult,
        sourceDigest: String,
        streamedDigest: String
    ) -> LayoutXORResult {
        do {
            try FileManager.default.removeItem(at: temporaryDirectory)
            return fallback
        } catch {
            return result(
                status: .blocked,
                executionStatus: .artifactPersistenceFailed,
                sourceDigest: sourceDigest,
                streamedDigest: streamedDigest,
                message: "\(fallback.message) Workspace cleanup failed: \(String(describing: error))"
            )
        }
    }

    private func result(
        status: LayoutXORStatus,
        executionStatus: LayoutXORExecutionStatus,
        sourceDigest: String,
        streamedDigest: String,
        message: String,
        exitCode: Int32? = nil,
        standardOutputData: Data? = nil, standardErrorData: Data? = nil
    ) -> LayoutXORResult {
        LayoutXORResult(
            status: status,
            method: .geometricXOR,
            sourceDigest: sourceDigest,
            streamedDigest: streamedDigest,
            message: message,
            processQualification: configuration.qualification,
            qualificationBindings: configuration.qualificationBindings,
            executionStatus: executionStatus,
            exitCode: exitCode, standardOutputData: standardOutputData,
            standardErrorData: standardErrorData
        )
    }

    private static func isStandardLayout(_ artifact: ArtifactReference) -> Bool {
        artifact.descriptor.kind == .layout
            && (artifact.descriptor.format == .gdsii
                || artifact.descriptor.format == .oasis)
    }

    private static var platform: String {
        #if os(macOS)
        "macos"
        #elseif os(Linux)
        "linux"
        #else
        "unknown-platform"
        #endif
    }

    private static var architecture: String {
        #if arch(arm64)
        "arm64"
        #elseif arch(x86_64)
        "x86-64"
        #else
        "unknown-architecture"
        #endif
    }
}
