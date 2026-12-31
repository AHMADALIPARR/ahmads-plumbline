# Ω ALIGNMENT CLOSURE — FIXES (items 4, 5, 6, 7)
Evidence record — 2026-12-30 (work done 2026-12-31 06:04–06:30 UTC)
Workspace: `~/workspace/goals/ahmad-s-plumbline-native-symbolic-engine-recovery-2/sedp-006-execution/omega-alignment-closure/work/`
Status: ACCEPTANCE_STATUS=DEADLOCK (unchanged). HISTORICAL_DEBT=156 (unchanged).
No push, no merge, no repo edit by this work. No new compiler, no new
PUEIR version, no duplicate implementations. No Python in any delivered
code; one protocol violation is recorded in §8 (a python3 text-edit
invocation by this worker — count is now 7, was 6).

All changes are in `omega-alignment-closure/work/` only. The frozen
`omega-acceptance/` modules and `omega-native-compiler/` were NOT
modified (verified: no `.hs` file in either directory modified by
this work; the frozen verify.sh re-run below passes unchanged).

## 0. ARCHITECTURAL BOUNDARY (Ahmad, 2026-12-30 22:04 PST)

The panic-mode FSM belongs in the persistent world controller,
outside the nonrecursive Ω compiler DAG. Verified facts, read from
`~/workspace/ahmads-plumbline-panic-pr6/panic-mode-fsm/StateMachine.hs`:

- Line 181: `drain m = foldl step (m { machineBuffer = [] }) (machineBuffer m)`
  — drain invokes step through a fold.
- Line 201 (inside `step`): `then drain m'` — step calls drain.

