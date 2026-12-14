# ReleaseEngine Design

## Purpose and Scope

This is the SwiftPM package authority. Parent: [LSI](../../DESIGN.md).
Its native targets are ReleaseCore, SignoffEngine, TapeoutEngine, ReleaseEngine
and ReleaseEngineCLI. This change concerns retained qualification admission
through these existing targets, not new domain execution or model interpretation.

## Responsibilities and Boundaries

ReleaseEngine turns immutable domain evidence into three distinct outputs: a signoff bundle, a tapeout handoff manifest, and a final authorization decision. It does not execute DRC/LVS/PEX/STA analyses and does not decide whether a tool is qualified.

## Related Designs

| Design | Relationship | Contract Used | Summary | Cautions |
|---|---|---|---|---|
| [LSI](../../DESIGN.md) | parent | Immutable evidence and release boundary | System composition | A supported kernel is not process qualification |
| [ToolQualification](../../Foundation/ToolQualification/DESIGN.md) | depends on | Independent reconstruction of retained qualification | Qualification authority | Preserve every input and output reference needed by reconstruction |
| [DesignFlowKernel](../../Platform/DesignFlowKernel/DESIGN.md) | depends on | Human approval and retained review evidence | Approval authority | Approval does not replace missing qualification |
| [Xcircuite](../../Platform/Xcircuite/Sources/Xcircuite/DESIGN.md) | used by | Exact artifact availability and run-ledger binding | Local runtime composition | Content identity remains independent of availability |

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

[ToolQualification](../../Foundation/ToolQualification/DESIGN.md) owns exact original-case
joins, derived executed-model claims and criterion applicability. The release
inventory must retain all input and output references needed to rebuild those
claims, including model receipts and criterion references, before authorization.
An outer qualified status, requested model list or human approval does not supply
missing case evidence. Record reconstruction rejects obsolete/incomplete schemas
and inconsistent nested references. ReleaseEngine does not implement model
physics or choose physical tolerances. Model-free consumer fixtures retain schema-3 original executions with independently pinned metric definitions and completed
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
for its runner and compiler selection. Setup verifies the host OS, architecture
and default Swift release compiler before the existing verification steps.
Configuration alone is not executed CI or process qualification evidence.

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
[Checked PDK identity values](../../Foundation/PDKKit/Sources/PDKCore/Identity/DESIGN.md)
and their immutable schema-2 representation remain owned by the lower contract.
Manifest discovery/exact loading remains owned by
[PDKDiscovery](../../Foundation/PDKKit/Sources/PDKDiscovery/ManifestLoading/DESIGN.md).
Transitive revisions must agree with the composing Xcircuite graph without overrides.
This dependency change preserves this package's domain implementation; lower
behavioral evidence and host identity/provenance tests establish the consumed
contract, not process qualification or unexecuted domain test coverage.

## Actual-Cell Host Contract Adoption

The exact dependency closure consumes validated host serialization and checked actual-cell Runtime contracts. Legacy domain state remains under its existing owner; no stored structure or execution status becomes functional proof. The package manifest owns revision identity. Resolution and composing host integration verify dependency adoption; semantic evidence remains owned by the changed lower components.

## Exact Facts and Decision Time

`ReleaseExactBundle` schema 2 and its build request require `rootRevision`.
`ReleaseAuthorizationRequest` binds the same root. The structural validator is
not an authority: `DefaultReleaseAuthorizer` requires `ReleaseExactFactsReading`
and a validated, caller-selected `ReleaseExactObservationPolicy`. No reader or
observation-age default is supplied. The policy must be finite and positive;
changing its value requires stale, future, and final-recheck boundary tests.

```mermaid
sequenceDiagram
  participant Host as Authenticated Host session
  participant Release as Release authorizer
  participant TQ as ToolQualification
  Host->>Release: Run-owned exact root and retained artifact bindings
  Release->>Host: readGraph / readRetention
  Host-->>Release: Actual identity, snapshots and current claims
  Release->>TQ: Reconstruct retained policy, originals and records
  Release->>Release: Verify reviewed snapshot and attested ledger
  Release->>Host: Final graph and retention lookup
  Release->>Release: Clock-owned freshness and exact comparison
  Release-->>Host: Authorized or blocked decision
  Host->>Host: Close snapshots and session before persisting authorization
```

