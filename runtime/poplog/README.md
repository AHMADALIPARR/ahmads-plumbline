# Native Lisp World Lifecycle (Poplog)

Extends the Poplog / QA5 bridge with native Lisp image
persistence and deterministic Demon worker lifecycle.
Uses native Poplog `syssave` / `sysrestore` (NOT JSON
serialization). The world image is a saved Poplog system
image; restoring it resumes the Lisp world in a fresh
process.

## Operations

START-WORLD, SPAWN-DEMON, EXECUTE-DEMON, PRUNE-DEMON,
SAVE-WORLD, RESTORE-WORLD, END-WORLD. Plumbline is the
lifecycle authority. Before SAVE-WORLD the workers are
quiesced; PRUNE-DEMON removes expired/done workers
deterministically; no orphaned worker processes are left.
Live tensor handles and worker capabilities are NOT
blindly restored: on restore, resources are re-registered
explicitly under a new world epoch.

## Files

- `world.p` — The lifecycle (Pop-11). Run the full
  lifecycle and save the world:
  `sh ../poplog.sh pop11 world.p save world.img`
  (from the `poplog/` directory that holds `poplog.sh`).
  It starts the world (epoch 1), spawns three Demons
  (d1 lease 100, d2 lease 10, d3 lease 1000), executes d1
  (evidence `demonhole-n4.pueir:148-logical:256-lowered`),
  rejects the negative controls (duplicate spawn, double
  execute, expired execute, unknown demon), prunes 2
  (d1 done, d2 expired), quiesces d3, and saves the image.
- `world-restore.p` — Restore in a fresh process:
  `sh ../poplog.sh pop11 world-restore.p world.img`
  The image resumes after its `syssave`, re-registers
  under a new epoch (1→2), re-activates quiesced workers
  whose lease is still valid, writes the restored state,
  and exits cleanly.
- `endworld-test.p` — END-WORLD test: start, spawn,
  execute, then END-WORLD. The registry is cleared and
  leases revoked; the saved image and evidence are
  untouched.
- `world-state.txt` — The restored world's state (epoch 2,
  demon-d3 idle, evidence reference). Durable evidence.
- `world.img.sha256` — SHA-256 of the saved image
  (`c3e78ce0…7834`). The image itself (`world.img`, a
  572,936-byte saved Poplog system image) is a build
  artifact and is NOT committed; rebuild it with
  `world.p save` and verify the hash.

## Status (verified 2026-12-30)

NATIVE_WORLD_SAVED=YES. NATIVE_WORLD_RESTORED=YES.
DEMON_WORKERS_PRUNED=2. ORPHAN_PROCESSES=0.
KNOWLEDGE_PRESERVED=YES (evidence reference + QA5 files
unchanged; recorded bridge QA5 27/27, proof replay 7/7,
symbol interface 1/7). RESTORE_REGRESSION_FAILURES=0.
HISTORICAL_DEBT=156. ACCEPTANCE_STATUS=DEADLOCK.

Note: `syssave` emits a "RUN-TIME ACTIONS DONE, SAVED
IMAGE MAY BE COMPROMISED" warning (runtime actions ran
before `syssave`). The image still saves and restores
correctly (verified above); the warning is recorded, not
hidden.