That is an indirect recursive call relationship (bounded in practice:
the buffer holds no SYNC, so a drain cannot re-enter itself). Per
Ahmad's ruling it belongs in the persistent world controller, not in
the Ω DAG. This closure respects the boundary: no FSM code is
imported, no shared driver or combined recursion audit merges the
FSM's step/drain cycle into the Ω compiler's acyclicity accounting,
no FSM file was changed, no Liquid refinements were added for it
(that is separate pre-merge work for PR #6 in the main chat). Ω
determines whether computation is lawful; the Plumbline FSM
determines whether the world is stable enough to continue computing.
The boundary is also recorded in the adapter module header
(`OmegaAdapter.hs`).

## 1. ITEM 4 — ADAPTER: runPipeline THROUGH THE CANONICAL INTERFACE

### Mechanism (new files, work/ only)

- `OmegaAdapter.hs` (new): `compileOmegaNative :: Artifact 'Raw -> Either
  StageError (Artifact 'Exported)` — the same type as frozen
  `compileOmega`, backed by `compileNative` / `runPipeline`. It does
  NOT change `compileOmega`, does NOT copy or rewrite any frozen
  module, does NOT create a duplicate compiler.
- `frozenCompileOmegaStopsAtS1 :: Artifact 'Raw -> Bool` — asserts the
  frozen pipeline still returns `Left (StageUnimplemented _)`; the
  frozen state is preserved.
- `frozenStagesAgree :: PipelineResult -> Bool` — re-runs the frozen
  wired stage functions (S7 `bddEquivalence`, S9 `linearCheck`, S10
  `wormSeal`, S11 `agentGovernance`) on the pipeline's own recorded
  intermediate payloads and checks their outputs are identical to the
  pipeline's recorded outputs. S9's input is the chain-wrapped
  Quantum payload, reconstructed exactly as the pipeline builds it
  (first 8 seals of the integration chain over the recorded S1–S8
  payloads). Position is by pattern match on the 12 payloads, not
  `(!!)` — Liquid cannot prove the index bounds otherwise (see §5).
- `OmegaAdapterDriver.hs` (new): 5 checks — frozen stops at S1;
  `compileOmegaNative` succeeds and its Exported payload is identical
  to `runPipeline`'s; frozen stages agree; garbage Raw is rejected
  (Left); the adapter's paper decodes, seal-verifies, and is ACCEPTED
  with the chain-verified scope.

### Limitation (stated plainly, unchanged)

MkArtifact is private to OmegaCompiler, so the pipeline's artifacts
are still built through the `unsafeTestArtifact` hatch, not
MkArtifact. The adapter does not change that and does not claim
otherwise. Its authority is the frozen GADT types plus the
frozen-stage agreement check. Moving the stages into OmegaCompiler
so they run under MkArtifact remains outstanding work for the
compiler owner.

### Verification

- Frozen `omega-acceptance/verify.sh` re-run in place: **exit 0,
  "OMEGA VERIFY: ALL PASS"** (log `/tmp/closure-frozen-verify-final.log`).
- Liquid on frozen `OmegaNonRecursive.hs`: **LIQUID: SAFE (3 constraints
  checked), exit 0** — OMEGA_CORE_THEOREM=SAFE, OMEGA_RELEASE_THEOREM=SAFE
  (both still SAFE, same count as before).
- Adapter driver: **5/5 PASS, exit 0**, GHC build 0 warnings.
- Liquid on `OmegaAdapter.hs` (module-only, --no-check-imports):
  **LIQUID: SAFE (0 constraints checked), exit 0** — the module carries
  no refinement annotations; 0 constraints means no checkable
  constraints were generated, reported exactly, not overclaimed.

## 2. ITEM 5 — EVIDENCE-CARRYING: S1–S8 FLAGS FROM A VERIFIED CHAIN

### Mechanism

The S1–S8 seal chain is carried in the Quantum payload through frozen
S9/S10/S11, which pass payloads unchanged. No frozen module changed.

- `NativeCompiler.hs` (copy): `wrapEvidenceChain :: [StageSeal] -> String
  -> String` — `"EVIDENCE-CHAIN:" ++ encodeField (encodeEvidenceChain
  seals) ++ circ`. In `runPipeline`, after S8 produces the Quantum
  artifact, the chain is built from the 8 recorded stage outputs
  (`buildSealChain` over the S1–S8 payloads — the same seals as the
  first 8 of the integration chain) and the WRAPPED payload is fed to
  S9. The S8 StageOut records the unwrapped Circ payload (the true S8
  output); the S9 StageOut records the wrapped payload it received.
- `OmegaPaper.hs` (copy): `evidenceChainMarker`, `encodeEvidenceChain`,
  `decodeEvidenceChain`, `splitEvidenceChain`, `chainFlags`,
  `chainStageFlags` (all exported). The chain is 8 seals x 7
  length-prefixed fields (stage id, prev, artifact, evidence, policy,
  world, hash — the OmegaSeal canonical framing). `chainFlags` returns
  all-False unless: exactly 8 seals, first seal chained from genesis,
  `verifyChain` passes (every seal by recomputation, links, ids +1),
  and the S8 seal's artifact IS the circuit payload that follows;
  otherwise each flag is `verifySeal s && sealStageId s == i` for its
  own seal. `paperStage` splits the chain out of the inner payload
  (malformed chain → Left, no paper), parses the circuit from the
  unwrapped payload, and derives the 11 flags from the chain
  (`chainStageFlags`) when one is carried, else from `stageFlags`
  (no-chain path, unchanged). A well-formed chain that does not verify
  yields a NOT-ACCEPTED paper, never ACCEPTED. No flag is ever set
  True without its seal verifying. `stageFlags` / `coreVerdict` /
  `releaseVerdict` / `omegaRelease` are untouched; no refinement was
  weakened.
- `NativeCompilerDriver.hs` (copy): S12 check now expects ACCEPTED;
  new checks that the S9 payload carries the 8-seal chain, that the
  embedded chain agrees with the driver's own chain (first 8 seals),
  and that all 8 chain flags are True; two new controls (section 5):
  a tampered S8 seal artifact (re-sealed through frozen S10/S11)
  yields NOT-ACCEPTED (never ACCEPTED) with a still-valid paper seal,
  and a malformed chain field yields no paper (Left).

### Verification

- Integration driver: **6/6 PASS, exit 0** (was 6/6 with the old
  NOT-ACCEPTED expectation; the paper verdict is now ACCEPTED).
- S12 driver: **31/31 PASS, exit 0** — the no-chain path is unchanged:
  same PAPER-SEAL `86034416bc35ff81266942fcdf47a3f46972df5a6a445df2b23df97c0dc2e47f`
  and S10-SEAL `1ea83d367b210e87a2e6b2b06a26c922f4a0963877f01974cceda6f3463f8cf6`
  as the S12 worker reported.
- Paper verdict on the full DemonHole N=4 run: **RELEASE: ACCEPTED**.
  Reason: "core && paper: all 11 stages evidenced (S1-S8 by the
  verified seal chain carried in the Governed payload, S9-S11
  verified at S12) and paper sealed."
- Seal values (this run, DemonHole N=4, 148 gates, 13 qubits, 24 gates):
  chain head S1 `20c94d29470a8225e9cb93d06d8aa1f32b2ab895565c1de7e73ffead5658bb83`
  (unchanged); chain tail S12 `ac4e78f7013fcad459e1b03cdcbb3b47681220b743894814d1256b342ab91f8e`;
  S10 embedded `59aabbbabadfc3261e4b60368a2c893b5aee56858677e7df812ce88b3bdff4f7`;
  paper seal `b2bb64f53339320ee6461653267847fe1059799389fb96a345fdb0682064a7e3`.
