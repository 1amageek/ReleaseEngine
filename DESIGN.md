# ReleaseEngine Design

## Purpose and Scope

This is the SwiftPM package authority. Parent: [LSI](../DESIGN.md).
Its native targets are ReleaseCore, SignoffEngine, TapeoutEngine, ReleaseEngine
and ReleaseEngineCLI. This change concerns retained qualification admission
through these existing targets, not new domain execution or model interpretation.

## Responsibilities and Boundaries

ReleaseEngine turns immutable domain evidence into three distinct outputs: a signoff bundle, a tapeout handoff manifest, and a final authorization decision. It does not execute DRC/LVS/PEX/STA analyses and does not decide whether a tool is qualified.

## Related Designs

| Design | Relationship | Contract Used | Summary | Cautions |
|---|---|---|---|---|
| [LSI](../DESIGN.md) | parent | Immutable evidence and release boundary | System composition | A supported kernel is not process qualification |
| [ToolQualification](../ToolQualification/DESIGN.md) | depends on | Independent reconstruction of retained qualification | Qualification authority | Preserve every input and output reference needed by reconstruction |
| [DesignFlowKernel](../DesignFlowKernel/DESIGN.md) | depends on | Human approval and retained review evidence | Approval authority | Approval does not replace missing qualification |
| [Xcircuite](../Xcircuite/Sources/Xcircuite/DESIGN.md) | used by | Exact artifact availability and run-ledger binding | Local runtime composition | Content identity remains independent of availability |

## Architecture

```mermaid
flowchart LR
  Domain[Immutable domain evidence] --> Signoff[SignoffEngine validation]
  Qualification[ToolQualification reconstruction] --> Signoff
  Signoff --> Bundle[Canonical signoff bundle]
  Bundle --> Authorize[ReleaseEngine authorization]
  Approval[DesignFlowKernel human review] --> Authorize
  Inventory[ReleaseCore exact inventory] --> Authorize
  Authorize --> Tapeout[TapeoutEngine handoff]
```

## Trust ownership

| State | Owner |
|---|---|
| Domain findings and metrics | Producing engine |
| Tool trust | ToolQualification |
| Human approval and review binding | DesignFlowKernel |
| Canonical `.xcircuite` persistence | Xcircuite |
| Final release authorization | ReleaseEngine |

`DefaultReleaseAuthorizer` recomputes every supplied ToolQualification decision through a digest-verifying artifact reader. A status value without its descriptor, requirement, health input, and retained raw results is insufficient. Human approval is accepted only when the canonical run ledger uniquely retains the approved human `FlowApprovalRecord`, its successful human review action, its approval artifact, and the immutable reviewed stage-result snapshot containing the exact signoff bundle artifact.

### Required case-bound qualification admission

[ToolQualification](../ToolQualification/DESIGN.md) owns exact original-case
joins, derived executed-model claims and criterion applicability. The release
inventory must retain all input and output references needed to rebuild those
claims, including model receipts and criterion references, before authorization.
An outer qualified status, requested model list or human approval does not supply
missing case evidence. Record reconstruction rejects obsolete/incomplete schemas
and inconsistent nested references. ReleaseEngine does not implement model
physics or choose physical tolerances. Model-free consumer fixtures retain schema-2 original executions and completed
metric phase bindings with no device-model claims. Actual model-backed records
remain subject to the executor receipt and composed graph verification contracts.

## Contracts and Invariants

- Signoff and handoff JSON must be canonical byte-for-byte.
- Signoff generates its bundle from validated typed evidence; callers provide only an immutable `ReleaseArtifactDestination`, never precomputed bundle bytes.
- `ArtifactReference` digest and byte count are verified before decoding.
- Production signoff contains exactly one result for every `ReleaseSignoffAxis`.
- Missing, duplicate, failed, or blocked axes reject authorization.
- Bundle and handoff schemas contain no self-approval flag or approval digest.
- Tapeout accepts only retained evidence from a production-qualified geometric XOR process. Byte identity is diagnostic evidence and never satisfies the production gate.
- Digital and mixed-signal profiles require logic synthesis equivalence, RTL lint, CDC, RDC, formal proof, scan insertion, ATPG, BIST, and power-intent evidence.
- Each operational evidence record retains execution provenance. Its producer/supporting-tool identity, exact inputs, completion time, executable digest, and production qualification scope must agree.
- Native signoff evaluation, authorization, stream-out, and tapeout packaging
  identify their implementation with a semantic version plus the current
  executable SHA-256 and an environment fingerprint. Persisted release
  artifacts carry the same producer identity; missing or non-SHA build identity
  blocks downstream authorization and packaging.
