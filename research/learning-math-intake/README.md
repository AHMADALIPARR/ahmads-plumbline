# Learning mathematics intake

Single draft intake branch for user-supplied mathematics and learning algorithms. Preserve supplied originals; place any corrected derivatives and executable evidence separately. No original runtime or frozen SOVEREIGN-COMPOSITION-002 baseline changes.

## Intake 001 — K3 entropy (HOL Light)

- Original: original/hol-light/k3_entropy.ml
- Source: Ahmad Ali Parr, dated 2026-08-03, supplied in conversation.
- Git blob: 45ed967e961f1af1f64a51132a099eb9f6407d05 (read-back text matched the submitted content; final LF).
- Status: PRESERVED / HOL LIGHT REPLAY NOT RUN.
- Referenced Coq, Lean and JavaScript artifacts are not part of this intake and their linkage is unverified.

Arithmetic review: the specified nine Hodge entries sum to 24. The normalized distribution has four entries 1/24, one entry 5/6 and four zero entries. Its Shannon entropy in nats is log(24)/6 - (5/6)*log(5/6), approximately 0.6816102690529531, not 0.831. The threshold 0.20 is nevertheless mathematically valid. An exact lower-bound proof candidate uses log(p) <= p-1 for positive p: H >= sum p(1-p) = 1 - 404/576 = 43/144 > 1/5. This is an analytical review, not a kernel-checked HOL Light proof.

The existing proof script and its hardcoded print messages remain unmodified. Require a fresh HOL Light replay, explicit theorem-type and tactic checks, and actual theorem binding verification before assigning proof credit. The Hodge distribution entropy is not by itself a quantum-randomness test, a NISQ noise guarantee, or evidence of improved learning.

Future additions belong on this same draft branch, with distinct source paths and qualification status. No execution credit from ingestion alone.

## Intake 002 — SovereignJudge (Coq / OCaml)

- Original: original/coq/SovereignJudge.v
- Source: Ahmad Ali Parr, SnapKitty Collective, 2026, supplied in conversation.
- Git blob: 0e517954400074e8471d919ed191b95e72bdacd3 (read-back text matched the submitted source, final LF).
- Status: PRESERVED / COQ REPLAY AND OCAML EXTRACTION NOT RUN.
- Contains five operational verdict constructors, three moral verdict constructors, seven Boolean action fields, a policy fold, nine critical task names, and 15 theorem declarations. Referenced Lean, Prolog, SnaklTalk, ERRANT and BOB interfaces are not independently qualified here.

Static review: the pasted header lacks its opening comment delimiter and the trailing usage comment lacks its closing delimiter. Preserve both in the original. A separate derivative must check recursive list equality syntax, list/string scope and length resolution, omega availability, all theorem scripts, output filename and extraction type mappings (in particular Coq string representation versus native OCaml string and bounded native int versus unbounded nat). Extraction is not proof of arbitrary runtime behavior.

Policy review: priority orders verdict classes, not all distinct payloads. Same-priority non-human verdicts retain the first payload; combine is not generally commutative. The empty policy list returns approve by default; human-required IDs can be discarded when escalation dominates. The critical-task predicate is only an exact string membership check, not a mandatory authorization mechanism. Do not use this original as an operational authority or bypass the existing PUEIR/ERRANT admission boundary. Boolean action predicates are supplied inputs, not evidence that real-world claims are true or lawful.

Proposed qualification: exhaustive 128 Boolean action assignments; 25 verdict-class pairs with distinct payload controls; empty/singleton/tie/ordering tests; all nine critical names and unknown-name controls; closed proof assumptions; actual OCaml extraction, compilation and parity; independent human-gate enforcement with fail-closed handling of missing policy/evidence and separate retained obligations. No source modification, runtime activation, World Tick commitment or learning credit.

## Intake 003 — sov-kernel-monster Haskell recovery inventory