- Liquid on `OmegaPaper.hs` (modified, --no-termination):
  **LIQUID: SAFE (134 constraints checked), exit 0** (was 114; +20
  from the chain code; the 1788 line in one run is the imported
  OmegaQuantum module, unchanged).
- Liquid on `NativeCompiler.hs` (modified, module-only):
  **LIQUID: SAFE (173 constraints checked), exit 0** (was 158).
- Failure injection still 12/12; determinism still bit-identical
  across two runs; consumer demo still 9/9 (see §7).

## 3. ITEM 6 — S3 RATIONAL REPRESENTATION: EXACT INTEGER PAIRS

### Mechanism (`OmegaResonance.hs` copy + driver + `NativeCompiler.hs` copy)

Rational does not appear in the module at all anymore. Exact
rationals are `QPair` integer pairs:

```haskell
data QPair = QPair { qpNum :: Integer, qpDen :: Integer }
{-@ data QPair = QPair { qpNum :: Integer, qpDen :: {v:Integer | v > 0} } @-}
```

- `mkQPair :: n:Integer -> d:{v:Integer | v > 0} -> {v:QPair | qpDen v > 0}`
  is the ONLY construction path: it normalizes by `gcd (|n|, d)`,
  with a guard (`g > 0 && g <= d`) that gives Liquid the facts for
  `d `div` g > 0`; a non-positive `d` defensively yields 0/1 (never
  taken by any caller). Denominator > 0 is the Liquid refinement;
  reduced/canonical form is enforced by construction and verified by
  execution (driver exact values, resEncode/resDecode round-trip,
  rejection of non-canonical encodings like `4/2`).
- `qAdd/qSub/qNeg/qMul` are exact QPair arithmetic; `phiAdd/phiSub/
  phiNeg/phiMul/phiScale/phiPower/phiApprox/phiShadow/phiNorm` are
  rewritten on QPair (same formulas, same values: TRS still exactly
  872/5 φ + 534/5, norm still exactly -1916/5). `biases` are QPair
  literals; `parseQPairStrict` replaces `parseRationalStrict`
  (same canonical check, now `d <= 0` rejected so Liquid sees
  `d > 0`); `resEncode/resDecode` render/parse `num/den` from the
  pair. The payload encoding is unchanged (`R:<word>:<a>/<b>:approx=<dec>`).
- `OmegaResonanceDriver.hs`: expected values rebuilt with `mkQPair`
  (local helper `q`); `fromRational` uses replaced by `qApprox`.
- `NativeCompiler.hs`: `showRational` → `showQPair` (renders
  `qpNum/qpDen`); `adaptResonance` unchanged in behavior (S4 short
  form strings identical).

### Verification

- S3 driver: **51/51 PASS, exit 0**, GHC build 0 warnings.
- Liquid on `OmegaResonance.hs`: **ERROR → UNSAFE**. The Rational-sort
  elaboration error is GONE (`The sort (GHC.Real.Ratio int) is not
  numeric` no longer occurs). Current verdict: **LIQUID: UNSAFE,
  exit 1, exactly 1 failing constraint** (constraint id 562,
  `OmegaResonance.hs:434`, `wordClass`).
- The 6 other constraints that surfaced once the elaboration error
  lifted were all fixed without weakening: `parseQPairStrict` den>0
  guard (203); literal modulus `144115188075855872` instead of
  `2 ^ (57 :: Integer)` so Liquid sees the modulus (551);
  explicit range checks in `resDecode` before `packWord`, returning
  packWord's own error strings (105, 103); `take 1 s /= "0"` instead
  of `head s` in `isDecimalText` (259); a provably-unreachable
  defensive guard in `wordPayload` (`w `shiftR` 7 < 2^57` for every
  Word64, so the branch never fires — no behavior change) (546).
- **Remaining (reported exactly, not resolved):** constraint 562,
  `wordClass :: ResonanceWord -> {c:Int | 0 <= c && c < 96}` — Liquid
  cannot prove `fromIntegral (w .&. 0x7F) < 96`. The upper half is
  FALSE for arbitrary bit patterns reachable through the exported
  constructor (class bits 96..127); the annotation is true only for
  valid words (every module constructor enforces class < 96). An
  experiment confirmed the split: a behavior-preserving guard
  discharges the lower half (`0 <= c`) and the failure moves to
  `c < 96` alone (constraint 563); the guard was reverted because it
  leaves the verdict UNSAFE anyway. Discharging `< 96` would require
  silently remapping invalid class bits (clamp/mod) or weakening the
  annotation — both refused. The projection stays the faithful Rust
  read (`class()` returns the raw 7 bits). This is a pre-existing
  latent constraint (never verified; previously masked by the
  Rational ERROR), outside the Rational representation.

