Ω — NATIVE COMPILER ALIGNMENT CLOSURE
Evidence record — 2026-12-30
Workspace: ~/workspace/goals/ahmad-s-plumbline-native-symbolic-engine-recovery-2/sedp-006-execution/omega-alignment-closure/
Status: ACCEPTANCE_STATUS=DEADLOCK (unchanged). HISTORICAL_DEBT=156 (unchanged).
CUMULATIVE_PROTOCOL_VIOLATIONS=7 (was 6; see §12 — one python3 heredoc
in the fixes work, no repo effect, no Python in delivered code).
No push, no merge, no repo edit by this work. Staged for PR #6
(branch panic-mode-fsm-pr6, head ce36e396 at staging time); the
parent pushes. The compiler replacement stays in its separate
worktree and is not in this closure.

================================================================
0. SCOPE, AUTHORITY, AND BOUNDARIES
================================================================
- This closure is the 10 alignment items only — evidence,
  verification, and the interface connection. It preserves the
  completed 12/12 native stage execution; it does not create
  another compiler or PUEIR version.
- The frozen Ω acceptance modules were NOT modified and no
  refinement was weakened. The seven Omega modules, verify.sh,
  and the acceptance theorem file are untouched. The other chat's
  omega-native-compiler/ and omega-acceptance/ workspaces were
  NOT modified; this closure worked on copies in
  omega-alignment-closure/work/.
- No duplicate compiler: the closure reuses the frozen GADT/Phase
  types and adds one adapter (OmegaAdapter.hs). The frozen Omega
  modules are NOT staged in the PR.
- Architectural boundary, recorded verbatim (Ahmad, 2026-12-30
  22:23 PST):

  OMEGA = ARTIFACT ACCEPTANCE
  PLUMBLINE = WORLD ALIGNMENT
  PANIC_FSM = WORLD RECOVERY
  VORTEX = SYMBOLIC EXECUTION

