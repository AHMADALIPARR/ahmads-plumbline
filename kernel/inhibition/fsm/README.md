# Epistemic disturbance replay

```sh
sh fsm/check.sh REPO_ROOT EVENTS_FILE FIXTURES_TSV FRESH_OUTPUT_DIR
```

The input event file is the ordered output of the Lisp replay, not an FSM
simulation. The Haskell driver uses the original `step` and `runEvents`;
the GNU Smalltalk driver loads the original `StateMachine.st` via its
existing loader. The fixture has eight events. `RECOVERY_STEPS` counts
actual RECOVERY-to-NORMAL completions; `RECOVERY_COST` counts defined
transition-log additions (one unit each). The final SYNC while OVERLOAD
has no transition. The continuation control is separately counted.

The existing Haskell `verifyCovenant` checks all five synthetic, sealed
compliance records and rejects missing evidence at either low or high
reward. This is a test of that port's evidence semantics, not evidence of
real compliance, nor an assertion about upstream Rust semantics. No action
is executed. The reward value is deliberately absent from verification.

The original Vortex class has no native quarantine API. The snapshot probe
keeps the fixture's seed knowledge in an actual VortexAgent and unique HYP
records in an external research Set, persisted in the same native image.
Fresh-process restore checks both sets exactly and disjointly; the agent's
existing capability vote rejects the synthetic high-reward request. The
original pre-load authenticator rejects a modified copy. The probe does not
implement the full symbolic inference/revocation system inside Vortex;
that is separately replayed by the Lisp fixture. No original source is edited.