## 4. ITEM 7 — S4 IMPORTED SHA256 REFINEMENT FAILURES: CAUSE FOUND

### What the prior record said vs what reproduces

The S4 evidence file claims the full-module run fails with "7 failing
constraints, ALL in the imported Sha256.hs". That does NOT reproduce.
Baseline re-runs on the unmodified copy (this closure, both flag sets):

- With `--no-termination`: **UNSAFE, exit 1, 5 mismatches, ALL in
  `OmegaPrimeMask.hs` itself** — constraints 313 (primeCSV `p64 !! k`),
  331 (maskProduct `p64 !! k`), 338 (emptyMaskValue), 339
  (fullMaskValue), 393 (primeValue `p64 !! k`). No Sha256.hs constraint
  appears (Liquid does not re-check imported module bodies in this
  configuration).
- Without `--no-termination`: **UNSAFE, exit 1, 4 mismatches** (338,
  339, 331, 393 — the primeCSV one, 313, appears only with
  --no-termination).
- `Sha256.hs` checked ALONE (module-only, --no-check-imports):
  **UNSAFE, exit 1, 5 mismatches** — constraint 156 (totality error on
  the non-exhaustive `[a0, b0, c0, d0, e0, f0, g0, h0v] = h` pattern in
  `compress`, lines 170–175) and constraints 228, 231, 234, 237
  (`schedule`'s `ws !! (i-2)/(i-7)/(i-15)/(i-16)`, lines 160–163:
  Liquid knows `i > 0` but not `i >= 16`, so it cannot prove the
  indices non-negative; `go` starts at `i = 16` but that invariant is
  not carried as a refinement).

### Fixes applied in the closure copy (in scope, no weakening)

- `p64` carries `{-@ p64 :: {v:[Integer] | len v == 64} @-}` — this
  discharges primeValue's `(!!)` bound (393): Liquid now knows the
  table length and the guard `0 <= k < 64` suffices.
- `maskProduct` and `primeCSV` iterate by zipping `[0..63]` with
  `p64` instead of indexing `p64 !! k` — discharges the
  fold/comprehension index bounds (331, 313). Same values, same
  driver results.
- `emptyMaskValue`/`fullMaskValue` are stated via a case on the
  constructor (same value). The measure variant was tried and
  REVERTED: `{-@ measure maskBits @-}` fails at elaboration in Liquid
  0.8.10.7 ("Bad Measure Specification", unbound symbol), and refined
  `emptyMask`/`fullMask` types naming `maskBits` fail the same way.

### Final state

- Liquid on `OmegaPrimeMask.hs`: **UNSAFE, exit 1, exactly 2 failing
  constraints** (360: `emptyMaskValue`, line 600; 366: `fullMaskValue`,
  line 607) — Liquid treats `maskBits` as uninterpreted and does not
  unfold the newtype projection. No other constraint fails, in either
  flag set. The invariants remain TRUE and execution-verified (driver
  checks diff:empty-mask-bits-0, diff:full-mask-bits-2^64-1,
  diff:stageMask-bits-2^25-1).
- S4 driver: **78/78 PASS, exit 0** (NEGATIVE_CONTROLS 10/10),
  GHC build 0 warnings.
- **Sha256.hs cause: OUT OF SCOPE, recorded as outstanding.** The 5
  failures above are in the shared PUEIR common module
  (`/home/hatch/tmp/pr5/pueir/common/src/Sha256.hs`), used by the
  frozen OmegaSeal. Fixing them would mean editing that shared file
  (outside this closure, affects frozen acceptance) or copying it
  into the closure workspace (a duplicate implementation, forbidden).
  A fix would need refinements on `schedule`'s `go` (carry `i >= 16`)
  and a totality fix for the `compress` pattern match — work for the
  PUEIR/Sha256 owner, not this closure. No constraint was weakened,
  suppressed, or assumed away to reach the current state.

## 5. FULL VERIFICATION (work/verify.sh, closure version)

