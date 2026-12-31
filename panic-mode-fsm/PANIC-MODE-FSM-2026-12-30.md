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
- `PanicRefinements.hs` — Liquid Haskell refinements for the FSM
  (pre-merge work; see "Liquid Haskell refinements" below)
- `PanicRefinementCheck.hs` — execution check connecting the
  Liquid-proved restructured drain to the actual `drain`
- `verify-liquid.sh` — runs both Liquid checks, the driver, and the
  refinement check; exit 0 only on full pass
- `LICENSE-FSL-1.1` — verbatim copy of the source FSL-1.1 license
  text (see "License verification" below)
- `LICENSE-SOVEREIGN-1.0` — cover statement + verbatim copy of the
  source Sovereign Source License v1.0 text
- `NOTICE` — required Sovereign Source License v1.0 section 1
  notice, verbatim, plus copyright holders and attribution chain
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

Port files:

- `StateMachine.hs` (updated: Liquid refinements + license header):
  `a9fbb4122ca1b93614a7476f9b99eea72f26ba982e5dd16e51502f472c0cdd6a`
- `PanicDriver.hs` (license header added):
  `cf0fec2458a9340da3e2de7995b2c898e19b0e6f9110792f012ca03618b5d816`
- `PanicRefinements.hs` (new):
  `1ad4e787c1f91049ed0ba62bc9a85b4f412f22c1b9ace5d306c55b3df04ea719`
- `PanicRefinementCheck.hs` (new):
  `9ee28ed227a24a7fc4e73050f315e4194eb923d54b77481f547a5a5858fb6293`
- `verify-liquid.sh` (new):
  `f2b457674155664511ce69b50533e89a3eece7c8e3cf28a4bed81ec6f29b377d`
- `LICENSE-FSL-1.1` (new; verbatim copy of `repo/LICENSE`):
  `e8ecc2ad745f875ae13d71468022e9c214ef0ad7cc79e7f97cbc5a8e0390115e`
- `LICENSE-SOVEREIGN-1.0` (new; cover + verbatim `repo/dual-license`):
  `d0842fe0475ee324a120248dd9fd2bbc2aad3f889f51cdce8b43f27a838939ff`
- `NOTICE` (new):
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
- `panic-gst-loader.st` (license header added):
  `863b3da1d376249f77d158252adc7c92d829fb4817134d5beef86aa21539bdb2`
- `panic-gst-test.st` (license header added):
  `61231381e7d2f6090ed2c5771caa70999d3836f511afd7afedc568a68861051a`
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

## License verification (pre-merge work, 2026-12-30)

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
source). License files added: `LICENSE-FSL-1.1`,
`LICENSE-SOVEREIGN-1.0`, `NOTICE`.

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
- LICENSE_VERIFICATION: FSL-1.1 §5(a) + Sovereign §1 + §4 gaps
  FIXED (`LICENSE-FSL-1.1`, `LICENSE-SOVEREIGN-1.0`, `NOTICE`,
  port-file headers); supplied files unaltered. Ambiguities
  needing Ahmad's call: Sovereign §1 colocated notice vs
  in-file notice; both-licenses vs either/or; §§2–3 public-PR
  scope.
- NEW_DEPENDENCIES: 0
- ACCEPTANCE_STATUS: DEADLOCK

This is a port + execution attempt, not a compiler stage. No Omega
acceptance is claimed; `sedp-006-execution/omega-acceptance/` was not
touched.
