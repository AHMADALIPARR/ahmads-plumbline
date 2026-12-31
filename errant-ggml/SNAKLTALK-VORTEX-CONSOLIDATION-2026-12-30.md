# SNAKLTALK — VORTEX Native World Consolidation

Date: 2026-12-30 (evening, PST). Runtime: GNU Smalltalk 3.2.5.
All commands run from `sedp-006-execution/errant-ggml/` unless noted.
No Python. No duplicate runtime. No duplicate kernel. No new
application dependencies. No push or merge by this work (the
consolidation artifacts are offered for PR #5, not pushed).
Supplied `snakltalk.st` untouched throughout.

## Preserved baselines

- BASELINE_CHECKS=38/38 (re-run 2026-12-30 21:38 PST, exit 0, log
  `/tmp/gst-consolidation-baseline.log`). The run's cycle-3 check
  now expects `#completed` (check 4 below); the count is unchanged.
- RESTORE_CHECKS=54/54 (prior run, 2026-12-30 21:24 PST, in
  `SNAKLTALK-IMAGE-RESTORATION-2026-12-30.md`) — preserved as the
  record of that run. The consolidated restore below is a
  stricter run with its own count (58/59); it does not replace
  the 54/54 evidence.
- ORIGINAL_SOURCE_UNCHANGED=YES — snakltalk.st SHA-256
  `80f38db7a4979ad1dde66e899b8477c512b7e002952c9529acf63651db9a034a`
  (647 lines), verified before and after this work.
- NATIVE_IMAGE_RESTORE=YES, RESUMED_EXECUTION=YES,
  SECOND_CHECKPOINT=YES, WORM_CHAIN_CONTINUITY=YES,
  ORPHAN_PROCESSES=0 (re-verified in the consolidated run).

## 1. External image-hash authentication before loading

`snakltalk-restore.sh` authenticates with `sha256sum` BEFORE any
Smalltalk code loads: it compares the image against the trusted
hash file, refuses on mismatch (exit 1, gst never invoked), and
runs `gst -I <image> -f <script> < /dev/null` only on a match
(timeout 600 s backstop; gst's exit code propagates).

Demonstrated (logs `/tmp/driver-refusal.log`,
`/tmp/driver-wronghash.log`):
- Tampered copy (1 byte flipped at offset 2000): expected
  `88541d2c…`, actual `592290d6…` → HASH MISMATCH, refused, exit 1.
- Correct image, wrong hash file (all zeros): refused, exit 1.
- Correct image + correct hash: match → loaded (consolidated
  restore below).

The internal (in-process) digest re-check in the restore script
is retained as a second layer; the driver is now the gate.

## 2. All stale epoch capabilities rejected, including unconsumed

The prior restore kept the unconsumed epoch-1 cap-r. The
consolidated restore revokes EVERY pre-restore capability on the
epoch advance (consumed and unconsumed alike) and verifies each
rejection. Stale rejections in the consolidated run (4/4):
- consumed cap-o reuse (use-after-consume),
- agent-1's cap-observe executed by agent-2 (transferred / not held),
- a forged never-granted cap (not held),
- unconsumed epoch-1 cap-r after revocation (not held).
Fresh epoch-2 caps (observe, sealState, actVerifyChain) are then
granted by the civilization; the resumed cycle uses only those.
Agent holds 0 caps between revocation and re-grant (verified).

## 3. Voter eligibility, membership, vote uniqueness

Probed on the restored image first (`/tmp/probe-vote.log`), then
in the consolidated restore:
- **Eligibility (verified):** voting is capability-based
  (`VortexAgent>>vote:` returns `#for` only when a held cap
  authorizes the proposal). agent-2 votes #for on #observe and
  #sealState; agent-3 (member, no capability) votes #against.
- **Membership (verified):** only `civ agents` vote. Members were
  2 (agent-1, agent-2), then 3 after agent-3 joined; the tally
  total equaled the member count in every measurement (2 for,
  1 against, total 3 = members 3). The outsider is not a member
  and is never counted.
- **Uniqueness (GAP — finding, not a pass):**
  `VortexCivilization>>addAgent:` (supplied code, snakltalk.st)
  has no duplicate check: `agents add: anAgent` unconditionally.
  Adding agent-2 a second time raised members 3→4 and the tally
  2→3 for (total 4 = members 4) — agent-2 voted twice. The
  consolidated restore's check
  'duplicate addAgent: rejected (vote uniqueness)' FAILS, as
  documented in the script. Fixing it requires changing the
  supplied original, which is out of scope for this
  consolidation; the gap is recorded here and in the Ω binding
  as VORTEX_VOTE_UNIQUENESS=GAP. The vote outcome in the probe
  did not flip (3 for > 1 against), but the tally is corrupted
  by the duplicate — the finding stands on the count, not the
  outcome.

## 4. COMPLETED vs DEADLOCK in the actual state machine

`VortexAgent>>runInferenceCycle` (vortex file) previously returned
`#deadlock` for both terminal states. It now returns:
- `#completed` when no goal is pending (goals exhausted — the
  agent's work is done);
- `#deadlock` only when a goal is pending but no held capability
  authorizes its action.
The test's cycle-3 expectation was updated to `#completed`
(`snakltalk-test.st`, Bot's file; the supplied file is untouched)
and the restore script's section 12 expects the two distinct
verdicts. Verified in the consolidated run: the post-resumption
cycle returns `#completed` (0 outstanding goals); fresh agent-3
(pending `#observe`, no capability) returns `#deadlock`
(1 outstanding goal). The distinction is now in the state
machine's own verdicts, not in a post-hoc count.

## 5. Checkpoint image growth (investigated, no semantic change)

Delegated investigation (read-only, /tmp copies, verified hashes).
Measured per generation:
- epoch-1: 3,088,312 bytes (SHA-256 a6aeec7b…f81).
- epoch-2: 6,171,992 bytes (SHA-256 7f7e180b…ff65) — ~2.00×.
- epoch-3 (probe): 3,068,304 bytes — back to baseline.
- Immediate snapshot after loading epoch-2: 3,058,736 bytes.
Heap census of restored epoch-2: VortexAgent=3,
VortexCivilization=1, KernelCap=8, Tensor=0, WormChain=4,
SealedImage=0, Seal=0, Dictionary=23, OrderedCollection=40,
ByteArray=30, String=6,493 (131,850 bytes total — not the driver).
The smoking gun: exactly one ByteArray >1 MB, of 3,088,312 bytes
— exactly epoch-1's file size. `SealedImage>>sealImageTo:` reads
the just-saved image file into a ByteArray to SHA-256 it; during
the restore run the resumed cycle's `saveCheckpoint` did this for
the ~3.09 MB epoch-2 file, leaving a dead 3.09 MB ByteArray in the
heap, and the explicit `saveCheckpoint` snapshotted while it was
still uncollected. Epoch-2 = live heap (~3.06 MB) + dead copy
(~3.09 MB). The garbage is collected at image load (the
first-statement snapshot is already ~3.06 MB), so each generation
self-limits at ~2× baseline and never compounds. GC availability
in GST 3.2.5 (via `respondsTo:`): `ObjectMemory gc`, `fullGC`,
`collectGarbage`, `Smalltalk garbageCollect` do NOT exist;
`scavenge` and `compact` exist (scavenge changed a snapshot by
+8 bytes — noise). No persistent semantics were changed; no
action is required to stop the growth. (One probe-window
observation: the durable directory changed mid-probe because the
parent chat's own baseline re-run was in flight — an
intermediate save, not foreign work; the probe's measurements
were made on hash-verified copies and stand.)

## 6. Durable storage with trusted manifest anchors

Preserved copies in `errant-ggml/checkpoints/` (goal workspace,
durable across VM replacement), each verified by `sha256sum`:
- epoch-1 a6aeec7b (3,088,312), epoch-2 7f7e180b (6,171,992) —
  the 54/54 run's images.
- epoch-1 88541d2c (3,088,384), epoch-2 b2bde20e (6,172,120) —
  the consolidated run's images.
`checkpoint-manifest.md` anchors all four (SHA-256, size, epoch,
agent, source run) with a `checkpoint-manifest.sha256` sidecar.
Working copies in `errant-ggml/` are overwritten by re-runs; the
preserved copies are the durable record. The `.im` binaries are
NOT committed to the repo; the manifest (text) is the artifact
offered for PR #5. Restore only through `snakltalk-restore.sh`.

## 7. Ω acceptance binding

`vortex-omega-binding.md` binds the Vortex evidence into the Ω
acceptance interface by citation — no Ω module, `verify.sh`, or
Ω theorem file was modified (the Ω side is the other chat's
frozen live work). Cited Ω state (2026-12-30 21:06 PST):
verify.sh ALL PASS; OMEGA_CORE_THEOREM=LIQUID: SAFE;
EXHAUSTIVE 4096/1/4095; wired S7,S9,S10,S11; unimplemented
S1,S2,S3,S4,S5,S6,S8,S12; ACCEPTANCE_STATUS=DEADLOCK. The Ω
driver already includes `errant-ggml` on its GHC `-i` path, so
Vortex evidence is visible to the Ω build without an Ω-side
change; no Vortex Haskell module was added (the binding is
evidence linkage, not a compiler stage). Binding rule: Vortex
evidence bears on the native execution environment's
trustworthiness and satisfies NO Ω stage predicate V_i; it
changes no Ω field and does not lift ACCEPTANCE_STATUS.
`vortex-omega-binding-check.sh` verifies the manifest hashes,
the evidence files, and the cited Ω fields (exit 0 = holds,
1 = Vortex side broken, 2 = Ω drift — re-issue the binding).
**Native image restoration is NOT proof of full Ω compiler
acceptance.** All eight Ω stages (S1–S6, S8, S12) and the
historical obligations (debt 156, CNOT general entanglement,
geometry, exact-algebra formal discharge) remain outstanding.

## Consolidated restore run

Driver: `./snakltalk-restore.sh` (external auth: expected =
actual = `88541d2c…`, match → loaded). Log
`/tmp/gst-consolidation-restore.log`. **RESTORE_CHECKS: 58/59,
exit 1.** The single failure is the duplicate-vote uniqueness
gap (§3 above) — documented, not a restore failure. All other
58 checks pass, including: identity, knowledge 2, goals 0
outstanding, evidence 2, government, digest exact, WORM verify,
4/4 stale rejections, epoch advance to 2, resumed cycle
#continue (knowledge/evidence 2→3), second checkpoint
epoch-2 image `b2bde20e…` (6,172,120 bytes, previousSeal
linked, digest = seal), #completed vs #deadlock distinct,
eligibility + tally checks. 0 orphan processes.

## Report fields

- SMALLTALK_NATIVE_EXECUTION=PASS (38/38)
- REGRESSION_CHECKS=38/38
- ORIGINAL_SOURCE_UNCHANGED=YES
- CONSOLIDATED_RESTORE_CHECKS=58/59 (1 known gap: vote uniqueness)
- EXTERNAL_HASH_AUTHENTICATION=YES (driver refuses on mismatch, 2/2 demos)
- STALE_EPOCH_CAPABILITIES_REJECTED=4/4 (incl. unconsumed)
- VOTER_ELIGIBILITY=VERIFIED
- VOTER_MEMBERSHIP=VERIFIED
- VOTE_UNIQUENESS=GAP (supplied addAgent: allows duplicates)
- STATE_MACHINE_COMPLETED_VS_DEADLOCK=DISTINCT (verdicts)
- IMAGE_GROWTH=INVESTIGATED (self-limiting ~2x, live heap stable)
- CHECKPOINT_MANIFEST=YES (4 images anchored, sidecar SHA-256)
- OMEGA_BINDING=YES (citation binding, checker runnable; no Omega code touched)
- OMEGA_ACCEPTANCE=NOT CLAIMED (8 stages outstanding)
- ORPHAN_PROCESSES=0
- ACCEPTANCE_STATUS=DEADLOCK
