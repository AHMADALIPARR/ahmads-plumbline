# VORTEX → Ω acceptance binding

Binds native Vortex (SNAKLTALK / GNU Smalltalk) execution evidence
into the existing Ω acceptance interface — WITHOUT modifying any Ω
module, `verify.sh`, or the Ω acceptance theorem file, and WITHOUT
claiming Ω acceptance. The Ω side is the other chat's live work
(stage completion in progress); this record only CITES it.

## The Ω interface (cited, not modified)

- Interface: `sedp-006-execution/omega-acceptance/verify.sh`
  (8 numbered checks; exits 0 only if every check produces its
  expected outcome) and the evidence record
  `OMEGA-ACCEPTANCE-THEOREM-2026-12-30.txt`.
- Cited Ω state, as recorded 2026-12-30 21:06 PST (other chat):
  `verify.sh` exits 0, "OMEGA VERIFY: ALL PASS";
  OMEGA_CORE_THEOREM=LIQUID: SAFE (3 constraints);
  OMEGA_RELEASE_THEOREM=LIQUID: SAFE (3 constraints);
  EXHAUSTIVE_COMBINATIONS=4096, EXHAUSTIVE_ACCEPTED=1,
  EXHAUSTIVE_REJECTED=4095;
  COMPILE_OMEGA_STAGES_WIRED=S7,S9,S10,S11;
  COMPILE_OMEGA_STAGES_UNIMPLEMENTED=S1,S2,S3,S4,S5,S6,S8,S12;
  ACCEPTANCE_STATUS=DEADLOCK.
- The Ω driver already includes `errant-ggml` on its GHC `-i`
  path (verify.sh step 1), so Vortex-side evidence modules are
  visible to the Ω build without any Ω-side change. No Vortex
  Haskell module is added here: the binding is evidence linkage,
  not a compiler stage, and the Ω driver is the other chat's
  frozen work.

## The Vortex evidence (bound in)

- Baseline: SNAKLTALK_CHECKS=38/38, exit 0 (GNU Smalltalk 3.2.5).
- Restore: RESTORE_CHECKS=58/59, exit 1 — the single failure is
  the duplicate-vote uniqueness gap (see below), not a restore
  failure. The prior 54/54 run stands in its own evidence file.
- Original source unchanged: snakltalk.st SHA-256
  `80f38db7a4979ad1dde66e899b8477c512b7e002952c9529acf63651db9a034a`.
- Checkpoint manifest: `checkpoint-manifest.md` (4 preserved
  images, SHA-256 anchored; verified by
  `vortex-omega-binding-check.sh`).
- Stale epoch capabilities rejected: 4/4 (consumed reuse,
  transferred, forged, unconsumed epoch-1 cap-r after revocation).
- Voter eligibility/membership: verified (capability-based vote;
  non-members excluded; tally total = member count).
- Vote uniqueness: NOT guaranteed — `VortexCivilization>>addAgent:`
  (supplied code) has no duplicate check; adding agent-2 twice
  counts it twice (tally 2→3 for). Outstanding integrity gap;
  fixing it requires changing the supplied original, which is out
  of scope for this consolidation.
- State machine: `#completed` (no pending goals) is now distinct
  from `#deadlock` (pending goal, no authorizing capability) in
  `runInferenceCycle` itself.
- Image growth: investigated; self-limiting ~2× per generation
  (dead ByteArray, collected at load); live heap stable ~3.06 MB.

## Binding rule

Vortex evidence bears on the trustworthiness of the native
execution environment (the world the compiler runs in), NOT on
any Ω stage predicate V_i (S1–S12). It satisfies NO V_i, changes
NO Ω field, and does NOT lift ACCEPTANCE_STATUS. The binding is a
machine-checkable citation: the checker below verifies the
manifest hashes, the existence of the Vortex evidence, and that
the cited Ω fields are still present in the Ω record. If the Ω
record moves on (stage completion changes the fields), the
checker reports DRIFT and this binding must be re-issued —
it does not silently carry forward.

## Machine-checkable fields

- VORTEX_BASELINE_CHECKS=38/38
- VORTEX_RESTORE_CHECKS=58/59
- VORTEX_RESTORE_KNOWN_GAP=duplicate-vote-uniqueness
- VORTEX_ORIGINAL_SOURCE_UNCHANGED=YES
- VORTEX_STALE_EPOCH_CAPS_REJECTED=4/4
- VORTEX_VOTER_ELIGIBILITY=VERIFIED
- VORTEX_VOTER_MEMBERSHIP=VERIFIED
- VORTEX_VOTE_UNIQUENESS=GAP (supplied addAgent: allows duplicates)
- VORTEX_STATE_MACHINE_COMPLETED_VS_DEADLOCK=DISTINCT
- VORTEX_IMAGE_GROWTH=INVESTIGATED (self-limiting, ~2x, live heap stable)
- OMEGA_CITED_VERIFY=ALL PASS (2026-12-30 21:06 PST)
- OMEGA_CITED_UNIMPLEMENTED=S1,S2,S3,S4,S5,S6,S8,S12
- OMEGA_CITED_ACCEPTANCE_STATUS=DEADLOCK
- BINDING_CLAIM=NONE (Vortex evidence is not Omega acceptance)
- ACCEPTANCE_STATUS=DEADLOCK