- Upstream: [Haskell subtree at 67714b4](https://github.com/SNAPKITTYWEST/sov-kernel-monster/tree/67714b41708660edd69647498f1a7f8a20b96067/haskell).
- Upstream commit: 67714b41708660edd69647498f1a7f8a20b96067; subtree Git tree: f6fbccdfdfffe211bc0468a71460d825f146eeba.
- Source lock: references/sov-kernel-monster-haskell/source-lock.tsv (blob 04a56b5e7ab326db46d234d79bb0bbf15f631e6a).
- 57 subtree files, including 49 .hs files, 520389 bytes in total, plus four license file identities. Compared against all blob IDs in Plumbline main 93cb5d6bea16d8528416defdef3782913d3ac727; zero byte-identical matches. Both Git trees reported untruncated. This is not proof of semantic novelty.
- Status: INVENTORY / SELECTIVE STATIC REVIEW ONLY. No source copied or compiled.

| Candidate | Existing destination / experiment | Qualification boundary |
|---|---|---|
| AToKio, AToKioMonad, AToKioLinear | Existing orchestrator budget and resource accounting | Monadic invariant checks; actual linearity, bounded retries, overflow, and queue tests needed. Cabal declares time, linear-base, vector, bytestring as applicable; no new packages authorized. |
| AgentGoals, AgentMemory, SimulationStep, ProductionSimulatorLite | Existing objective selection and episodic replay | Goal-selection semantics need comparison; AgentMemory imports Data.Hashable and wall time, not sufficient evidence for cryptographic WORM or canonical replay. Reuse existing SHA and QA5 admission; audit RNG and cost accounting. |
| LiquidLean/Jacobian/Theorem3Kernel, MoraLocal, SingularityAnalysis | Exact rational bivariate polynomial arithmetic, local normal forms, symbolic regression | Polynomial arithmetic useful independently of Jacobian conjecture claims. Branch count explicitly TODO; no general termination, genus result or conjecture proof credited. Cabal library disabled; qualify isolated arithmetic under existing dependency policy. |
| ManifoldGeometry, RelativityModule, QuantumModule | Existing physics and CERN kinematic reference candidates | Validate dimensions, metric signature, numerical boundaries, Lorentz and amplitude normalization independently. Simulated entropy is not automatically entanglement entropy. |
| LiquidLean/AdaptiveVerifiedRuntime | Historical rewrite policy design | callLean returns VR_Proven "rfl" unconditionally; invariantId uses length of shown invariant. Never admit these as proof or integrity evidence. No activation. |
| ConsensusVoting, ConsensusTypes | Agreement diagnostics | Consensus is not proof or authorization; retain independent verification. |
| SovKangarooShake | Separate hash experiment | No standard-conformance or cryptographic credit without independent known-answer tests. Existing hash-integrity path remains unchanged. |
| LiquidLean/QuantumPiper and Jacobian quantum bridges | Later dependency/FFI review | Inventory only, not qualified for hardware or external services. |

The upstream root LICENSE is Sovereign Source License v3.0; section 14 explicitly restricts AI/ML training, fine-tuning, evaluation and benchmarking, including derivatives. It separately describes public-domain substrate rights. The scope of those provisions and alternate license files has not been resolved. No inference of permission to incorporate the formed works into learning workloads; require explicit applicable rights-holder authorization or a documented applicable license grant before copying or executing for that purpose. Preserve attribution and license identity. No new dependencies, no baseline changes, no proof credit.

## Intake 004 — sov-kernel-monster Fortran connective architecture

- Upstream: [sov-kernel-monster at 67714b4](https://github.com/SNAPKITTYWEST/sov-kernel-monster/tree/67714b41708660edd69647498f1a7f8a20b96067).
- 38 Fortran files, 518241 bytes: src/ 33, tests/ 3, rtx/ 1, verified-physics/ 1. There is no top-level fortran/ subtree at this revision.
- Compared blob IDs against untruncated Plumbline main tree a566608da8ec04d6e8a074ac344c24965e96125e: zero byte-identical matches; zero internal duplicates in these 38 paths. Semantic overlap remains to be audited.
- Source lock: references/sov-kernel-monster-fortran/source-lock.tsv, blob a7a110ed1f458c215160b9453fe69a21cbbc135e, 42 paths including four interface/build files.
- Status: INVENTORY / SELECTIVE STATIC REVIEW ONLY. No original code copied, native execution, training, proof or performance credit.

| Existing connection | Evidence in upstream implementation | Qualification boundary |
|---|---|---|
| Haskell exact polynomial engine ↔ Fortran | src/fortran_haskell_bridge.f90, src/fortran_quantum_interface.f90, src/bob_abi_theorem3_wrapper.f90, haskell/LiquidLean/Jacobian/QuantumFortranBridge.hs | C ABI status, string, precision, length, ownership and real linked-symbol checks; parser wrapper TODO returns zero coefficients; status is not a proof; counterexample status is not an exact genus. |
| Matrix evolution → loss → adjoint → optimizer | src/jordan_block.f90, src/training_adjoint.f90, src/sov_monster_kernel.f90 | Matrix exponential, density positivity, trace, independent gradient finite differences, layer-stride/contiguity checks, complex ADAM and numerical domain checks. bures_loss implements squared Frobenius norm, not Bures distance. Layer slices with layer-first array layout passed via c_loc need ABI/stride verification; in-place Hermitian projection requires an independent race-free reference. |
| Context → knowledge retrieval → temperature | src/sov_knowledge.f90, src/measurement_head.f90 | Character/bigram hashed embedding, cosine ranking, phi-decay temperature with floor; provenance/integrity separate from semantic verification; no evidence of improved learning. |
| Context → knowledge penalty → gradient | src/training_adjoint.f90 calls sov_knowledge search and verify | A scalar gradient rescaling heuristic; double-counted unverified flags are possible; validate count domains and compare against unmodified optimization. |
| Boolean ↔ spectral representation | src/boolean_spectral_lens.f90, src/spe_encoder.f90 | Frame learning has placeholder unit eigenvalues; no trained frame, inverse or lossless transform credit. |
| Physical dynamics ↔ native receipt | src/bob_phdae.f90, src/bob_worm.f90, src/bob_abi.f90 | WORM checkpoint/restore and knowledge cold rebuild incomplete; no production integrity authority. Use existing Plumbline admission and replay path. |
| IR ↔ native kernels | src/mlir_forge_kernels.f90 | External C ABI and adapter placeholders; no new compiler or dependency authorized. |
| Transformer operations | rtx/src/fortran/transformer_kernel.f90 | Native RMSNorm, SiLU, RoPE, paged attention entry points are candidates only; hash/signature hooks are stubs; no cryptographic or inference credit. |
| Runtime boundary | src/runtime_stubs.f90 | Empty bind(C) routines are not implementations; must never count as successful invariant checks or signature verification. |

Candidate experimental split: first establish pure mathematical parity on small bounded fixtures (including invalid shape and normalization cases), then verify the local ABI and immutable evidence. Only after documented rights-holder authorization for applicable use, compare knowledge-conditioned sampling, gradient scaling and retry strategy selection as separate ablations with matched end-to-end budgets. Keep frozen composition baseline, existing hash implementation and human authorization untouched. SSL v3.0 restrictions and prior intake licensing review still apply. No new dependencies.