- The bundle retains the exact operational evidence artifact inventory and complete production qualification scopes. Authorization rejects caller-selected trust inventories that differ from those scopes.
- The tapeout engine generates stream-out and handoff bytes before persistence; callers do not pre-construct release artifact references.
- `QualifiedGeometricXORExecutor` directly launches the executable retained by `ToolProcessQualificationEvidence`; it records the exact executable, arguments, working directory, sanitized environment digest, exit state, difference count/area, and raw report digest. ReleaseEngine consumes qualification evidence and never self-qualifies the tool.
- The foundry handoff schema embeds the complete typed `LayoutXORResult`; its manifest digest covers that result and its immutable report artifact.
- `ReleaseArtifactPersisting` must serialize conflicting writers, reject replacement, and reload exact bytes for verification.
- Artifact content identity is location-independent. Availability is carried only by `ReleaseArtifactBinding`, and local reads use bounded root-capability sessions with integrity and close verification.
- Exact release inventory is derived by `DefaultReleaseExactBundleBuilder`; authorization requires exact equality for content, approval, qualification, database revision, dependency-graph, and active retention inventories.
- Persisted `ReleaseAuthorizationResult` values are accepted only after schema, status/payload, human approval, artifact projection, provenance, diagnostics, and evidence-manifest consistency are revalidated during decoding.
- Qualified XOR configuration requires exactly one non-conflicting binding for every artifact named by its production qualification. Those bindings remain attached to `LayoutXORResult` through handoff read-back.
- The default encoder only copies an already-standard GDSII or OASIS stream. Any format conversion requires a separately qualified `LayoutStreamEncoding` implementation.

## Verification and Change Impact

The [CI workflow](.github/workflows/release-engine.yml) consumes the
[CoreSpice host deployment contract](../CoreSpice/DESIGN.md#responsibilities-and-boundaries)
for its runner and compiler selection. Setup verifies the host OS and architecture,
the official installer signature, and the selected release compiler before the
existing verification steps. Configuration alone is not executed CI or process
qualification evidence.

The case-bound migration must be verified on the direct retained-record paths,
not from compilation or an outer qualified flag. Existing
[SignoffBehaviorTests](Tests/ReleaseEngineTests/SignoffBehaviorTests.swift) and
[ReleaseAuthorizationTests](Tests/ReleaseEngineTests/ReleaseAuthorizationTests.swift)
own valid retained evidence and authorization/refusal behavior. Their migrated
fixtures must contain original primary/oracle outputs and every required model
receipt. A missing or altered nested artifact must prevent authorization.

`ReleaseExactContentInventory` derives content from qualification identity,
evidence, input and output inventories. `DefaultSignoffEvaluator` requires these
references in request inputs; `DefaultSignoffEvidenceValidator` verifies their
bytes; `DefaultReleaseAuthorizer` recomputes trust from retained evidence.
ToolQualification owns proving that these inventories include every nested
case/model reference. ReleaseEngine consumes that guarantee and never recreates
model coverage from requested IDs.

Changes to the qualification schema require migration of these fixtures and the
Xcircuite signoff assembler, qualification flow executor and retained bindings.
Only the composed behavioral proof closes release admission; domain physics and
physical acceptance criteria remain separately unproven until their owners
provide the applicable evidence.

## Exact PDK Identity Dependency Adoption

[Package.swift](Package.swift) owns the exact revisions consumed by this package.
This adoption consumes the updated PDKCore product directly or transitively.
[Checked PDK identity values](../PDKKit/Sources/PDKCore/Identity/DESIGN.md)
and their immutable schema-2 representation remain owned by the lower contract.
Manifest discovery/exact loading remains owned by
[PDKDiscovery](../PDKKit/Sources/PDKDiscovery/ManifestLoading/DESIGN.md).
Transitive revisions must agree with the composing Xcircuite graph without overrides.
This dependency change preserves this package's domain implementation; lower
behavioral evidence and host identity/provenance tests establish the consumed
contract, not process qualification or unexecuted domain test coverage.

## Actual-Cell Host Contract Adoption

The exact dependency closure consumes validated host serialization and checked actual-cell Runtime contracts. Legacy domain state remains under its existing owner; no stored structure or execution status becomes functional proof. The package manifest owns revision identity. Resolution and composing host integration verify dependency adoption; semantic evidence remains owned by the changed lower components.
