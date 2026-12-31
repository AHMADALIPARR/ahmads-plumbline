# Panic-Mode FSM — base-only Haskell port: evidence

Date: 2026-12-30 (PST, evening)
Work: port + execution attempt for PR #6 target. No push, merge, or PR.
No Python. No new dependencies.

## Source

- Source: `panic-mode-fsm/repo/` (read-only reference copy; never modified)
- Pinned head: `302a51d10612d37596338cc4594424f8296147d6`
  (verified by `git rev-parse HEAD` in the reference clone; `git status`
  clean; HEAD commit message: "Add Sovereign Source License v1.0")
- Authority: `repo/spec/transitions.md`
- Originals:
  - `repo/smalltalk/StateMachine.st` — 124 lines
  - `repo/quipper/StateMachine.hs` — 119 lines
- License: Functional Source License v1.1 (FSL-1.1) + Sovereign Source
  License v1.0 (SnapKittyWest / Ahmad Ali Parr, Bel Esprit D'Accord
  Irrevocable Trust). Files: `repo/LICENSE`, `repo/dual-license`.

## Port (workspace files)

- `StateMachine.hs` — base-only port
- `PanicDriver.hs` — check driver
- `build.sh` — build + run (`-Wall -Werror`, `-hide-all-packages
  -package base`, GHC 8.10.7)
- `PORT-NOTES-2026-12-30.md` — port notes and defect list
- `logs/build-and-driver-2026-12-30.log` — original verified run
- `panic-gst-loader.st` — GST loader (Squeak-style → `methodsFor`
  chunks; Object>>initialize shim; Usage-example block skipped)