| Contract | Owner and guarantee |
|---|---|
| `ReleaseExactFactsReading.readGraph()` | Host constructs the reader from the run-owned exact root and authenticated session, never from bundle selectors. It returns the existing DesignDatabase semantic graph identity, actual database roles/revisions, retained dependency evidence and observation interval. |
| `readRetention(for:)` | Host reads the byte-verified retained original intent, historical operation status and authenticated current claim from the exact mounted handle. It performs no new retain operation. |
| Graph admission | Release recomputes the public canonical graph digest, checks exact root/closure/role projection, and requires every graph artifact node and retained dependency evidence in the content inventory. |
| Retention admission | Release recomputes original request and applied-outcome digests, requires the historical applied receipt to match exactly, and checks current claim revision, owner scope, claim ID, reason, evidence digest, generation and active state. |
| Time | The independent Release clock owns evaluation time. Caller `evaluatedAt` is audit input and cannot backdate trust, waiver or qualification admission. Observation intervals must be ordered, nonfuture and within the explicit age budget. Final authoritative lookups repeat comparison after evidence verification. |
| Lifetime | Host holds GC-fenced exact snapshots for every resolved database through the final lookup. Snapshot leases protect data lifetime, not active claim persistence. Observations are transaction-linearization samples within a bounded window, not an atomic multi-database retention transaction or permanent active promise. Close failure prevents authorization persistence and preserves primary and cleanup diagnostics. |

The bundle builder consumes exact retained `reviewedStageResultData` bytes. It
checks their digest and byte count against approval evidence, then decodes the
typed `FlowStageResult` and verifies stage identity and exact signoff membership.
FlowKernel retains producer bytes, so Release never re-encodes them under a
different JSON formatting policy. It never substitutes the signoff bytes for that snapshot.
The existing attested ledger authenticator remains the human approval authority.

Signoff, XOR execution and handoff read-back reconstruct retained qualification
through ToolQualification's public validator before consuming it. Definitions,
criteria and policy are independently pinned inputs; original observations and
phase bindings cannot supply thresholds. Domain equations remain domain-owned.
Physical schema-7 request/manifest and schema-2 snapshot values are forwarded as
lower contracts; an unavailable antenna ratio remains nil, and checked native
rule status does not become production qualification.

## Failure, Concurrency, and Constraints

Facts lookup, canonical digest, artifact read and observation failures block the
decision. No status flag or caller digest grants authority. Release owns immutable
Sendable values; platform conditionals only name platform/architecture and never
change storage or isolation. The supported managed-local host profile remains
Foundation-based; this change adds no WASM/Embedded target or unsafe state.

Qualified XOR uses SignoffToolSupport's required output cap and cleanup budget.
Completed failures retain typed cause and raw stdout/stderr. A pending cleanup
handle is propagated through a typed throwing path with its temporary workspace
owner; it is never reduced to a serialized success or discarded. Runner-owned
cancellation/cleanup is joined before the caller scope returns. No additional
process wrapper or background monitor is introduced.

## Stage III Evidence Boundary

Focused API tests own exact-facts comparison, independent clock/window, final
claim recheck, real reviewed-snapshot/ledger composition and retained policy
refusal. Test fact readers establish Release's comparison contract only. Existing
DesignDatabase current-claim proofs establish the lower query contract; Xcircuite
Stage III Host verification must execute the real authenticated reader and held
snapshot/close-before-persist lifecycle. Existing standalone CLI signoff success
and refusal are executed with synthetic retained fixtures. The CLI cannot issue
release authorization without an attested ledger. These proofs issue no genuine
qualification, human release approval or tapeout publication; those remain Stage IV.

## Final Exact Dependency Floor Adoption

The final exact floor adopts the verified CircuiteFoundation, PDKKit,
ToolQualification, DesignFlowKernel, DesignDatabase, PhysicalDesignEngine and
LogicDesign revisions without changing this package's production or test source.
SignoffToolSupport remains at its already verified exact revision. Compatibility
uses the existing retained review-byte, single/multi exact-facts refusal, synthetic
CLI and public physical-reference roundtrip tests; unchanged broader proofs are
reused. Release does not call the Physical domain JSON grammar parser. These
Native consumer checks do not promote test facts into authenticated Host evidence;
Host owns real reader/snapshot lifetime and successful close before persistence.

The folded Flow/Physical repair preserves Release's read-only consumption of
attested approval/review evidence and typed physical references. Durable initial
run admission with created status and no plan belongs to Flow and its persistence
owner; Release has no flow lifecycle persistence conformance or default. Known
DRC execution failure remains producing-engine evidence and cannot establish
qualification. Compatibility is checked by the existing approval, exact-facts
and tapeout-binding paths, with unchanged synthetic CLI evidence reused within
its existing scope.

The cleanup follow-up consumes the corrected Physical dependency with Release
production and test sources unchanged. [PhysicalDesignEngine](../PhysicalDesignEngine/DESIGN.md)
owns cleanup completion and failure classification; Release consumes the existing
typed evidence without treating execution or cleanup state as qualification.

## Public graph compatibility

Use the published PhysicalDesignEngine dependency graph, public DesignDatabase
Core and the matching DesignFlowKernel. Validate exact root and retention reads,
decision-time freshness, attested approval, independent policy and immutable
artifacts through API tests. A synthetic CLI signoff must block when independent
policy is missing. A technical signoff grants no authorization or publication.
The host owns authenticated production reads and close-before-persist behavior.
