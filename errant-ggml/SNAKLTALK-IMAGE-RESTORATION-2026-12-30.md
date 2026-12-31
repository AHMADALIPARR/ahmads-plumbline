# SNAKLTALK — Native Image Restoration Closure

Date: 2026-12-30 (evening, PST). Runtime: GNU Smalltalk 3.2.5 (authentic
jammy .debs, installed 2026-12-30 20:22 PST). All commands run from
`sedp-006-execution/errant-ggml/` unless noted. No Python. No source
substitution. No duplicate runtime. No push or merge by this work
(the follow-up push to draft PR #5 is a separate, authorized step).

## 1. Baseline preserved

- Supplied `snakltalk.st` byte-for-byte, SHA-256
  `80f38db7a4979ad1dde66e899b8477c512b7e002952c9529acf63651db9a034a`
  (647 lines). Verified before and after this work.
- Regression run (loader, after the one fix below):
  `LANG=C.utf8 LC_ALL=C.utf8 gst snakltalk-gst-loader.st` →
  exit 0, **SNAKLTALK_CHECKS: 38/38**, 0 FAIL (log
  `/tmp/gst-restore-baseline2.log`).
- Image 1 saved by that run: `vortex-agent-2-epoch-1.im`,
  3,088,312 bytes, SHA-256
  `a6aeec7bb9ca1501b376d231092f2d82df4edadb75906a9fd69c8f1bbef05f81`
  (recorded in `expected-image-hash.txt`, 64 bytes, no trailing
  newline).

## 2. The one fix (in Bot's file only)

The first restore attempt failed 4/40 checks and then hit the 120 s
timeout. Root cause, found in the log: the resumed cycle's
`#verifyChain` action returns Boolean `true` (`wormChain verify`),
and `VortexAgent>>collectEvidence:for:` / `>>updateKnowledge:for:`
stored `aResult asString`. GST 3.2.5 has no `Object>>asString`
(`true asString` raises `doesNotUnderstand`); the 38/38 baseline
never exercised it because `#observe`/`#sealState` return
non-Booleans. Fix, in `snakltalk-vortex.st` only (supplied file
untouched):

- `SnaklCanonical class >> stringOf:` — strings pass through
  unchanged, anything else uses `printString` (universal in GST).
- `collectEvidence:for:` and `updateKnowledge:for:` use it.

Baseline re-run after the fix: 38/38, exit 0. The fix is a GST
dialect correction, not a semantic change (evidence strings for
String results are identical).

## 3. GST image semantics (probed, not assumed)

- `gst -I <image> -f <script> < /dev/null` is the authentic restore
  interface (`-I --image FILE`, `-f --file file`, per `gst --help`).
- Loading an image does NOT resume execution after
  `ObjectMemory snapshot:` in GST 3.2.5. Proved with a minimal
  probe: a save script writing markers to files before/after the
  snapshot — on restore, the after-snapshot marker is NOT
  re-created, while a `-f` script runs fresh against the loaded
  image (globals preserved: value 42). `ObjectMemory snapshot:`
  answers `false` on the saving process.
- The earlier `gst -I` hang was the interactive REPL waiting on
  stdin (no `-f` file, stdin left open). With `-f` and stdin from
  `/dev/null`, termination is deterministic via the script's
  `ObjectMemory quit:` (600 s timeout as a backstop; the run took
  ~5.5 min, dominated by pure-Smalltalk SHA-256 over multi-MB
  images).

## 4. Restoration run (fresh process)

Command:
`timeout 600 env LANG=C.utf8 LC_ALL=C.utf8 gst -I vortex-agent-2-epoch-1.im -f snakltalk-restore-check.st < /dev/null`
Log: `/tmp/gst-restore-run2.log`. **Exit 0, RESTORE_CHECKS: 54/54,
0 FAIL.**

What the 54 checks verified, in the restored process:

- **Objects present:** 3 VortexAgent instances (agent-2, agent-1,
  outsider), 1 civilization (test-civ), 6 KernelCap instances.
- **Identity:** agent-2, worldEpoch 1 (saved epoch), hat `test`,
  role `worker`.
- **Knowledge/goals/history:** knowledge size 2, goals 2 with 0
  outstanding, evidence size 2, reasoningTrace > 10 entries.
- **Government:** test-civ members = 2 (agent-1, agent-2);
  outsider NOT a member; civilization WORM chain verifies.
- **Digest:** recomputed SHA-256 of the image file inside the
  restored process = `a6aeec7b…f81`, exactly the trusted
  checkpoint hash from `expected-image-hash.txt`; no in-image seal
  equals the current hash (the file is the latest state).
- **WORM continuity:** agent WORM chain verifies, length > 0,
  lastSeal 64 hex.
- **Capabilities held:** cap-o (consumed), cap-s (consumed), cap-r
  (fresh) — exactly as the save run left them.
- **Stale rejected (3/3):** consumed cap-o reuse (use-after-consume),
  agent-1's cap-observe executed by agent-2 (transferred / not held),
  a forged never-granted cap (not held).
- **New epoch:** worldEpoch advanced to 2; the 2 consumed epoch-1
  caps revoked; fresh epoch-2 caps granted (observe, sealState,
  actVerifyChain); agent holds 4.
- **Resumed execution:** new goal `#verifyChain` added; cycle
  returns `#continue`; knowledge 2→3, evidence 2→3, goal completed.
- **Second checkpoint:** `vortex-agent-2-epoch-2.im`, 6,171,992
  bytes, SHA-256
  `7f7e180b9f528c039e45485197604f5cef05dc826ea7038c4feb71baa833ff65`
  (recomputed inside the script and cross-checked with `sha256sum`
  outside — exact match); worldEpoch 2; imageHash differs from
  image 1; previousSeal links the chain (equals the pre-save
  lastSeal); outstandingGoals 0; agent WORM chain verifies after.
- **Deadlock distinction (by code, not by label):**
  `runInferenceCycle` returns `#deadlock` in two cases — no pending
  goal, and no authorizing capability. After resumption, a further
  cycle returns `#deadlock` with 0 outstanding goals = COMPLETED.
  A fresh agent-3 with a pending `#observe` goal and no capability
  returns `#deadlock` with 1 outstanding goal = GENUINE deadlock.
  The verdict alone does not distinguish them; the outstanding-goal
  count does.
- **Government after restore:** civilization vote on `#observe`
  still decides (2 for, 1 against); its WORM chain verifies after.

## 5. Tampered images rejected before restoration

- Flipped byte (1 byte at offset 1000 of a copy): `gst -I` aborts
  during image load — exit 134 (SIGABRT), `gst: Aborted`, `Error
  occurred while not in byte code interpreter!!`, 0 probe lines
  (the restore script never ran). Log `/tmp/tamper-flip.log`.
- Truncated image (first 1,000,000 bytes): identical — exit 134,
  abort, 0 probe lines. Log `/tmp/tamper-trunc.log`.
- GST rejects corrupted images by aborting the load; no Smalltalk
  code from a tampered image executes. (Reported as observed: an
  abort, not a graceful message. No restored execution in either
  case.)

## 6. Orphan processes

`pgrep gst` after every run: none. ORPHAN_PROCESSES=0.

## 7. What is NOT claimed

- Image restore is verified for the VortexAgent checkpoint image
  under GST 3.2.5 only. The Poplog Lisp world restore is a separate
  mechanism (already verified: fresh-process `sysrestore`,
  epoch 1→2).
- The 6 MB epoch-2 image is a build artifact, not committed (like
  `world.img`); its SHA-256 is recorded above and in the checkpoint.
- The Ω Liquid Haskell verification work (other chat) is untouched
  by this work.

## Report fields

- SMALLTALK_NATIVE_EXECUTION=PASS
- REGRESSION_CHECKS=38/38
- ORIGINAL_SOURCE_UNCHANGED=YES (SHA-256 80f38db7…034a)
- IMAGE_SAVE_VERIFIED=YES (vortex-agent-2-epoch-1.im, 3,088,312 bytes, SHA-256 a6aeec7b…f81)
- IMAGE_RESTORE_VERIFIED=YES (54/54, exit 0, fresh process)
- RESTORED_STATE_EQUIVALENT=YES (identity, knowledge 2, goals 0 outstanding, evidence 2, government, WORM verify, digest exact)
- RESUMED_EXECUTION_VERIFIED=YES (cycle #continue, knowledge/evidence 2→3)
- SECOND_CHECKPOINT_VERIFIED=YES (vortex-agent-2-epoch-2.im, SHA-256 7f7e180b…ff65, previousSeal linked, epoch 2)
- WORM_CHAIN_CONTINUITY=YES (verify passes before and after; previousSeal linkage)
- STALE_CAPABILITIES_REJECTED=3 (consumed reuse, transferred, forged)
- ORPHAN_PROCESSES=0
- ACCEPTANCE_STATUS=DEADLOCK
