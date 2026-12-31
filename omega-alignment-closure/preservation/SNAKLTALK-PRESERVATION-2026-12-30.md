# Ω Alignment Closure — Preservation (item 9)

Date: 2026-12-30 (evening, PST). Runtime: GNU Smalltalk 3.2.5.
Worktree: `~/workspace/ahmads-plumbline-omega-preserve` — fresh clone of
`https://github.com/AHMADALIPARR/ahmads-plumbline.git`, HEAD `8b4eada0`
(main, verified live via `git ls-remote` before cloning), clean tree at
start. The main clone `~/workspace/ahmads-plumbline` was NOT touched.
No repo edits, no push, no merge, no PR, no Python. No SNAKLTALK file
was modified; the only tracked-file change in the worktree is
`errant-ggml/expected-image-hash.txt`, refreshed to this run's own
image hash exactly as the original 54/54 procedure did (see §2).
The two `.im` files are untracked run artifacts in the worktree only.

## 1. Baseline — SNAKLTALK_CHECKS: 38/38, exit 0 — PRESERVED

Command (from `errant-ggml/`):
`LANG=C.utf8 LC_ALL=C.utf8 gst snakltalk-gst-loader.st`
Log: `gst-preserve-baseline.log`. 0 FAIL. Cycle 3 expects `#completed`
(the consolidated state-machine verdict), count unchanged at 38.

Supplied source verified byte-for-byte before running:
- `snakltalk.st` SHA-256
  `80f38db7a4979ad1dde66e899b8477c512b7e002952c9529acf63651db9a034a` — MATCHES
- `snakltalk-gst-loader.st` SHA-256
  `37d58586a1ef73b17a77e2349bfb5b4c83c26bb20df9d57bed40f28e023067c4` — matches
  the 38/38 execution evidence
- `snakltalk-vortex.st` / `snakltalk-test.st` hashes differ from the
  original 38/38 evidence, as expected: they carry the later
  restoration fix (`SnaklCanonical stringOf:`) and the consolidation
  change (cycle 3 `#completed`). These are the versions on main.

Baseline saved image: `vortex-agent-2-epoch-1.im`, 3,089,360 bytes,
SHA-256 `bfae9b5f8b8331016d5a3877a0f9752cb511f0a2475e7eaccabb44c38e0ffdb2`.

## 2. Restoration — RESTORE_CHECKS: 58/59, exit 1 — PRESERVED AS 58/59

**This is NOT a regression.** The restore script on main `8b4eada0` is
the consolidated 59-check version, not the original 54-check version.
The 54/54 run is preserved as the record of that earlier run (per
`SNAKLTALK-VORTEX-CONSOLIDATION-2026-12-30.md` §intro); the
consolidated run on main is 58/59, and this re-run reproduces it
exactly, including the single known failure.

Procedure, mirroring the original 54/54 run: the baseline run's image
hash was recorded into the worktree's `expected-image-hash.txt`
(64 bytes, no trailing newline), then the driver authenticated it
externally before loading:
`bash snakltalk-restore.sh` (invoked via `bash` because the fresh
clone did not preserve the script's exec bit; no file was modified —
the first direct `./snakltalk-restore.sh` attempt failed with exit 126,
permission denied, and was retried this way).
Log: `gst-preserve-restore.log`. Driver auth: expected = actual =
`bfae9b5f…ffdb2`, match → loaded in a fresh process. 600 s timeout
backstop (not hit).

The single FAIL, identical to the consolidated run:
- `duplicate addAgent: rejected (vote uniqueness)` — the documented
  VOTE_UNIQUENESS GAP (`SNAKLTALK-VORTEX-CONSOLIDATION-2026-12-30.md`
  §3): supplied `VortexCivilization>>addAgent:` has no duplicate check;
  fixing it requires changing the supplied original, out of scope.
  Cited here, not re-litigated. No test was adjusted, no file rewritten.

All other 58 checks PASS, including: identity (agent-2, epoch 1,
hat test / role worker), knowledge 2 / goals 0 outstanding /
evidence 2, government (members 2, outsider excluded, civ WORM
verifies), recomputed digest = trusted hash, WORM continuity, caps
held exactly as saved (cap-o/s consumed, cap-r fresh), stale
rejections 4/4 (consumed cap-o, transferred, forged, plus unconsumed
cap-r after revocation), epoch advance to 2 with all epoch-1 caps
revoked (3 removed, 0 held, then 3 fresh epoch-2 caps), resumed cycle
`#continue` (knowledge/evidence 2→3, goal completed), second
checkpoint epoch-2 image `vortex-agent-2-epoch-2.im`, 6,173,984 bytes,
SHA-256 `e835b8987e4b1535ce65ff31beb57bcc0ed54d56985002b793757e01c79b8ab7`
(digest = seal, previousSeal linked, outstandingGoals 0),
`#completed` vs `#deadlock` distinct (0 vs 1 outstanding goals),
vote eligibility + tally (2 for, 1 against, total = member count).

## 3. What could NOT be verified

- The literal 54/54 restore script no longer exists on main: the
  `snakltalk-restore-check.st` committed at `8b4eada0` is the
  consolidated 59-check version. The 54/54 result therefore cannot be
  re-run verbatim from a clean worktree of main; its preservation is
  the earlier run's evidence file, and the live equivalent is this
  58/59 run with the single documented gap. This is a script-version
  fact, not a failure of the restored state.
- `errant-ggml/checkpoints/` does not exist in the repo (`.im`
  binaries are not committed); the durable checkpoint copies live in
  the goal workspace only. Not needed for this run: the restoration
  used the image saved by this run's own baseline, as the original
  procedure did.
- Orphan processes: `pgrep gst` after the runs — none.
  ORPHAN_PROCESSES=0.

## Report fields

- GST_VERSION=3.2.5 (`gst --version` exit 0)
- WORKTREE=`~/workspace/ahmads-plumbline-omega-preserve`, HEAD `8b4eada0`, clean at start
- ORIGINAL_SOURCE_UNCHANGED=YES (snakltalk.st SHA-256 `80f38db7…034a`)
- BASELINE_CHECKS=38/38, exit 0 — PRESERVED
- RESTORE_CHECKS=58/59, exit 1 — PRESERVED AS CONSOLIDATED 58/59 (single fail = documented vote-uniqueness gap)
- RESTORE_54_54=NOT RE-RUNNABLE VERBATIM (script on main is the 59-check consolidated version; 54/54 preserved as prior-run record)
- SECOND_CHECKPOINT=YES (epoch-2 image `e835b898…b8ab7`, 6,173,984 bytes)
- ORPHAN_PROCESSES=0
- ACCEPTANCE_STATUS=DEADLOCK (unchanged)
