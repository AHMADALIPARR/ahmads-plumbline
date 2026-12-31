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
- License of the SOURCE (HISTORICAL — OBSOLETE, see "License
  verification" and "Final consolidation"): Functional Source License
  v1.1 (FSL-1.1) + Sovereign Source License v1.0 (SnapKittyWest /
  Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust). Files:
  `repo/LICENSE`, `repo/dual-license`. The CURRENT authorized
  distribution framework is GNU AGPL v3 + SNAPKITTY OPAQUE SOURCE
  LICENSE v1.0 (Ahmad's licensing authority correction, 2026-12-30
  22:24 PST). The historical combination is recorded, not active.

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
- `PanicRefinements.hs` — Liquid Haskell refinements for the FSM
  (pre-merge work; see "Liquid Haskell refinements" below)
- `PanicRefinementCheck.hs` — execution check connecting the
  Liquid-proved restructured drain to the actual `drain`
- `verify-liquid.sh` — runs both Liquid checks, the driver, and the
  refinement check; exit 0 only on full pass. Toolchain paths are
  configurable by environment variable (`PANIC_LIQUID_BIN`,
  `PANIC_FIXPOINT_DIR`, `PANIC_GHC_BIN`, `PANIC_TMPDIR`,
  `PANIC_LIB_DIR`); fail-closed when a required verifier is
  unavailable (see "Final consolidation").
- `LICENSE-AGPL-3.0.txt` — verbatim GNU Affero General Public
  License v3 (current framework; see "Final consolidation" for the
  source and the one-URL normalization)
- `LICENSE-SNAPKITTY-OPAQUE-1.0` — verbatim SNAPKITTY OPAQUE SOURCE
  LICENSE v1.0 (current framework; recovered from
  SNAPKITTYWEST/sovereign-mimo-4b — see "Final consolidation")
- HISTORICAL (removed from the PR tree in the final consolidation;
  hashes preserved below): `LICENSE-FSL-1.1`,
  `LICENSE-SOVEREIGN-1.0`, `NOTICE` — the obsolete FSL-1.1 +
  Sovereign combination's files. Their content is preserved in the
  record (this evidence file + the source repo's `LICENSE` /
  `dual-license`), not deleted from the record.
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

Supplied spec (unchanged):

- `repo/spec/transitions.md`:
  `266ce64cbf7b5a699b0d2458fe9d5f97384ee9dc9ba28e5743c1545a2e3222ad`

Port files (hashes recomputed after the final consolidation,
2026-12-30):

- `StateMachine.hs` (Liquid refinements + current-framework header):
  `4f1108b2ab17f2bc5da03cfd194ffb91996b426acbc621e955d68476daa98a28`
- `PanicDriver.hs` (current-framework header):
  `7055934f5fd2dbffc5028c7509f3d18e32b8a6fcd017b274582ee40029f458f8`
- `PanicRefinements.hs` (current-framework header):
  `3f7172bec451abf18e6f9b16c1d1f5107d57330fcddce6b1ebbe40d12f92edba`
- `PanicRefinementCheck.hs` (current-framework header):
  `a9e54fdcd205ff1fe10fa4dbc4c71f2f00fac651e00dc14f38ae9dd89ca86a8a`
- `verify-liquid.sh` (configurable toolchain paths + fail-closed +
  current-framework header):
  `ffb86a76193558304080564e496b803565cca3f5537a10d103be75932de6cc73`
- `LICENSE-AGPL-3.0.txt` (verbatim AGPLv3; see "Final consolidation"
  for the source and the one-URL normalization):
  `86c25dae3a5652669f8e8f947ace44298bac902668949f0e51ae4098850355b5`
- `LICENSE-SNAPKITTY-OPAQUE-1.0` (verbatim Opaque v1.0; recovered
  from SNAPKITTYWEST/sovereign-mimo-4b):
  `a5b98026f59c9ac59acec6dac2e1f5e741295b505a4acb551ad04c7f78bd0b23`
- HISTORICAL — removed from the PR tree in the final consolidation
  (obsolete FSL-1.1 + Sovereign combination; hashes preserved):
  - `LICENSE-FSL-1.1` (was a verbatim copy of `repo/LICENSE`):
    `e8ecc2ad745f875ae13d71468022e9c214ef0ad7cc79e7f97cbc5a8e0390115e`
  - `LICENSE-SOVEREIGN-1.0` (was a cover + verbatim
    `repo/dual-license`):
    `d0842fe0475ee324a120248dd9fd2bbc2aad3f889f51cdce8b43f27a838939ff`
  - `NOTICE` (was the Sovereign §1 verbatim notice):
    `1d301c0e67bfaa1decb20286902cf7c76ee1a5350df78f12655790ea661d56de`
- `build.sh`:
  `a85afc8efb43cdf82f67864d867f8f312eae0e54f6180b2444678ce9a3be4338`
- `PORT-NOTES-2026-12-30.md`:
  `a770f7d65fce77b88f6ce1c948dd0e9263f8bb91d4692aab7f639569988e8911`
- `logs/build-and-driver-2026-12-30.log`:
  `3ad71f78e85c6047f74a7d8ccb3b0f05c59cad7b73bf2f18f34bef05502d5e73`
- `logs/GST-MISSING-2026-12-30.txt`:
  `dde19ec397918474c465cfa55412b2e83a1ae6210b6115170d139655aeae965e`
  (superseded blocker note; workspace record only)
- `panic-gst-loader.st` (current-framework header):
  `559963500102b9e02980a84ff95a1468b602dba509bf69d9a23a2e04b5b9cb7c`
- `panic-gst-test.st` (current-framework header):
  `f319a130ffcb2521f5648446e1d90740e4de6e577ed59290158c112794d0dbf0`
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

## Liquid Haskell refinements (pre-merge work, 2026-12-30)

Ahmad's pre-merge direction (2026-12-30 22:04 PST): add Liquid
Haskell refinements for the FSM's totality, terminal-state
absorption, FIFO preservation and bounded recovery. Toolchain:
LiquidHaskell 0.8.10.7, GHC 8.10.7, z3 4.8.12, fixpoint 0.8.10.7
(the same toolchain as the Omega work). `--ple` is required to
unfold the reflected spec tables. No `assume` is used anywhere.
No refinement was weakened to force a pass. Full runner:
`verify-liquid.sh` (exit 0 only on full pass).

### (a) Totality — VERIFIED by Liquid

`nextState :: s:State -> e:Event -> {v:State | stateCode v ==
specNextCode (stateCode s) (eventCode e)}`. The 24-case
`specNextCode` table (a reflected Int function) is total by
construction, and Liquid confirms `nextState` agrees with it on
every (State, Event) pair. Formulation: measures `stateCode` /
`eventCode` (Normal=0, Overload=1, Recovery=2, Escalate=3;
Shift=0, Reduce=1, NoAction=2, Sync=3, EscalateReq=4,
Timeout=5) plus reflected `specNextCode` / `specDefinedCode`.
`definedTransition` agrees with `specDefinedCode` (same
refinement). Verdict: **LIQUID: SAFE (451 constraints checked),
exit 0** (`--ple --no-termination`; see the termination note
below). Negative control: none needed — the refinement is the
totality statement itself.

### (b) Terminal-state absorption — VERIFIED by Liquid + execution

- `nextState`-level: follows from (a) — `specNextCode 3 _ = 3`,
  so `nextState Escalate _ = Escalate` is in the SAFE verdict
  above (451 constraints, exit 0).
- `step`-level: `step :: m:Machine -> e:Event -> {v:Machine |
  machineStateCode m == 3 => machineStateCode v == 3}`, and the
  explicit theorem `stepEscalate :: m:{Machine |
  machineStateCode m == 3} -> e:Event -> {v:Machine |
  machineStateCode v == 3}`. Both in the same SAFE verdict.
  `step` was restructured to pattern-match the `Machine`
  constructor directly (behaviour-identical; driver 86/86
  re-verified) because a `let s = machineState m` indirection
  blocks Liquid from connecting the `machineStateCode` measure
  to the bound state. Record selectors are not usable in
  refinements; `machineStateCode` is a measure by pattern
  matching.
- By execution: `PanicRefinementCheck.hs` verifies `step` in
  ESCALATE stays ESCALATE for all 6 events, and
  `escalateAbsorbs` (= `nextState Escalate e`) for all 6 events.
  **15/15 PASS, exit 0.**

### (c) FIFO preservation — NOT Liquid-verifiable in this setup; verified by execution

Liquid 0.8.10.7 cannot state a subsequence predicate in a
refinement here. Established by minimal reproductions
(`/tmp/panic-liquid-test/`): `reflect` on a function over a
user-defined ADT fails (generated refinement references the
datatype testers `is$State.Normal` etc., which are unbound);
`reflect` AND `measure` on a recursive predicate over lists
fail the same way (the list testers `is$GHC.Types.[]` are
unbound). So FIFO order cannot be expressed as a Liquid
refinement in this setup. It is verified by execution instead:
- The Haskell driver drain checks (5) verify the log order is
  FIFO (the drained events' log lines appear in buffer order).
- The GST run (27/27) verifies the buffer + drain order and
  `deferLast` FIFO.
- `PanicRefinementCheck.hs` verifies the restructured
  `drainSimBuffer` agrees with the real `drain` on the driver's
  drain buffers (`[Shift,Reduce,NoAction]`, `[Shift,Reduce]`).
  **15/15 PASS, exit 0** (see (d) for the scope note).

### (d) Bounded recovery — VERIFIED by Liquid (restructured single-pass drain)

- Termination + length bound: `drainSimBuffer :: s:Int ->
  buf:[Int] -> {v:[Int] | len v <= len buf}` in
  `PanicRefinements.hs`. `drainSimBuffer` is a structural
  recursion on the buffer list (the re-buffered output is no
  longer than the input: each input event is buffered at most
  once in a single pass). Verdict: **LIQUID: SAFE (10
  constraints checked), exit 0** (`--ple`, WITHOUT
  --no-termination — Liquid verifies `drainSimBuffer`'s
  termination itself). Negative control: the deliberately false
  bound `len v <= len buf - 1` is reported **LIQUID: UNSAFE,
  exit 1**, confirming the SAFE verdict is a real check.
- Scope (stated explicitly): `drainSimBuffer` is a
  RESTRUCTURED, single-pass formulation over integer event
  codes. During a drain it does NOT re-enter `drain` when a
  (Recovery, Sync) pair is met; it continues the single pass.
  It therefore differs from the real `drain` exactly when a
  nested drain occurs. The refinement check pins this boundary
  by execution: on `[NoAction,NoAction,Shift,Sync,Reduce]` the
  single-pass formulation leaves `[Shift]` buffered while the
  real drain (whose nested drain processes it) empties the
  buffer — the predicted difference, reported as the scope
  boundary, not a failure. On the single-pass buffers the two
  agree exactly.
- The real `step`/`drain` pair's termination is NOT
  Liquid-checked (see below).

### Termination note (the known complication)

`step` calls `drain` and `drain` invokes `step` through a fold
— an indirect recursive call relationship. Liquid reports
**LIQUID: UNSAFE, exit 1, exactly 2 errors, both Termination
Errors** (`drain` "No decreasing parameter", `step` "No
decreasing parameter") when run WITHOUT --no-termination, with
**zero refinement errors** — i.e. the (a)/(b) refinements check
out; the module is UNSAFE only because of the step/drain
mutual-recursion termination. Hence `StateMachine.hs` is run
with `--no-termination` (451 constraints, SAFE, exit 0). The
flag is needed solely because of step/drain and does not weaken
the (a)/(b) proofs. The mutual recursion belongs in the
persistent world controller, outside the nonrecursive Omega
compiler DAG (Ahmad's architectural ruling). Termination of the
step/drain pair is not Liquid-checked; it is bounded by
execution (the driver + refinement check exercise drains to
completion).

## License verification — HISTORICAL (obsolete combination, 2026-12-30)

**This section is the record of the OBSOLETE licensing combination
(FSL-1.1 + Sovereign Source License v1.0). It is preserved as
history, not as the active terms.** Ahmad's licensing authority
correction (2026-12-30 22:24 PST) supersedes it: the current
framework is GNU AGPL v3 + SNAPKITTY OPAQUE SOURCE LICENSE v1.0
(see "Current licensing framework" below and "Final
consolidation"). The three license files this section added
(`LICENSE-FSL-1.1`, `LICENSE-SOVEREIGN-1.0`, `NOTICE`) were
removed from the PR tree in the final consolidation; their
SHA-256s are preserved in the SHA-256 section above. The three
ambiguities this section flagged for Ahmad's call (Sovereign §1
colocated notice vs in-file notice; both-licenses vs either/or;
§§2–3 public-PR scope) are SUPERSEDED by the correction — they
concerned the obsolete combination and are not decided here.

Source licenses read from the read-only clone
(`repo/LICENSE`, `repo/dual-license`, `repo/README.md`).
Copyright holders: FSL-1.1 — "Copyright (c) 2026
SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable
Trust." Sovereign Source License v1.0 — "Copyright (c) 2026
Ahmad Ali Parr -- Bel Esprit D'Accord Trust / SnapKitty
Collective -- All Sovereign Rights Reserved". The README has no
license section (nothing to satisfy there). The two licenses do
not state whether a licensee may choose one or must satisfy
both; the strictest reading (satisfy both) is applied.

| Requirement | As staged before | Fix applied |
|---|---|---|
| FSL-1.1 §5(a) — give recipients a copy of this License | FAILED: no copy of the FSL-1.1 text anywhere in the staged PR tree | FIXED: `LICENSE-FSL-1.1` added — verbatim copy of `repo/LICENSE` (SHA-256 `e8ecc2ad…0115e`, identical) |
| FSL-1.1 §5(b) — modified files carry change notices | SATISFIED for the derivative port: `StateMachine.hs` header lists the 4 corrections; N/A for supplied files (unmodified) | none needed |
| FSL-1.1 §5(c) — retain copyright/patent/trademark/attribution notices in derivative Source form | SATISFIED vacuously inside the files (neither supplied file contains an in-file notice); NOT satisfied at distribution level (the only copyright notice lives in the LICENSE header, which was not included) | FIXED by `LICENSE-FSL-1.1` (same as §5(a)) |
| FSL-1.1 §5(d) — NOTICE file | N/A: no NOTICE file exists in the source | none needed |
| FSL-1.1 §3 — converts to Apache 2.0 after 2 years | Informational (~2028); no action now; do not redistribute under Apache yet | none |
| Sovereign §1 — all copies/modifications/derivatives must carry, visibly and without alteration: "Built on Sovereign Source -- Bel Esprit D'Accord Trust (c) 2026 Ahmad Ali Parr -- snapkittywest.github.io" | FAILED: the string appeared nowhere in `panic-mode-fsm/` | FIXED: `NOTICE` added with the verbatim notice, and the same verbatim notice added to the header of every derivative port file (`StateMachine.hs`, `PanicDriver.hs`, `PanicRefinements.hs`, `PanicRefinementCheck.hs`, `verify-liquid.sh`, `panic-gst-loader.st`, `panic-gst-test.st`) and to this evidence file's license section. Ambiguity flagged (needs Ahmad's call): §1 "all copies … must carry" literally could require the notice inside/on each supplied file, but adding it would break the supplied files' byte-identity; the colocated `NOTICE` + port-file headers are the fix applied, and whether that satisfies "carry" is his decision. The supplied `.st` and spec were NOT altered. |
| Sovereign §2 non-commercial / §3 training-data restriction | No violation evidenced by the PR | none; scope flagged (a public repo is crawlable downstream, which binds downstream users; whether Ahmad intends the public PR to carry files given §§2–3 is his decision, not a verdict) |
| Sovereign §4 — derivative work distributed publicly must be released under Sovereign Source License v1.0 or later, with full attribution chain preserved | FAILED: no file stated the port was released under Sovereign v1.0 (destination repo root license is AGPL-3.0); attribution chain partially preserved | FIXED: `LICENSE-SOVEREIGN-1.0` added (cover statement declaring the port released under Sovereign Source License v1.0, listing the covered files, + verbatim `repo/dual-license` text) and the release declaration added to each port file header; attribution chain (source + pinned head + SHA-256s) recorded in this evidence file |
| Sovereign §5 — preserve WORM chain seals, hashes, audit entries | SATISFIED to the extent applicable (no WORM seals/hashes/audit entries alongside the supplied files in the original) | spec SHA-256 (`266ce64c…2ad`) now recorded in this evidence file (it was missing) |
| Sovereign §6 — no institutional capture | SATISFIED / N/A | none |

Supplied files were NOT altered: `smalltalk/StateMachine.st`
SHA-256 `bff35011…03ef` and `spec/transitions.md` SHA-256
`266ce64c…2ad` are unchanged (byte-identical to the pinned
source). License files added by this (now historical) work:
`LICENSE-FSL-1.1`, `LICENSE-SOVEREIGN-1.0`, `NOTICE` — all three
removed from the PR tree in the final consolidation (see above).

## Current licensing framework (AGPLv3 + SNAPKITTY OPAQUE)

Ahmad's licensing authority correction (2026-12-30 22:24 PST):
the historical custom FSL + Sovereign Source License combination
is obsolete. The current licensing framework is **GNU AGPL v3 +
SNAPKITTY OPAQUE SOURCE LICENSE v1.0**. No license text below
was invented, paraphrased, or generated; both texts were
recovered verbatim from authoritative sources.

### SNAPKITTY OPAQUE SOURCE LICENSE v1.0 — recovered verbatim

- Authoritative source: GitHub repo
  `SNAPKITTYWEST/sovereign-mimo-4b`
  (https://github.com/SNAPKITTYWEST/sovereign-mimo-4b), HEAD
  commit `bc634aecbc8b1b7abb0afda8afba4de96702a1cc`, file
  `**SNAPKITTY OPAQUE SOURCE LICENSE v1.0**` (the filename
  literally begins and ends with `**`; blob
  `cdbab708e88599dfad8e0220974bf44493c37891`).
- Size 19,920 bytes; SHA-256
  `a5b98026f59c9ac59acec6dac2e1f5e741295b505a4acb551ad04c7f78bd0b23`.
  The file is staged in the PR as `LICENSE-SNAPKITTY-OPAQUE-1.0`
  (same bytes; the PR filename drops the literal `**` markers,
  which are glob-hostile — the source filename is recorded here).
- The Hugging Face dataset `Snapkitty/sovereign-mimo-4b` (which
  states "Source: github.com/SNAPKITTYWEST/sovereign-mimo-4b")
  lists the same file at 19.9 kB — corroboration only; the GitHub
  repo is the authority.
- The pinned panic-mode-fsm repo (302a51d1) does NOT contain the
  Opaque text (grep finds no "opaque" there); its LICENSE /
  dual-license are the obsolete historical combination.
- The Opaque text's own closing line (verbatim): "This document
  is a custom draft and should be reviewed for
  jurisdiction-specific enforceability before being used as the
  governing license for a distributed project." — see the
  rights-holder flags below.
- The repo's `LICENSE` file (474 bytes, SHA-256
  `e0375bf8e8a85621867de27c7cef6b1d7b2f6509a64eae2da999b67b66723e8e`)
  is a separate Sovereign Source License v1.0 header (tri-license
  AGPL-3.0 / BSL-1.1 / MIT pointer); it is NOT the Opaque text
  and is not staged in the PR.

### GNU AGPL v3 — source and one normalization

- The destination repo root's `LICENSE-AGPL-3.0.txt` (9,349
  bytes, SHA-256
  `f08288306f4aa091cd38acab8c41173bae0e3d80058d3e0b154527cf234706db`)
  is ABRIDGED, not the full AGPLv3 text: it contains the
  preamble + sections 0–3 only, then the line "[Full AGPLv3 text
  continues. For the complete license, see
  https://www.gnu.org/licenses/agpl-3.0.txt ]" and a
  dual-license closing line. It does NOT contain section 7 — the
  section the audit turns on. It was therefore NOT used as the
  PR's AGPLv3 text.
- The PR's `LICENSE-AGPL-3.0.txt` is the full canonical AGPLv3
  text (661 lines, 34,521 bytes, SHA-256
  `86c25dae3a5652669f8e8f947ace44298bac902668949f0e51ae4098850355b5`),
  taken from the `LICENSE` file of the Mastodon repository
  (`mastodon/mastodon`, HEAD `aa681189f3ef03f319cdb8674c3bdb623f6da4f1`,
  blob `dba13ed2ddf783ee8118c6a581dbf75305f816a3`, original SHA-256
  `57c8ff33c9c0cfc3ef00e650a1cc910d7ee479a8bc509f6c9209a7c2a11399d6`,
  34,520 bytes), verified against the canonical text at
  https://www.gnu.org/licenses/agpl-3.0.txt (read in full) and
  against the in-repo abridged file's verbatim opening.
- ONE normalization, recorded here (not hidden): the mastodon
  copy's copyright line reads `<http://fsf.org/>`; the current
  canonical text (gnu.org, and the in-repo file's own verbatim
  opening) reads `<https://fsf.org/>`. Exactly one line was
  changed (http → https in that URL) to match the current
  canonical text; every other byte is the mastodon source
  verbatim (verified: the only diff between the mastodon file
  and the staged file is that one line). The `www.gnu.org`
  URL in the "How to Apply" section was left as `http://` (as
  in the source; no canonical witness for a change there).
- The repo root's `LICENSE` file (8,914 bytes) is an ABRIDGED
  rendering of the Opaque text, not the full canonical text:
  English section verbatim; Chinese section with two character
  corruptions (§9 拓撲→拓擒, 削弱→剔弱) and truncated at §12
  ("來源識別..." + a "[Full text continues...]" placeholder);
  NO Arabic section and NO boolean model. Recorded here; the PR
  stages the full canonical Opaque text, not the root file.

### Opaque §2 requirements — how the PR satisfies them

The Opaque text has no separate NOTICE-file requirement. Its
§2 requires every redistribution / derivative to preserve: the
copyright notice; this license; the original repository or
artifact identifier; applicable provenance information;
attribution to the original author or Licensor. The PR satisfies
these by: the Opaque text itself (`LICENSE-SNAPKITTY-OPAQUE-1.0`,
which carries its own "Copyright © 2026 SnapKitty West" line);
the AGPLv3 text (`LICENSE-AGPL-3.0.txt`); the uniform header in
every derivative port file (copyright line, both license files
named, provenance pointer to this evidence file); and this
evidence file (source + pinned head + SHA-256s + attribution
chain). The supplied files are NOT altered and are NOT
relicensed (see below).

### AGPLv3 section 7 audit — term by term

AGPLv3 §7 permits "additional permissions" and the six listed
additional-term kinds in §7(a)–(f) (warranty/liability
disclaimer; preservation of reasonable legal notices / author
attributions; anti-misrepresentation / modified-version marking;
publicity-name limits; trademark non-grant; indemnification).
"All other non-permissive additional terms are considered
'further restrictions' within the meaning of section 10" —
and §10 forbids imposing any further restriction on the
exercise of the rights AGPLv3 grants. §7 also provides that if
the Program as received contains a notice that it is governed
by this License along with a further-restriction term, the
recipient may REMOVE that term. §12 provides that if the work
cannot be conveyed so as to satisfy both this License and other
obligations, it may not be conveyed at all.

| Opaque term | Verdict against AGPLv3 §7 |
|---|---|
| §1 Grant — limited, NON-TRANSFERABLE; reproduction / modification only for INTERNAL research; experimental derivatives only; no general conveyance | FURTHER RESTRICTION. AGPLv3 §2 grants unlimited permission to run and to make/run/propagate, and §§4–5 grant conveyance of verbatim and modified versions (including for a price). Withholding conveyance and transfer conflicts with §10's automatic downstream licensing. |
| §2 Attribution — preserve copyright notice, license, repo/artifact identifier, provenance, attribution | COMPATIBLE in part (§7(b): preservation of reasonable legal notices / author attributions). AMBIGUOUS in part: "original repository or artifact identifier" and "provenance information" go beyond §7(b)'s "reasonable legal notices or author attributions" — plausibly a §7(b) notice, plausibly a further restriction. Flagged. |
| §3 Commercial boundary — commercial exploitation requires separate written authorization (sale, paid licensing, commercial embedding, paid service, monetized derivatives, commercial computation) | FURTHER RESTRICTION — the direct conflict. AGPLv3 §4 expressly permits charging any price for conveyed copies and offering support/warranty for a fee; nothing in AGPLv3 requires the licensor's separate written authorization for commercial use. |
| §4 Research/security — permitted if not unauthorized commercial exploitation; conclusions must distinguish implemented behavior from conjecture | Inherits §3's restriction for commercial research. The conclusions-distinction rule is a conduct requirement on publications, not a restriction on the exercise of AGPL rights (not a §7 further restriction, but an extra obligation). Flagged as such. |
| §5 Reverse engineering — permitted for interoperability / verification / security / reproducibility / academic purposes | COMPATIBLE (an additional permission; AGPLv3 does not restrict reverse engineering). The "no commercial reproduction" tail restates §3. |
| §6 Derivative works — preserve attribution/provenance; do not misrepresent as original; identify material modifications | COMPATIBLE — within §7(b) and §7(c) (and AGPLv3 §5(a) already requires modification notices + date). The "provenance" element carries the same §2 ambiguity. |
| §7 Automated systems — agent use permitted for research/evaluation only; no unauthorized commercial substitute | FURTHER RESTRICTION. AGPLv3 §2 places no restriction on who or what may run the Program. |
| §8 Hardware — research implementations permitted; fabrication / commercial deployment / distribution require separate authorization where commercial | Research permission compatible; the commercial-authorization requirement inherits §3 (further restriction). |
| §9 Crypto/math research — study/testing permitted; no representation that experimental crypto defeats established systems | COMPATIBLE (permission + a disclaimer statement, not a restriction on AGPL rights). |
| §10 No patent grant — "No patent rights are granted except those expressly required by applicable law" | FURTHER RESTRICTION / direct conflict with AGPLv3 §11. §11 provides "Each contributor grants you a non-exclusive, worldwide, royalty-free patent license under the contributor's essential patent claims..." The Opaque term withholds the patent license §11 grants. |
| §11 No trademark grant | COMPATIBLE — expressly permitted by §7(e) (declining to grant trademark rights). |
| §12 Provenance — "should preserve" source id / version / commit id / hash / modification record / build info; removal must not falsely represent origin | COMPATIBLE as written ("should" is recommendatory; the anti-false-origin rule is within §7(c)). AMBIGUITY: the boolean model (§IV) makes PROVENANCE_VALID (all four fields preserved) a condition of DISTRIBUTION_VALID — stricter than the English "should". Internal inconsistency, flagged. |
| §13 Termination — automatic on material violation; restoration at the Licensor's SOLE DISCRETION after cure | FURTHER RESTRICTION. AGPLv3 §8 provides automatic reinstatement (provisional unless the holder explicitly terminates; permanent if the holder fails to notify within 60 days; permanent on first-notice cure within 30 days). The Opaque's sole-discretion restoration withholds the recipient's §8 reinstatement right. |
| §§14–15 Disclaimer / limitation of liability | COMPATIBLE — AGPLv3 §§15–16 are the same; §7(a) permits this. |
| §16 No implied authorization (silence / publication / access ≠ commercial authorization) | COMPATIBLE (a statement, not a restriction on AGPL rights). |
| §17 Conflict (English controls) | COMPATIBLE (a choice-of-language rule). |
| §IV Boolean model — restates the same terms formally | Inherits the verdicts above (§3 commercial condition as a validity condition; provenance as a distribution condition). |

**Audit conclusion — CONFLICT, flagged for rights-holder review,
not resolved here.** The Opaque license contains multiple terms
that are "further restrictions" under AGPLv3 §7 (§3 commercial
bar, §1 non-transferable + withheld conveyance, §7 agent-use
restriction, §10 withheld patent grant, §13 sole-discretion
restoration). Satisfying the Opaque's commercial / patent /
transfer / termination terms violates AGPLv3 §§7/10/11;
satisfying AGPLv3's unrestricted conveyance, patent grant, and
automatic reinstatement violates the Opaque §§3/10/13. Under
§7 a recipient of an AGPLv3-governed work may REMOVE a
further-restriction term, and under §12 the work may not be
conveyed at all if both cannot be satisfied together. The two
licenses as co-governing terms for the same work therefore
conflict. Both texts are staged verbatim as Ahmad directed
(the framework is AGPLv3 + Opaque); the conflict is flagged
here for the rights holder, not resolved by this work.

**Rights-holder review flags (open, not resolved):**
1. The AGPLv3 §7 conflict above (further restrictions in the
   Opaque terms vs AGPLv3 §§7/10/11; §12 non-conveyance
   consequence).
2. The Opaque text's own closing line: "This document is a
   custom draft and should be reviewed for
   jurisdiction-specific enforceability before being used as the
   governing license for a distributed project." A public PR is
   a distributed project; the text itself requires review before
   such use.
3. The repo root `LICENSE` file is an abridged, partially
   corrupted rendering of the Opaque text (two Chinese character
   corruptions; Arabic + boolean model absent). Whether the root
   file should be replaced with the full canonical text is the
   rights holder's call — this PR does not touch the repo root.
4. The earlier "custom FSL text" flag is now HISTORICAL: the
   FSL-1.1 + Sovereign combination is obsolete; no action on it
   is needed unless the rights holder wants the historical
   record reviewed.

**Supplied files are NOT relicensed.** `smalltalk/StateMachine.st`
(SHA-256 `bff35011…03ef`) and `spec/transitions.md` (SHA-256
`266ce64c…2ad`) stay byte-for-byte; their historical license was
FSL-1.1 + Sovereign (recorded above as historical) and no
replacement header was inserted into them. Only the derivative
port files' headers were updated to the current framework, as
the Opaque §2 / AGPLv3 §5 notice requirements require. No
third-party contribution was retroactively relicensed.

## Out of scope (recorded, not implemented)

The post-Anchor grammar production (`YAN STATE ANCHOR_BREATH ->
"State Reduced: Distress -> Signal"`) is a parser production in
`spec/transitions.md` and `repo/README.md`, not an FSM transition.
The FSM has no such events and none were invented. No YAN /
ATMANEPADA / ANCHOR_BREATH events exist in the port.

## Final consolidation (2026-12-30)

Ahmad's consolidation direction (2026-12-30 22:23 PST) as amended
by the licensing authority correction (2026-12-30 22:24 PST).
The verified FSM implementation is preserved; no computational
semantics, refinement proof, or runtime behavior changed.

### Architectural boundary (verbatim, Ahmad 2026-12-30 22:23 PST)

OMEGA = ARTIFACT ACCEPTANCE
PLUMBLINE = WORLD ALIGNMENT
PANIC_FSM = WORLD RECOVERY
VORTEX = SYMBOLIC EXECUTION

`step` calls `drain` and `drain` invokes `step` through a fold
— an indirect recursive call relationship (bounded in practice:
the buffer holds no SYNC, so a drain cannot re-enter itself).
That belongs in the persistent world controller, outside the
nonrecursive Ω compiler DAG. Ω determines whether computation
is lawful; the Plumbline FSM determines whether the world is
stable enough to continue computing. The Ω compiler
replacement stays in its separate worktree; no compiler
dependency migration is mixed into this PR.

### Licensing resolutions

- The historical FSL-1.1 + Sovereign Source License combination
  is OBSOLETE (licensing authority correction, 2026-12-30 22:24
  PST). The current authorized distribution framework is GNU
  AGPL v3 + SNAPKITTY OPAQUE SOURCE LICENSE v1.0.
- The earlier either/or ambiguity is SUPERSEDED (it concerned
  the obsolete combination). The earlier Sovereign §1 ambiguity
  (colocated NOTICE vs in-file notice) is SUPERSEDED (the
  Sovereign license is obsolete; the colocated NOTICE file was
  removed with it). The supplied files were NOT altered.
- The PR's active license files are now `LICENSE-AGPL-3.0.txt`
  (verbatim AGPLv3) and `LICENSE-SNAPKITTY-OPAQUE-1.0` (verbatim
  Opaque v1.0). The obsolete active files (`LICENSE-FSL-1.1`,
  `LICENSE-SOVEREIGN-1.0`, `NOTICE`) were removed from the staged
  tree; their hashes and content are preserved in this evidence
  file (see the SHA-256 section and "License verification —
  HISTORICAL"), not deleted from the record.
- The Opaque text requires no separate NOTICE file; its §2
  preservation duty is satisfied by the license files themselves
  plus the uniform header in every derivative port file plus this
  evidence file (see "Current licensing framework").
- Rights-holder review flags (open, not resolved): (1) the
  AGPLv3 §7 conflict (Opaque further restrictions vs AGPLv3
  §§7/10/11; §12 non-conveyance consequence); (2) the Opaque
  text's own "custom draft — review before use as the governing
  license for a distributed project" line; (3) the repo root
  `LICENSE` file is an abridged, partially corrupted rendering
  of the Opaque text (this PR does not touch the repo root);
  (4) the "custom FSL text" flag is now HISTORICAL (no action
  unless the rights holder wants the historical record reviewed).
- Do not independently relicense source; do not change
  repository visibility. The supplied files are not relicensed.

### Engineering

- The Liquid refinements and ALL negative controls are
  preserved: the false-bound UNSAFE control for bounded
  recovery (`len v <= len buf - 1` → LIQUID: UNSAFE, exit 1)
  and the 2 termination errors without `--no-termination`
  (drain + step, zero refinement errors). No refinement was
  weakened.
- `verify-liquid.sh` now takes configurable toolchain paths:
  `PANIC_LIQUID_BIN`, `PANIC_FIXPOINT_DIR`, `PANIC_GHC_BIN`,
  `PANIC_TMPDIR`, `PANIC_LIB_DIR`, each with the current VM path
  as the default. All Liquid flags are unchanged (`--ple
  --no-termination` for `StateMachine.hs` only; `--ple` for
  `PanicRefinements.hs`; the same `--ghc-option` flags; the same
  expected verdicts: SAFE 451 constraints, SAFE 10 constraints,
  driver 86/86, refinement check 15/15).
- Fail-closed: the script checks `liquid`, `fixpoint`, `ghc`,
  `z3`, and `build.sh` for existence/executability before
  running anything; a missing verifier prints the missing
  tool's name and exits non-zero. Negative control verified:
  `PANIC_LIQUID_BIN=/nonexistent` exits non-zero with the
  missing-tool message and no false PASS (see below).
- Single-pass vs nested recovery termination, preserved
  exactly: `drainSimBuffer` (single-pass, structural recursion)
  is Liquid-verified for termination and the length bound; the
  real `step`/`drain` pair's termination is NOT Liquid-checked
  (bounded by execution). The scope difference (nested drain)
  is pinned by the refinement check, not blurred.
- FIFO preservation is NOT claimed formally: it is
  execution-verified only (driver drain log order + GST 27/27
  + refinement check 15/15). Liquid cannot state a subsequence
  predicate in this setup (see "(c) FIFO preservation").

### Verification from the actual PR head (fresh-clone baseline)

Fresh clone of branch `panic-mode-fsm-pr6` at head `ce36e396`
(`/tmp/panic-pr6-baseline`, HEAD verified by `git rev-parse`;
2 commits on main `8b4eada0`; supplied files byte-identical:
`bff35011…03ef`, `266ce64c…2ad`):
- `verify-liquid.sh` CONTENT: ALL PASS (LIQUID SAFE 451 +
  SAFE 10, driver 86/86, refinement check 15/15), exit 0 —
  after a local `chmod +x` in the clone only (see the mode
  finding below).
- GST test: 27/27 PASS, exit 0 (`PANIC_CHECKS: 27/27`).
- MODE FINDING (defect in the PR head as pushed): the two
  scripts are mode 644 in the pushed blobs, so
  `./verify-liquid.sh` from a fresh clone fails with
  "Permission denied" (exit 126) and `./build.sh` would fail
  the same way. The snapshot-push procedure records no file
  modes ("without ... file modes" in the snapshot-push guide),
  so the executable bit cannot be fixed through that push.
  The push must restore mode 100755 on `build.sh` and
  `verify-liquid.sh` by another mechanism, or the scripts must
  be invoked via `sh`. Flagged here; not fixed by this work
  (no push is made by this task).

### Worktree re-runs after the consolidation (defaults + override + fail-closed + GST)

All run from the worktree
`~/workspace/ahmads-plumbline-panic-pr6/panic-mode-fsm` after
staging (2026-12-30):
- Defaults (`./verify-liquid.sh`): ALL PASS, exit 0 — LIQUID
  SAFE (451 constraints), LIQUID SAFE (10 constraints), driver
  86/86, refinement check 15/15.
- Env-override (`PANIC_TMPDIR=/tmp/panic-tmpdir-override`):
  ALL PASS, exit 0 — the same verdicts (SAFE 451, SAFE 10,
  86/86, 15/15). The configurable path works without editing
  the script.
- Fail-closed negative control
  (`PANIC_LIQUID_BIN=/nonexistent`): exit 1 with
  "verify-liquid.sh: FAIL-CLOSED: required verifier
  unavailable: liquid binary (/nonexistent; set
  PANIC_LIQUID_BIN)" and no PASS reported (no "ALL PASS" in
  the output).
- GST re-run: 27/27 PASS, exit 0 (`PANIC_CHECKS: 27/27`).
- Negative controls re-confirmed after the consolidation:
  the false bound (`len v <= len buf - 1`) → LIQUID: UNSAFE,
  exit 1 (the SAFE verdict is a real check). The 2 termination
  errors without `--no-termination` are recorded in the
  "Termination note" above (not re-run here — the flag is
  unchanged and the code is unchanged except header comments).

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
  identical to the Smalltalk worker's value; supplied spec
  SHA-256 `266ce64c…2ad` recorded
- LIQUID_REFINEMENTS: (a) TOTALITY — VERIFIED (SAFE, 451
  constraints, exit 0, --ple --no-termination); (b) TERMINAL
  ABSORPTION — VERIFIED (same SAFE verdict + stepEscalate theorem
  + 15/15 execution check); (c) FIFO PRESERVATION — NOT
  Liquid-verifiable in this setup (no expressible subsequence
  predicate; `is$[]` testers unbound) — verified by execution
  (driver drain log order + GST 27/27 + refinement check 15/15);
  (d) BOUNDED RECOVERY — VERIFIED on the restructured
  single-pass drain (SAFE, 10 constraints, exit 0, --ple, no
  --no-termination; negative control UNSAFE). Real step/drain
  termination NOT Liquid-checked (--no-termination, mutual
  recursion in the world controller).
- LICENSE_VERIFICATION: HISTORICAL FSL-1.1 + Sovereign work
  superseded (obsolete; files removed from the PR tree, hashes
  preserved). CURRENT framework AGPLv3 + SNAPKITTY OPAQUE v1.0:
  Opaque recovered verbatim from SNAPKITTYWEST/sovereign-mimo-4b
  (`bc634aec`, SHA-256 `a5b98026…`); AGPLv3 full canonical text
  (SHA-256 `86c25dae…`, one-URL normalization recorded); §7
  audit finds a CONFLICT (Opaque further restrictions vs AGPLv3
  §§7/10/11) FLAGGED for rights-holder review, not resolved;
  supplied files unaltered and not relicensed.
- FINAL_CONSOLIDATION: verify-liquid.sh configurable
  (PANIC_* vars) + fail-closed (negative control verified);
  Liquid refinements + negative controls preserved; single-pass
  vs nested recovery distinction preserved; FIFO execution-only;
  fresh-clone PR-head baseline ALL PASS (content) + GST 27/27;
  PR-head mode defect found (scripts 644, exit 126 from a fresh
  clone) — flagged, not fixable via snapshot push.
- NEW_DEPENDENCIES: 0
- ACCEPTANCE_STATUS: DEADLOCK

This is a port + execution attempt, not a compiler stage. No Omega
acceptance is claimed; `sedp-006-execution/omega-acceptance/` was not
touched.