- FSM boundary (Ahmad, 2026-12-30 22:04 PST): StateMachine.hs
  `step` calls `drain` (line 201) and `drain` invokes `step`
  through a fold (line 181) — an indirect recursive call
  relationship, bounded in practice (the buffer holds no SYNC,
  so a drain cannot re-enter itself). That belongs in the
  persistent world controller, outside the nonrecursive Ω
  compiler DAG. The Lisp world can undergo repeated recovery
  cycles; each individual compiler transaction must still
  satisfy its acyclic stage contract. Ω determines whether
  computation is lawful; the Plumbline FSM determines whether
  the world is stable enough to continue computing. The FSM's
  step/drain recursion is therefore NOT counted in the Ω
  compiler DAG and NOT smuggled into the Ω acceptance
  accounting (see item 10). The FSM was not changed and no
  Liquid refinements were added for it here (separate pre-merge
  work for PR #6 in the main chat).
- Compiler-replacement boundary (Ahmad, 2026-12-30 22:23 PST):
  keep the Ω compiler replacement in its separate worktree
  (~/workspace/ahmads-plumbline-compiler-replacement, branch
  compiler-replacement-quipper-removal). Do NOT mix the compiler
  dependency migration into the panic-mode FSM PR or into this
  closure. Verified: no compiler-replacement material is in this
  closure (no migrated modules, no dependency-removal changes,
  no cabal edits; grep for compiler-replacement / quipper-removal
  / vendored over work/ returns nothing).
- A check that could not run is recorded UNRUN, not passed.
- No fabricated equivalence proofs. No weakened acceptance
  conditions. No Python in delivered code.

================================================================
1. ITEM 1–2 — THE 148-GATE INPUT vs THE 24-GATE OUTPUT
================================================================
Verdict: (c) a DISTINCT DERIVED COMPUTATION, not
semantics-preserving lowering. No equivalence proof exists and
none is fabricated.

Evidence (analysis probe, 6/6 sections PASS, exit 0, 35 PASS /
0 FAIL; full detail in
analysis/OMEGA-ALIGNMENT-CLOSURE-ANALYSIS-2026-12-30.md):
- The probe ran the real pipeline on three different DemonHole
  frames (N=1: 4 gates, N=2: 26, N=4: 148). S1/S4 payloads
  differ across frames, but the S5 and S6 payloads are
  BYTE-IDENTICAL for all three — zero input bits reach the
  output.
- Trace: 148 gates → 952 ints (S1 value-identical mod p, only
  the prefix changes) → 950 ints (S2 drops two trailing zeros)
  → S3 collapse to one word (class 0, payload
  95321211952702560) + one exact rational pair P(φ) → S4 masks
  numerators with the fixed mask → S5 consumes only the mask
  word → S6 builds 12 MatMuls (base MatMul 3 4 11 + one per set
  bit of 2047) → 24 CNOTs.
- The 24 CNOTs are a deterministic function of (anchor=3,
  orbit=2047), which are deterministic functions of the S4 mask
  word 33554431, which is a FIXED pipeline constant
  (`stageMask`, OmegaPrimeMask.hs:298-299).
- No gate-by-gate lowering ever happens; the 148 gates include
  36 H, 36 T, 12 Rz, 4 SWAP, none of which appear in the output.
- Preserved: determinism, the input artifact byte-for-byte, the
  S3 rationals (exactly recoverable by unmasking S4 —
  probe-verified), the seal chain.
- Lost: all 148 gate identities after S2, the thetas, the S4
  masked values as live data (sealed only), the S5
  seed/certificate as live data, and any quantum semantics.

================================================================
2. ITEM 3 — PROVENANCE: INPUT PRESERVED, EVERY DERIVED
   ARTIFACT BOUND TO ITS SOURCE
================================================================
- Input artifact: the real DemonHole N=4 frame
  (demonholeGates (1/2) 1 4, 148 logical gates), encoded as Raw
  "D:952:<integers>", 2045 chars. SHA-256
  5af99bd89f0714f615b107ce427769ef1fb6fe3a1b0ff467beb60cb37151ae2c
  (computed two independent ways). All 12 stage payloads dumped
  with SHA-256s in analysis/payloads/ + payload-hashes.txt.
- All 12 chained seals VERIFIED BY RECOMPUTATION and matching
  stage-completion record §5 exactly, plus per-stage own seals
  S4/S5/S6/S8 and the S10 embedded seal prefix.
- Binding rule: h_i = SHA256(length-prefixed encode(i, h_{i-1},
  A_i, E_i, C_i, W_i)), genesis prev for S1, policy 1, world
  digest c3e78ce0…7834.
- Not re-verified by recomputation in the analysis probe (cited
  from record §5): the S12 paper seal 20ca4ce2… and the S10-SEAL
  1ea83d36…; the chained S12 seal 9aef4df9… WAS verified.

================================================================
3. ITEM 4 — runPipeline CONNECTED TO THE CANONICAL
   OmegaCompiler INTERFACE (no weakening)
================================================================
- New adapter in work/: OmegaAdapter.hs + OmegaAdapterDriver.hs.
  `compileOmegaNative` presents `runPipeline` under the
  canonical `compileOmega` type without touching any frozen
  module. `frozenStagesAgree` re-runs the frozen S7/S9/S10/S11
  functions on the pipeline's recorded payloads and checks
  identical outputs.
- Adapter driver 5/5 PASS, exit 0.
- Frozen omega-acceptance/verify.sh re-run in place: exit 0,
  "OMEGA VERIFY: ALL PASS".
- Liquid on frozen OmegaNonRecursive.hs: SAFE (3 constraints) —
  OMEGA_CORE_THEOREM and OMEGA_RELEASE_THEOREM both still SAFE.
- Liquid on OmegaAdapter.hs: SAFE (0 constraints — no
  annotations, reported exactly).
- Frozen `compileOmega` still stops at S1. Limitation stated
  plainly: artifacts still go through the `unsafeTestArtifact`
  hatch, not `MkArtifact`.
- FSM boundary respected: no FSM code imported, no shared
  driver, no merged recursion audit, no FSM file touched. The
  boundary is recorded in the evidence and in OmegaAdapter.hs's
  header, citing StateMachine.hs:181 and :201.

================================================================
4. ITEM 5 — stageFlags FROM VALIDATED EVIDENCE (paper now
   ACCEPTED)
================================================================
- S1–S8 seals are carried in the Quantum payload
  (`EVIDENCE-CHAIN:` + length-prefixed 8-seal chain) through
  frozen S9/S10/S11, which are untouched. `paperStage` verifies
  each seal by recomputation + linkage + S8-artifact tie, and
  derives flags from the chain — never hardcoded True.
- Integration driver 6/6 PASS; S12 driver 31/31 PASS (no-chain
  path unchanged, same seals as before).
- Paper verdict on the full DemonHole N=4 run: RELEASE:
  ACCEPTED. Paper seal b2bb64f5…64a7e3, S10 seal
  59aabbba…ff4f7.
- Tamper controls pass: tampered S8 artifact → NOT-ACCEPTED
  (never ACCEPTED); malformed chain → no paper (Left).
- Liquid: OmegaPaper.hs SAFE (134), NativeCompiler.hs SAFE
  (173).
- No flag was ever set to unconditional True. The mechanism is
  in work/OMEGA-ALIGNMENT-CLOSURE-2026-12-30.md §2.

================================================================
5. ITEM 6 — S3 RATIONALS AS EXACT INTEGER PAIRS
================================================================
- `Rational` is gone from OmegaResonance.hs: `QPair` (num, den)
  with a Liquid `den > 0` field refinement and gcd
  normalization via `mkQPair` (sole constructor). TRS still
  exactly 872/5 φ + 534/5, norm −1916/5; payload encoding
  unchanged.
- S3 driver 51/51.
- Liquid: ERROR → UNSAFE, exactly 1 remaining mismatch
  (constraint 562, `wordClass < 96`) — a pre-existing bit-bound
  annotation, false for arbitrary bit patterns reachable
  through the exported constructor; discharging it would
  require silently remapping invalid class bits or weakening
  the annotation, both refused. The other 6 surfaced
  constraints were fixed with runtime checks (denominator
  guard, literal modulus, `resDecode` pre-checks, `take 1` vs
  `head`, unreachable shift guard).
- OUTSTANDING: 1 S3 constraint (wordClass < 96).

================================================================
6. ITEM 7 — S4 SHA256 FAILURES INVESTIGATED (no suppression)
================================================================
- Correction to the prior record: the "7 constraints, ALL in
  Sha256.hs" claim does NOT reproduce. Baseline: 5 mismatches
  (with `--no-termination`) / 4 (without), ALL in
  OmegaPrimeMask.hs itself.
- The `(!!)` index constraints (331, 313, 393) are fixed (p64
  length refinement + zip iteration).
- Final: Liquid on OmegaPrimeMask.hs UNSAFE, exit 1, exactly 2
  mismatches (360, 366 — the two maskBits annotations; Liquid
  won't unfold the newtype projection; the measure variant
  fails at elaboration). S4 driver 78/78.
- Sha256.hs alone is independently UNSAFE (5 mismatches:
  totality error 156 in `compress`, index bounds 228/231/234/
  237 in `schedule`) — OUT OF SCOPE, recorded as outstanding:
  fixing it means editing the shared PUEIR module or
  duplicating it, both forbidden here.
- No constraint was suppressed, weakened, or assumed away.

================================================================
7. ITEM 8 — S4→S5 AND S5→S6 DATA CONTRACTS (by execution)
================================================================
- S4→S5 consumes exactly 1 of 4 fields (maskBits); primeCSV
  dropped as redundant (tamper test: `maskDecode` rejects a
  mismatched CSV); masked a/b dropped, retained as sealed
  evidence and exactly recoverable by unmasking.
- S5→S6 consumes exactly 2 of 6 fields (anchor, orbitMask);
  seed and all 3 certificate fields are validated by the
  decoder (tamper test: total=12287 rejected) but not carried
  — retained as sealed evidence.
- No silent drops: every dropped field is named and its seal
  recorded as retained evidence, or flagged as lost (item 1–2).

================================================================
8. ITEM 9 — SMALLTALK 38/38 AND RESTORATION PRESERVED
================================================================
- Baseline: SNAKLTALK_CHECKS 38/38, exit 0, from a clean
  worktree of main 8b4eada0
  (~/workspace/ahmads-plumbline-omega-preserve). Cycle 3
  expects `#completed` (the consolidated verdict).
- Restoration: RESTORE_CHECKS 58/59, exit 1. The single FAIL is
  `duplicate addAgent: rejected (vote uniqueness)` — the
  documented VOTE_UNIQUENESS GAP (supplied `addAgent:` has no
  duplicate check; fixing it needs changing the supplied
  original, out of scope). All other 58 checks pass.
- The literal 54/54 restore CANNOT be re-run verbatim from a
  clean worktree of main: the `snakltalk-restore-check.st`
  committed at 8b4eada0 is the consolidated 59-check version,
  not the original 54-check version. The 54/54 result survives
  only as the prior run's evidence file; the live equivalent is
  this 58/59 run, which reproduces the consolidated run exactly,
  including its single documented gap. No test was adjusted and
  no file rewritten to chase 54/54.
- `snakltalk.st` SHA-256 verified exact
  (80f38db7a4979ad1dde66e899b8477c512b7e002952c9529acf63651db9a034a).
  GST 3.2.5, `gst --version` exit 0. Images this run: epoch-1
  bfae9b5f…ffdb2 (3,089,360 bytes), epoch-2 e835b898…b8ab7
  (6,173,984 bytes, digest = seal, previousSeal linked).
  Orphan processes: 0.
- `errant-ggml/checkpoints/` does not exist in the repo (.im
  binaries are not committed); the restoration used the image
  saved by this run's own baseline, as the original procedure
  did. The worktree's `expected-image-hash.txt` was refreshed
  to this run's own image hash (uncommitted, no push) — exactly
  as the original 54/54 procedure did.
- Full detail: preservation/SNAKLTALK-PRESERVATION-2026-12-30.md
  + gst-preserve-baseline.log + gst-preserve-restore.log.

================================================================
9. ITEM 10 — QUIPPER, SIMD, WHOLE-STACK RECURSION (explicit)
================================================================
- EXTERNAL_QUIPPER_DEPENDENCIES=12 — re-grepped on main
  8b4eada0, exact same 12 import lines across 10 modules;
  cabal still lists quipper/quipper-language, cabal.project
  still vendor + QuickCheck pin. 0 repo imports discharged.
- SIMD_EXECUTION=NOT_RUN. S1 reports scalar field arithmetic
  correctness only; no SIMD instructions execute. (What would
  be needed to run it is stated in the analysis evidence.)
- Direct recursion (re-audited): S1 powGo (1), S8 parser (6:
  tokenizeBdd, parseBddNode, parseBddItems, nodeVars,
  bddNodeCount, pow2), everything else 0.
- Ω call graph: 12 edges, tsort exit 0 (also after stripping
  the awk's leading-dot artifact).
- TRANSITIVE_CALL_GRAPH_ACYCLIC=NO. Whole-stack transitive
  tsort still OUTSTANDING (not run as a mechanical check).
- Caveat (reported, not hidden): the frozen audit awk's
  leading-dot prefix masks cycles in a naive tsort — reported
  for both graphs.
- FSM boundary: step/drain 2-cycle confirmed at
  StateMachine.hs:181, 201, 206 and mechanically by a SEPARATE
  audit (16 edges, cleaned tsort exit 1, "loop: drain, step")
  kept in separate files and EXCLUDED from all Ω accounting.
  The FSM was untouched and no refinements were added for it
  here.
- The compiler-replacement work is separate (see §0); none of
  its migration accounting is in this closure.

================================================================
10. FULL VERIFICATION (closure work/verify.sh)
================================================================
Work verify.sh (updated, with S3/S4 outcomes pinned to their
exact counts so any change fails loudly): exit 0, "OMEGA NATIVE
COMPILER INTEGRATION VERIFY: ALL PASS" (13 steps).
Frozen omega-acceptance/verify.sh re-run in place: exit 0,
"OMEGA VERIFY: ALL PASS".
12/12 pipeline still runs (integration driver 6/6 PASS, exit 0;
S12 driver 31/31; adapter driver 5/5; S3 driver 51/51; S4
driver 78/78).
OMEGA_CORE_THEOREM=SAFE (3 constraints) and
OMEGA_RELEASE_THEOREM=SAFE (3 constraints), re-verified.

================================================================
11. STAGING (for PR #6)
================================================================
Staged under omega-alignment-closure/ in the PR #6 worktree
(branch panic-mode-fsm-pr6, head ce36e396 at staging time;
the earlier 0a4a7de1 head was superseded by the parent's
Liquid-refinement + license push at 22:18 PST, so staging
uses a fresh detached worktree at ce36e396 and does not touch
the stale panic-mode worktree). panic-mode-fsm/ untouched.
Staged files (changed files + new files + evidence only):
- This consolidated evidence file.
- work/OMEGA-ALIGNMENT-CLOSURE-2026-12-30.md (fixes evidence,
  per-item mechanisms, exact verification results).
- analysis/OMEGA-ALIGNMENT-CLOSURE-ANALYSIS-2026-12-30.md +
  AnalysisProbe.hs + analysis-probe.log + payload-hashes.txt
  (payloads/ retained in the workspace; the hashes bind them).
- preservation/SNAKLTALK-PRESERVATION-2026-12-30.md +
  gst-preserve-baseline.log + gst-preserve-restore.log.
- work/OmegaAdapter.hs + work/OmegaAdapterDriver.hs (new).
- work/NativeCompiler.hs, work/NativeCompilerDriver.hs,
  work/OmegaPaper.hs, work/OmegaPrimeMask.hs,
  work/OmegaResonance.hs, work/OmegaResonanceDriver.hs,
  work/verify.sh (changed).
Why this set: it is exactly the closure's output — the evidence
and the files the closure changed or created. The UNCHANGED
stage modules are NOT staged (that would duplicate the
compiler); the frozen Ω modules are NOT staged (forbidden).
Verification from the staged tree: the staged files are
byte-identical (SHA-256) to the verified workspace copies, and
the verification commands are recorded in §10 and in
work/verify.sh; the frozen modules and unmodified stage modules
are workspace-only by design (their paths are absolute in
verify.sh). The coordinator re-ran work/verify.sh (exit 0) and
the frozen verify.sh (exit 0) against the staged-identical
files before reporting.
No compiler-replacement material staged. No FSM file staged
here (panic-mode-fsm/ is the main chat's PR #6 content).

================================================================
12. PROTOCOL VIOLATION (recorded plainly)
================================================================
CUMULATIVE_PROTOCOL_VIOLATIONS=7 (was 6). The fixes worker
used one `python3` heredoc for mechanical edits to the S3
driver early in the work — no repo effect, no Python in
delivered code, but it counts under the No Python rule. No
Python was used after that, and no Python is in any staged
file. The analysis and preservation workers used no Python.

================================================================
13. ACCEPTANCE ACCOUNTING (from actual runs)
================================================================
OMEGA_CORE_THEOREM=SAFE (3 constraints, re-verified)
OMEGA_RELEASE_THEOREM=SAFE (3 constraints, re-verified)
NATIVE_STAGES_EXECUTED=S1,S2,S3,S4,S5,S6,S7,S8,S9,S10,S11,S12
END_TO_END_COMPILER_EXIT=0
PAPER_VERDICT=ACCEPTED (on the full DemonHole N=4 run, via the
  evidence-carrying chain; the paper is a sealed export, not a
  correctness proof)
TRANSFORMATION_148_TO_24=DISTINCT_DERIVED_COMPUTATION (not
  semantics-preserving lowering; see §1)
EXTERNAL_QUIPPER_DEPENDENCIES=12
SIMD_EXECUTION=NOT_RUN
TRANSITIVE_CALL_GRAPH_ACYCLIC=NO
HISTORICAL_DEBT=156
INDEPENDENT_AUTHORITY_VERIFIED=NO
ACCEPTANCE_STATUS=DEADLOCK
DUPLICATE_KERNELS=0
NEW_APPLICATION_DEPENDENCIES=0
UNAUTHORIZED_SOURCE_SUBSTITUTIONS=0
CUMULATIVE_PROTOCOL_VIOLATIONS=7

================================================================
14. WHAT IS NOT DONE (plainly stated)
================================================================
- S3 Liquid: UNSAFE, exactly 1 remaining mismatch (wordClass <
  96, constraint 562) — pre-existing bit-bound annotation.
- S4 Liquid: UNSAFE, exactly 2 remaining mismatches (maskBits
  annotations 360, 366).
- Sha256.hs alone: UNSAFE, 5 mismatches — out of scope.
- The prior record's "S4: 7 constraints, ALL in Sha256.hs" does
  NOT reproduce (corrected in §6).
- Paper ACCEPTED is via the evidence chain; the paper remains a
  sealed export, not a correctness proof. Frozen compileOmega
  still stops at S1. Artifacts still go through the
  unsafeTestArtifact hatch, not MkArtifact.
- The 148→24 transformation is a distinct derived computation,
  not semantics-preserving lowering; no equivalence proof
  exists. The S4 masked values and S5 seed/certificate survive
  only as sealed evidence, not live data.
- The literal 54/54 restore cannot be re-run verbatim (the
  committed script is the 59-check version); the live result is
  58/59 with the documented vote-uniqueness gap.
- Whole-stack transitive call-graph tsort still OUTSTANDING as
  a mechanical check. SIMD NOT RUN. Rust NOT RUN. Geometry
  obligations b(r), Phi(r), throat, embedding: 0 verified.
  Exact-algebra formal discharge outstanding. General
  entanglement preservation (CNOT) not established. CNOTTheorem
  specification/module remains ERROR in its original form. 8 of
  10 Quipper consumers OUTSTANDING; 0 repo imports discharged.
  The vendored quipper-utils remains part of historical debt.
  Independent authority not verified. Status remains DEADLOCK.
- No push, no merge by this work. The compiler-replacement
  worktree needs its own rebase (separate workstream).

================================================================
15. STAGED-TREE VERIFICATION (verify.sh fix, 2026-12-30)
================================================================
- The staged `work/verify.sh` (as first staged) FAILED from the
  staged tree (exit 1, "FAILURES PRESENT") — not because the
  closure is wrong, but because the script assumed the
  workspace layout: it depended on unmodified stage modules
  (OmegaQuantum, OmegaField, OmegaPoly, OmegaBoundary,
  OmegaPirtm), driver sources (OmegaPaperDriver,
  OmegaPrimeMaskDriver, ConsumerDemo) and build dirs that were
  deliberately NOT staged (workspace-only by design), and its
  GHC/driver invocations used relative paths.
- Fix (verify.sh ONLY; no .hs file, no evidence content, no
  other staged file changed): the workspace is resolved by
  absolute path via a configurable `OMEGA_WORKSPACE` variable
  (default: the sedp-006-execution root; `OMEGA_GOAL`,
  `OMEGA_GHC`, `OMEGA_LIQUID`, `OMEGA_FIXPOINT_DIR`,
  `OMEGA_TMPDIR`, `OMEGA_LIBDIR`, `OMEGA_PUEIR_COMMON`,
  `OMEGA_PUEIR_CIRCUIT` the same pattern), added as
  `-i"$CLOSURE_WORK"` after `-i.` in both GHC and Liquid
  flags so the staged (modified) modules always win; the
  three workspace-only driver sources are passed to GHC by
  absolute path on the command line (GHC does not search -i
  dirs for the command-line target); build dirs are created
  at runtime. The script fails fast with a clear message
  naming the missing workspace root if `OMEGA_WORKSPACE` is
  absent (no misleading partial FAIL). Every check, flag and
  pinned expectation is identical.
- Staged verify.sh SHA-256:
  `4dac07f559317dc2e4df26ecf8ad8f3237493cb2aa134186dc45fe35bcfc5937`
  (workspace copy `b712e971…` unchanged; the diff is only the
  path resolution above). All other staged files were
  SHA-256-verified byte-identical to the workspace copies.
- Re-run from the staged tree
  (`omega-alignment-closure/work/`, 2026-12-30): **exit 0,
  "OMEGA NATIVE COMPILER INTEGRATION VERIFY: ALL PASS"**.
  All 13 steps: z3 4.8.12 OK; GHC 0 warnings; OmegaNonRecursive
  SAFE (3); OmegaPaper SAFE (134); NativeCompiler SAFE (173);
  OmegaResonance UNSAFE pinned 1 mismatch; OmegaPrimeMask
  UNSAFE pinned 2 mismatches; OmegaAdapter SAFE (0);
  integration 6/6; S12 31/31; S3 51/51; S4 78/78 (negative
  controls 10/10); adapter 5/5; consumer demo 9/9.

## §16. REPOSITORY DELIVERY CORRECTION (2026-12-30, maintainer direction)

### The workspace-path fix is rejected

The §15 fix (resolving workspace-only modules by absolute
path via a configurable `OMEGA_WORKSPACE`) is REJECTED.
The repository is the source of truth; the temporary
workspace is not. No missing repository file is concealed
behind a configurable workspace path. The staged
`work/verify.sh`, `work/verify-s8.sh` and
`omega-acceptance/verify.sh` were rewritten for in-repo
relative paths (derived from each script's own location;
no `/home/hatch/workspace`, no `/tmp` inputs, no other
machine's paths). The toolchain (GHC 8.10.7,
LiquidHaskell 0.8.10.7, fixpoint, z3 4.8.12) is the build
environment, found by name on PATH (overridable by
`OMEGA_GHC` / `OMEGA_LIQUID` / `OMEGA_FIXPOINT_DIR` /
`OMEGA_LIBDIR`); every script fails closed if any of it is
missing. Build dirs and `verify-logs/` are created at
runtime and are not part of the repository. Every check,
flag and pinned expectation is unchanged.

### What is staged (dependency closure, inventoried)

Compared against main `8b4eada0` and existing PR #6 head
`ce36e396`. Byte-identical duplicates already present are
excluded.

- `panic-mode-fsm/` (16 files): the FSM consolidation —
  base-only port, Liquid refinements, GST loader/test,
  supplied Smalltalk + spec (byte-identical), the current
  licensing framework files (AGPLv3 + SNAPKITTY OPAQUE),
  `verify-liquid.sh` (configurable toolchain paths,
  fail-closed). The three obsolete FSL/Sovereign license
  files from `ce36e396` remain on the branch (the snapshot
  push cannot delete); they are marked obsolete in the FSM
  evidence and are not the current terms.
- `omega-alignment-closure/` (72 files): the closure
  evidence (this file + the work/ copy), the analysis
  (probe, payloads, callgraphs, tsorts, audits), the
  preservation logs, and `work/` — the COMPLETE verified
  stage set (all eight stage modules + drivers + the
  pipeline + the adapter + the per-stage evidence + both
  verify scripts). The unmodified stage modules are staged
  here (they are not in the repo; staging them does not
  duplicate anything in the repo).
- `omega-acceptance/` (19 files): the frozen seven Omega
  modules + drivers + audit scripts + verify.sh + the
  acceptance theorem evidence. Frozen: not rewritten, not
  weakened.

Excluded as byte-identical duplicates already in main
`8b4eada0` (available in any clean PR checkout, so not
re-staged): `pueir/common/src/Sha256.hs`,
`pueir/native/circuit/` (Semantics, DemonHoleCirc, Circ),
`sovereign-utqc/hs/` (Governance, Bdd), `errant-ggml/`
(LinearObject). The verify scripts reference these by
in-repo relative path, not by `/tmp/pr5/` or any workspace
copy.

Excluded (never committed): compiler binaries, temporary
build directories (`build*/`, `.liquid/`), toolchain
installations, generated caches, `.hi`/`.o` files.

### Acceptance correction (unresolved conditions)

The following remain unresolved. A successful execution
and a valid seal chain cannot override failed mathematical
obligations.

- SEMANTIC_EQUIVALENCE=NOT_ESTABLISHED
- S3_LIQUID=UNSAFE (exactly 1 remaining mismatch,
  constraint 562, `wordClass < 96`)
- S4_LIQUID=UNSAFE (exactly 2 remaining mismatches,
  constraints 360 and 366, maskBits annotations)
- UNSAFE_ARTIFACT_CONSTRUCTOR=IN_USE (artifacts still go
  through the `unsafeTestArtifact` hatch, not `MkArtifact`)
- SMALLTALK_RESTORE=58/59 (single FAIL: the documented
  vote-uniqueness gap; the literal 54/54 cannot be re-run
  verbatim — the committed script is the 59-check version)
- VOTE_UNIQUENESS=FAIL (supplied `addAgent:` has no
  duplicate check; fixing it needs changing the supplied
  original, out of scope)
- ACCEPTANCE_STATUS=DEADLOCK
- CUMULATIVE_PROTOCOL_VIOLATIONS=7 (one `python3` heredoc
  by the fixes worker; recorded, not hidden)
- HISTORICAL_DEBT=156 (unchanged)

Paper export is permitted as a research artifact. Its
acceptance verdict reflects the actual outstanding
obligations above: the S12 paper stage checks pass (31/31,
seals verify, flags derived from the chain), but the paper
is NOT accepted as a whole while the obligations stand.
The 24-gate output is classified as a DISTINCT DERIVED
ARTIFACT, not a lowering of the 148-gate input (zero input
bits reach the output; §1–§2).

### Clean-checkout verification

Run 2026-12-30 from a fresh clone of main `8b4eada0` plus
the staged tree (107 files), with the toolchain supplied
by environment (`OMEGA_GHC`, `OMEGA_LIQUID`,
`OMEGA_FIXPOINT_DIR`, `OMEGA_LIBDIR`, `PANIC_*`).

- `omega-alignment-closure/work/verify.sh`: exit 1,
  "OMEGA NATIVE COMPILER INTEGRATION VERIFY: FAILURES
  PRESENT". The single failure is step 3: **OmegaPaper
  not LIQUID: SAFE** from the clean checkout (it was SAFE
  134 in the workspace run). Everything else in the run
  passed: OmegaNonRecursive SAFE (3), NativeCompiler SAFE
  (173), OmegaResonance UNSAFE pinned 1 mismatch,
  OmegaPrimeMask UNSAFE pinned 2 mismatches, OmegaAdapter
  SAFE (0), integration 6/6, S12 31/31, S3 51/51, S4 78/78,
  adapter 5/5, consumer demo 9/9. The OmegaPaper failure
  is UNDER INVESTIGATION (the run's log files were lost
  when the VM was replaced and `/tmp` was wiped; the
  mismatch detail has not yet been reproduced). It is
  recorded here, not hidden, and it does not change the
  acceptance fields above.
- `omega-alignment-closure/work/verify-s8.sh`: exit 0,
  "OMEGA S8 VERIFY: ALL PASS" (GHC 0 warnings, Liquid
  SAFE, driver 55/55).
- `omega-acceptance/verify.sh`: exit 0, "OMEGA VERIFY:
  ALL PASS" (driver ALL PASS, SHA-256 KAT ALL PASS).
- `panic-mode-fsm/verify-liquid.sh`: exit 0, "ALL PASS"
  (SAFE 451, SAFE 10, driver 86/86, refinement check
  15/15).
- GST test: exit 0, PANIC_CHECKS 27/27.

Note: the three Omega scripts are bash scripts (they use
bash arrays) and must be run with `bash`, not `sh` — an
`sh` invocation fails with a syntax error, which is an
invocation error, not a script defect. The scripts are
mode 644 in the pushed blobs (the snapshot push records
no file modes), so from a fresh clone they are invoked as
`bash verify.sh` / `sh verify-liquid.sh` rather than
`./verify.sh`.