- `panic-gst-test.st` — GST test driver (27 checks)
- `logs/panic-gst-run-2026-12-30.log` — GST run log (27/27, exit 0)
- `smalltalk/StateMachine.st` — the SUPPLIED Smalltalk, included
  with provenance (source + pinned head + license, above) so the
  loader can run it from the repo — the SNAKLTALK precedent
  (supplied `snakltalk.st` is in PR #5). It is executed as-is, not
  ported. The supplied Quipper `.hs` is NOT copied (it is ported,
  not executed).
- `spec/transitions.md` — the SUPPLIED formal spec (the authority
  the checks are verified against), included with provenance.
- `logs/GST-MISSING-2026-12-30.txt` — the earlier GST blocker note,
  superseded by the run above; retained in the workspace as the
  record of the blocker, NOT staged in the PR
- `lib/libgmp.so` — symlink to the installed runtime
  `/lib/x86_64-linux-gnu/libgmp.so.10` (linker-name workaround; same
  precedent as `pueir-003/lib`). No new library, nothing installed.

## SHA-256 (computed with sha256sum, 2026-12-30)

Supplied originals (unchanged):

- `repo/smalltalk/StateMachine.st`:
  `bff35011aadf1831e0e22455929f41c7929c6eb08394de06eb1dc83b75d403ef`
  (matches the Smalltalk worker's value — independently re-verified)
- `repo/quipper/StateMachine.hs`:
  `c8136e944a4c2a807fa7555f04f2fac1c147aa0c5f988151156923192a5befe2`

Port files:

- `StateMachine.hs`:
  `710b4f3c88938c3bf7957558d05d047a968217caf7cd4a88c9cd8aee48d25178`
- `PanicDriver.hs`:
  `145f37acd3245e200581299dd04c5f7bf461828389c0954c819a6474bc5ad290`
- `build.sh`:
  `a85afc8efb43cdf82f67864d867f8f312eae0e54f6180b2444678ce9a3be4338`
- `PORT-NOTES-2026-12-30.md`:
  `a770f7d65fce77b88f6ce1c948dd0e9263f8bb91d4692aab7f639569988e8911`
- `logs/build-and-driver-2026-12-30.log`:
  `3ad71f78e85c6047f74a7d8ccb3b0f05c59cad7b73bf2f18f34bef05502d5e73`
- `logs/GST-MISSING-2026-12-30.txt`:
  `dde19ec397918474c465cfa55412b2e83a1ae6210b6115170d139655aeae965e`
  (superseded blocker note; workspace record only)
- `panic-gst-loader.st`:
  `429faf2f3ee6bfba690151daef785c051cb61ff3e136f8f1e39ac9c7f98164aa`
- `panic-gst-test.st`:
  `a3cd494d8860628b179dad395e5e2efd2599a27bde037d2dffe857fba2af25e8`
- `logs/panic-gst-run-2026-12-30.log`:
  `f20bc288430c2fbe55cb9e2dffd6db8dde713f0c62ad0c6420dadaa97c71a626`

## Corrections: defects in the original, fix in the port

Each defect was confirmed against the original source by reading it,
not taken on trust.

1. **Partial `nextState` crashes on 11 of 24 pairs.** The original
   `nextState :: State -> Int -> State` (`repo/quipper/StateMachine.hs`
   lines 44–55) defines only 8 pairs: Normal 0/1/2, Overload 2/4,
   Recovery 3/5, plus the Escalate catch-all. The 11 undefined
   non-terminal pairs — (NORMAL, SYNC/ESCALATE_REQ/TIMEOUT),
   (OVERLOAD, SHIFT/REDUCE/SYNC/TIMEOUT),
   (RECOVERY, SHIFT/REDUCE/NO_ACTION/ESCALATE_REQ) — hit
   non-exhaustive patterns and crash. Fix: `nextState :: State ->
   Event -> State` is total; every undefined pair is a no-op staying
   in the current state, matching the Smalltalk, which ignores unknown
   transitions (`process:` returns silently when no transition is
   found).
2. **`nextState` takes a magic `Int`, not an `Event`.** The original
   accepts any `Int` and crashes on out-of-range values. Fix: typed
   `Event` argument; `eventToInt` (0–5) kept for the encoding,
   verified injective by execution.
3. **No deferred buffer, despite the README claiming one.** The README
   (`repo/README.md` lines 24, 55) claims "a classical IO state
   machine with an IORef deferred buffer" and lists the `.hs` file as
   "Classical FSM + IORef buffer + Quipper quantum encoding". The
   `.hs` file contains no buffer at all: grep for `IORef`/`buffer`/
   `Buffer` in `repo/quipper/StateMachine.hs` finds nothing. **The
   README's IORef-buffer claim is false for the file as shipped.**
   Fix: pure `Machine` record (state + FIFO buffer + log). While in
   RECOVERY, any event except SYNC and TIMEOUT is enqueued; on
   (RECOVERY, SYNC) the machine returns to NORMAL and drains the
   buffer by re-processing each deferred event in order, mirroring
   Smalltalk `drainBuffer` (buffer cleared before re-processing, so a
   drained event landing back in RECOVERY re-buffers later drained
   events).
4. **Quipper circuit computes classically; qubits only carry the
   result.** The original's `stateMachineCircuit` /
   `overloadRecoveryCycle` compute the next state with the classical
   `nextState` (`let newState = nextState curState evInt`), `qinit`
   the result, and measure it. Fix: pure 2-bit simulation
   (`simulateBits s e = stateToBits (nextState s e)`); measurement
   equivalence verified over all 24 pairs. No Quipper, no
   quipper-utils, no new dependencies.
5. **No executable verification in the original.** `main` only prints
   the circuit preview (`print_generic Preview
   stateMachineCircuit`). Fix: `PanicDriver.hs`, 86 checks, exit 0
   only on full pass.

## Check counts — independently re-verified

### Haskell driver (re-verified by clean rebuild, this task)

- Clean rebuild: removed `StateMachine.o/.hi`, `PanicDriver.o/.hi`,
  `panic-driver`, ran `./build.sh`. **Exit 0. PASS 86, FAIL 0.**
  No warnings (`-Wall -Werror`).
- The re-run log is byte-identical to
  `logs/build-and-driver-2026-12-30.log` (`diff` clean).
- Breakdown (86): encoding round-trip 15 (4 state inverses + 4
  bit-pair decodings + 6 `eventToInt` range + 1 injectivity);
  exhaustive 24-pair transition table 24; buffering in RECOVERY 7
  (4 enqueue + SYNC/TIMEOUT not buffered + setup); example trace 2
  (final state + verbatim log); buffer drain 5; escalation paths 2;
  ESCALATE terminal 6; measurement equivalence 24; overload-recovery
  cycle 1.
- Build artifacts were removed after the verified run; `build.sh`
  regenerates them.

### Smalltalk / GST execution — VERIFIED 27/27

- **GST run: 27/27 PASS, exit 0** (log `/tmp/panic-gst-run6.log`).
  GNU Smalltalk 3.2.5 was reinstalled in this VM first (the earlier
  install was wiped by a VM replacement): the same authentic jammy
  .debs (gnu-smalltalk + gnu-smalltalk-common + libgst7,
  3.2.5-1.3ubuntu1, sizes 504500 / 1160992 / 255042 bytes),
  `dpkg -i` exit 0, `gst --version` exit 0. The earlier
  `logs/GST-MISSING-2026-12-30.txt` blocker note is superseded by
  this run (the file is retained as the record of the blocker).
- Loader: `panic-gst-loader.st` converts the Squeak-style
  `StateMachine.st` to GST `methodsFor` chunks in /tmp and files
  them in (pattern reused from the SNAKLTALK loader). 9 methods
  filed in (`StateMachine methodDictionary size` = 9). The supplied
  file is byte-for-byte (SHA-256
  `bff35011aadf1831e0e22455929f41c7929c6eb08394de06eb1dc83b75d403ef`).
- Test driver: `panic-gst-test.st`, 27 checks — example trace (9,
  incl. log size and first/last log lines), deferred buffer + drain
  (6), drain re-processing (3), deferLast FIFO (2), escalation
  paths (2), ESCALATE terminal after 6 events (1),
  unknown-transition no-ops (2), reset (2).
- GST dialect findings (all probed, fixed in the loader/test only,
  never in the supplied file):
  - `StateMachine>>method` headers use `Class>>method` (no spaces);
    the loader searches for `>>` plain (the SNAKLTALK files use
    `Class >> method`).
  - Symbol `,` concatenates to a String (`'NORMALSHIFT'`), not an
    Array — but the table keys in `initialize` and the lookup keys
    in `process:` are built the same way, so they match; all 8
    defined pairs concatenate distinctly. No fix needed.
  - `Object` has no `>>initialize`; the loader defines it as a
    no-op first (Squeak behavior), so the supplied `super initialize`
    works. GST `new` does not send `initialize`; the test calls it
    explicitly (two statements, since `initialize` answers the
    Dictionary, not the instance).
  - The loader had two of its own bugs, found by running it: a
    missing `]` in the copied `isMethodHeader` block (which nested
    the `convertFile` assignment inside it, leaving it nil) and a
    wrong relative path (`smalltalk/` vs `repo/smalltalk/`). Both
    fixed in the loader; the supplied file was never the problem.
  - One cosmetic artifact: the converter stops at the 'Usage
    example' block mid-comment, leaving an unterminated comment
    opener in the converted copy; GST reports it and recovers
    (9/9 methods filed, 27/27 pass). No method is affected.

### Differential

There is **no Haskell-vs-GST-execution differential to report** — the
GST execution does not exist. What was verified instead:

**(a) Haskell port vs spec (`spec/transitions.md`) — covered by the
driver (86 checks):**

- Transition table (8 pairs + terminal row): exhaustive 24-pair
  table (24 checks) + ESCALATE terminal over all 6 events (6).
- Example Trace (SHIFT, SHIFT, NO_ACTION, NO_ACTION, SYNC → NORMAL):
  2 checks, log lines verbatim.
- Deferred buffer: enqueue in RECOVERY (7 checks) + drain FIFO (5
  checks), including the honest consequence below.
- Grounding cues: SYNC → NORMAL (trace + drain), ESCALATE_REQ →
  ESCALATE, TIMEOUT → ESCALATE (escalation paths, 2 checks),
  NO_ACTION NORMAL → OVERLOAD → RECOVERY (trace setup).
- Overload-recovery cycle (NORMAL → OVERLOAD → RECOVERY → NORMAL):
  1 check, states + bits.
- Measurement equivalence (port simulation vs the classical
  computation the original circuit performs): 24 checks. This
  verifies the port's simulation of the original circuit's classical
  step, not an actual Quipper run — no Quipper toolchain is involved.
- One spec-vs-implementation note, not a port defect: the spec's
  `flag_overload` primitive says "preserve token in deferred
  buffer", but neither the Smalltalk nor the port buffers the token
  that triggers NORMAL → OVERLOAD; buffering begins only once the
  machine is in RECOVERY. Both implementations agree; the spec text
  is aspirational there.

**(b) Haskell port vs Smalltalk SOURCE semantics (static, read-only
— agreement per behavior, NOT execution):**

- States/events: identical sets (`#NORMAL/#OVERLOAD/#RECOVERY/
  #ESCALATE`; `#SHIFT/#REDUCE/#NO_ACTION/#SYNC/#ESCALATE_REQ/
  #TIMEOUT`). AGREE.
- Transition table: Smalltalk defines exactly the same 8 pairs;
  port's `nextState` matches each. AGREE.
- Unknown-transition no-op: Smalltalk `process:` returns silently
  with no state change and no log entry; port's `step` leaves state
  and log unchanged. AGREE.
- RECOVERY buffering: Smalltalk buffers any event except SYNC and
  TIMEOUT; port buffers exactly the same set. AGREE.
- Drain: Smalltalk `drainBuffer` copies the buffer, clears it, then
  re-processes each token via `process:`; port's `drain` clears the
  buffer first, then folds `step` over the copy — including
  re-buffering if a drained event lands back in RECOVERY. AGREE.
- Drain consequence (verified by Haskell execution, follows from
  Smalltalk `drainBuffer` semantics): draining `[SHIFT, REDUCE,
  NO_ACTION]` after SYNC ends in OVERLOAD, not NORMAL, because the
  drained NO_ACTION is re-processed from NORMAL. Draining `[SHIFT,
  REDUCE]` only ends in NORMAL. Buffer empty afterwards, FIFO order
  proven by the log. Correct behaviour, not a port bug.
- ESCALATE terminal: both stay in ESCALATE for every event. AGREE
  on state.
- Two honest log-level differences (state behaviour identical):
  (i) Log strings: the port follows the spec's Example Trace
  formatting (padded, e.g. `NORMAL  --SHIFT-->     NORMAL`, and
  `RECOVERY --SYNC(pause) -> NORMAL`); the Smalltalk strings are
  unpadded (`NORMAL --SHIFT--> NORMAL`, `RECOVERY --SYNC--> NORMAL`).
  Same content, different spacing. (ii) ESCALATE logging: the
  Smalltalk logs nothing for events received in ESCALATE (no
  transition defined → silent return); the port logs an
  `ESCALATE --<event>--> ESCALATE` line. The driver does not check
  ESCALATE log lines.
- Not ported: `deferLast` (pop one token) — the port exposes the
  buffer directly; no driver check needs it. `bufferSize`/`reset`/
  `printLog` have direct equivalents (buffer list, `initialMachine`,
  `machineLog`).

**(c) Haskell-vs-GST-execution agreement: VERIFIED.**
The GST run (27/27) and the Haskell driver (86/86) agree on every
shared behavior, each executed independently:
- Example trace: both end NORMAL after SHIFT, SHIFT, NO_ACTION,
  NO_ACTION, SYNC, with the same 5 log entries (modulo the two
  log-level formatting differences in (b)).
- Deferred buffer + drain: both enqueue non-SYNC/TIMEOUT tokens in
  RECOVERY, drain FIFO on SYNC, and end with an empty buffer.
- Drain re-processing: both end in OVERLOAD after draining
  `[SHIFT, REDUCE, NO_ACTION]` (the drained NO_ACTION fires from
  NORMAL) — the GST run confirms the consequence the Haskell driver
  verified, now by actual Smalltalk execution.
- Escalation: both reach ESCALATE via ESCALATE_REQ (from OVERLOAD)
  and via TIMEOUT (from RECOVERY), and both stay in ESCALATE for
  every event thereafter.
- Unknown transitions: both are no-ops (SYNC in NORMAL, SHIFT in
  OVERLOAD).
- `deferLast` (GST only) returns the first buffered token (FIFO);
  the port exposes the buffer directly and does not port it.

## Out of scope (recorded, not implemented)

The post-Anchor grammar production (`YAN STATE ANCHOR_BREATH ->
"State Reduced: Distress -> Signal"`) is a parser production in
`spec/transitions.md` and `repo/README.md`, not an FSM transition.
The FSM has no such events and none were invented. No YAN /
ATMANEPADA / ANCHOR_BREATH events exist in the port.

## Report fields

- HASKELL_PORT: VERIFIED — clean rebuild, exit 0, 86 PASS, 0 FAIL
  (GHC 8.10.7, `-Wall -Werror`, base only)
- GST_EXECUTION: VERIFIED — 27/27 PASS, exit 0 (GNU Smalltalk
  3.2.5, reinstalled via the authentic jammy .debs after a VM
  replacement wiped the earlier install)
- DIFFERENTIAL: SPEC_COVERED (driver covers every spec item) +
  SMALLTALK_SOURCE_AGREE (static, per behavior above, with the two
  log-level differences noted) + GST_EXECUTION_AGREE (27/27 vs
  86/86, shared behaviors identical — see (c))
- ORIGINAL_SOURCE_UNCHANGED: YES — reference clone `git status`
  clean, HEAD = pinned `302a51d1`; supplied `.st` SHA-256 re-verified
  identical to the Smalltalk worker's value
- NEW_DEPENDENCIES: 0
- ACCEPTANCE_STATUS: DEADLOCK

This is a port + execution attempt, not a compiler stage. No Omega
acceptance is claimed; `sedp-006-execution/omega-acceptance/` was not
touched.
