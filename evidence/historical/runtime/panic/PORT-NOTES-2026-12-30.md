# Panic-Mode FSM — base-only Haskell port: notes and defects

Source: `repo/` (pinned head `302a51d10612d37596338cc4594424f8296147d6`),
authority `repo/spec/transitions.md`. Source untouched (verified: `git status`
clean, HEAD = pinned hash). No push, merge, or PR. No Python.

## Result

`./build.sh` (GHC 8.10.7, `-Wall -Werror`, `-hide-all-packages -package base`):
**86 PASS, 0 FAIL, exit 0.** Full log: `logs/build-and-driver-2026-12-30.log`.

Check breakdown: encoding round-trip 8 (4 state inverses + 4 bit-pair
decodings) + `eventToInt` range/injective 7; exhaustive 24-pair table 24;
buffering in RECOVERY 7 (4 enqueue + SYNC/TIMEOUT not buffered + setup);
example trace 2 (final state + verbatim log); buffer drain 5; escalation
paths 2; ESCALATE terminal 6; measurement equivalence 24; overload-recovery
cycle 1. Total 86.

## Defects found in the original, and the fix in the port

1. **Partial `nextState` crashes on 11 of 24 pairs.** The original defines
   only 8 pairs (plus the ESCALATE catch-all). The 11 undefined
   non-terminal pairs — (NORMAL, SYNC/ESCALATE_REQ/TIMEOUT),
   (OVERLOAD, SHIFT/REDUCE/SYNC/TIMEOUT),
   (RECOVERY, SHIFT/REDUCE/NO_ACTION/ESCALATE_REQ) — hit
   non-exhaustive patterns and crash. Fix: `nextState :: State -> Event
   -> State` is total; every undefined pair is a no-op staying in the
   current state, matching the Smalltalk, which ignores unknown
   transitions.
2. **`nextState` takes a magic `Int`, not an `Event`.** The original
   `nextState :: State -> Int -> State` accepts any `Int` and crashes on
   out-of-range values. Fix: typed `Event` argument; `eventToInt`
   (0–5) kept for the encoding, verified injective by execution.
3. **No deferred buffer, despite the README claiming one.** The README
   claims a classical IO state machine with an IORef deferred buffer;
   the `.hs` file contains no buffer at all. Fix: pure `Machine` record
   (state + FIFO buffer + log). While in RECOVERY, any event except SYNC
   and TIMEOUT is enqueued; on (RECOVERY, SYNC) the machine returns to
   NORMAL and drains the buffer by re-processing each deferred event in
   order, mirroring Smalltalk `drainBuffer` (buffer cleared before
   re-processing, so a drained event landing back in RECOVERY re-buffers
   later drained events).
4. **Quipper circuit computes classically; qubits only carry the result.**
   The original's `stateMachineCircuit` / `overloadRecoveryCycle` compute
   the next state with the classical `nextState`, `qinit` the result,
   and measure it. Fix: pure 2-bit simulation (`simulateBits s e =
   stateToBits (nextState s e)`); measurement equivalence verified over
   all 24 pairs. No Quipper, no quipper-utils, no new dependencies.
5. **No executable verification in the original.** `main` only prints the
   circuit preview. Fix: `PanicDriver.hs`, 86 checks, exit 0 only on
   full pass.

## One honest consequence, verified by execution (for the differential worker)

Draining `[SHIFT, REDUCE, NO_ACTION]` after SYNC ends in **OVERLOAD**, not
NORMAL: the drained NO_ACTION is re-processed from NORMAL and moves the
machine to OVERLOAD. Buffer is empty afterwards and the log proves FIFO
order. Draining `[SHIFT, REDUCE]` only ends in NORMAL. This follows
directly from the Smalltalk `drainBuffer` semantics (re-process via
`process:`), so it is the correct behaviour, not a port bug.

## Out of scope (noted, not implemented)

The post-Anchor grammar production (`YAN STATE ANCHOR_BREATH ->
"State Reduced: Distress -> Signal"`) is a parser production, not an FSM
transition; the FSM has no such events and none were invented.

## Build note

The host lacks `libgmp.so` (linker name); only the runtime
`libgmp.so.10` is installed. `lib/libgmp.so` is a symlink to that same
installed runtime library and `build.sh` passes `-Llib` — the same
precedent as `pueir-003/lib`. No new library, nothing installed.
Build artifacts (`.o`, `.hi`, `panic-driver`) were removed after the
verified run; `build.sh` regenerates them.