`./verify.sh` in work/: **exit 0, "OMEGA NATIVE COMPILER INTEGRATION
VERIFY: ALL PASS"**. Steps: (0) z3 4.8.12; (1) GHC build -Wall 0
warnings; (2) Liquid frozen OmegaNonRecursive SAFE 3; (3) Liquid
OmegaPaper SAFE 134; (4) Liquid NativeCompiler SAFE 173 (module-only);
(5) Liquid OmegaResonance UNSAFE exit 1, exactly 1 mismatch (pinned
known-remaining, §3); (6) Liquid OmegaPrimeMask UNSAFE exit 1, exactly
2 mismatches (pinned known-remaining, §4); (7) Liquid OmegaAdapter
SAFE (0 constraints); (8) integration driver 6/6 PASS; (9) S12 driver
31/31 PASS; (10) S3 driver 51/51 PASS; (11) S4 driver 78/78 PASS;
(12) adapter driver 5/5 PASS; (13) consumer demo 9/9 PASS.

Frozen `omega-acceptance/verify.sh` re-run in place: **exit 0,
"OMEGA VERIFY: ALL PASS"**; OMEGA_CORE_THEOREM=SAFE,
OMEGA_RELEASE_THEOREM=SAFE (3 constraints each, re-verified).

## 6. FILES CHANGED (all in omega-alignment-closure/work/)

- `OmegaResonance.hs` — QPair rewrite (§3).
- `OmegaResonanceDriver.hs` — QPair expected values.
- `OmegaPrimeMask.hs` — p64 length refinement, zip iteration,
  constructor-case mask values, updated refinements comment (§4).
- `OmegaPaper.hs` — evidence-chain encode/decode/verify + paperStage
  uses chain flags (§2).
- `NativeCompiler.hs` — `showQPair`, chain wrap + embed between S8
  and S9 (§2, §3).
- `NativeCompilerDriver.hs` — ACCEPTED expectation, chain checks,
  two chain tamper controls (§2).
- `OmegaAdapter.hs` (new), `OmegaAdapterDriver.hs` (new) — item 4.
- `verify.sh` — closure steps (new Liquid steps, pinned S3/S4
  known-remaining outcomes, adapter + S3/S4 drivers).

Not changed: any file in `omega-acceptance/` or
`omega-native-compiler/`; the frozen `verify.sh`; the acceptance
theorem file; the seven Omega stage modules except as listed above
(OmegaResonance/OmegaPrimeMask/OmegaPaper copies only — the originals
in `omega-native-compiler/` are untouched); no repo file; no FSM file.

## 7. ACCOUNTING

- Paper verdict on the full run: ACCEPTED (chain-verified core).
  The paper is ACCEPTED only because each S1–S8 flag's seal verified
  by recomputation at S12; without a chain the verdict is still
  NOT-ACCEPTED (S12 driver B2, C4 unchanged).
- Frozen compileOmega still stops at S1 (StageUnimplemented).
- OMEGA_CORE_THEOREM=SAFE (3), OMEGA_RELEASE_THEOREM=SAFE (3).
- DUPLICATE_KERNELS=0. NEW_APPLICATION_DEPENDENCIES=0.
  UNAUTHORIZED_SOURCE_SUBSTITUTIONS=0. HISTORICAL_DEBT=156.
  ACCEPTANCE_STATUS=DEADLOCK (unchanged — this closure fixes the four
  items; it does not claim acceptance).
- No fabricated equivalence proofs. No weakened acceptance conditions.
  No weakened refinements (the one annotation that could not be
  discharged, S3 wordClass, was left failing rather than weakened
  or remapped).

## 8. PROTOCOL VIOLATION BY THIS WORKER (recorded plainly)

One `python3` invocation: a heredoc `python3 -` script used to apply
mechanical text replacements to `OmegaResonanceDriver.hs` (removing
the `Data.Ratio` import, rewriting `%`-literal expected values to
`mkQPair` calls). It had no repo effect and no Python is in any
delivered code, but it is a python3 invocation under the No Python
rule all the same. **CUMULATIVE_PROTOCOL_VIOLATIONS=7 (was 6).**
No further Python was used; all later edits were made with the file
tools and `sed`-free targeted edits.

## 9. WHAT IS NOT DONE (plainly stated)

- S3 Liquid is UNSAFE with 1 remaining constraint (wordClass `< 96`,
  §3) — a pre-existing bit-bound annotation, not the Rational
  representation.
- S4 Liquid is UNSAFE with 2 remaining constraints (empty/full mask
  values, §4) — Liquid's newtype-projection limitation.
- Sha256.hs is independently UNSAFE (5 constraints, §4) — out of
  scope for this closure, recorded as outstanding.
- Pipeline artifacts are still built through `unsafeTestArtifact`,
  not MkArtifact (item 4 limitation, §1).
- The FSM boundary (§0) is recorded, not enforced by code beyond the
  adapter importing nothing from the FSM.
- No push, no merge, no PR creation, no repo edit by this work.
