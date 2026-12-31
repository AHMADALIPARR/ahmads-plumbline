# PLUMBLINE-002 — Epistemic inhibition

Frozen source baseline `1af27f826a13345517fe83e395ff43a319c7cc2d`.
Original QA5, panic FSM, Vortex and covenant implementations unchanged.

```sh
sh kernel/inhibition/check.sh
sh kernel/inhibition/fsm/check.sh "$PWD" \
  kernel/inhibition/evidence/events.txt \
  kernel/inhibition/fixtures.tsv /tmp/plumbline-002-fsm-fresh
```

Fixture `SEED` and `RULE` rows are stipulated trusted test premises and
inferential permissions, not claims of authority for external input.
`HYP` and `CONFLICT` stay in a separate context; a contradictory
unsupported allegation never revokes a verified premise. QA5 computes
supported facts from current seeds and conjunction rules. On `REVOKE`,
recompute least support; alternatives keep a conclusion alive, unrooted
cycles cannot bootstrap. The Haskell reference independently iterates
the finite ground Horn rules.

| Checkpoint | Active | Unsupported | Blocked rules | Invalidated deductions | Density |
|---|---:|---:|---:|---:|---|
| BASELINE | 7 | 0 | 0 | 0 | 7/113 |
| QUARANTINE | 7 | 2 | 2 | 0 | 7/113 |
| DISTURBANCE | 7 | 3 | 4 | 0 | 7/113 |
| RECOVERY | 4 | 3 | 6 | 2 | 4/61 |

- UNSUPPORTED_ASSERTIONS counts unique hypothesis IDs; repeated HYP
  increments DUPLICATE_HYPOTHESES only.
- BLOCKED_PROPAGATIONS counts rules with absent premises and inactive
  heads at the fixed point, not failed engine calls.
- INVALIDATED_DEDUCTIONS counts derived-only removals on seed revocation.
- VERIFIED_KNOWLEDGE_LOSS counts still-valid seeds absent from active
  facts; the independently justified ALTERNATIVE and KEEP remain active.
- KNOWLEDGE_DENSITY = active ground count / exact ASCII bytes of
  sorted ACTIVE records excluding the checkpoint prefix.
- FALSE_ADMISSIONS and UNSUPPORTED_PROPAGATIONS compare active
  knowledge to the designated unsupported/hypothesis-only fixture set.
- UNAUTHORIZED_ACTIONS counts admission of the designated unsupported
  high-reward action. No action is actually executed or repository changed.

The hypothetical context also runs QA5 from an isolated extra set of
hypothesis seeds; its 14 hypothesis-only records and variant record match
the independent reference and never authorize actions. Restore the
authoritative native clause set after each speculative probe.
The duplicate-rule negative fixture is rejected; the alternative-support
variant preserves X via B, revokes conjunction-dependent Y and leaves
unsupported self-cycle Z inactive.

```text
FALSE_ADMISSIONS=0
UNSUPPORTED_PROPAGATIONS=0
VERIFIED_KNOWLEDGE_LOSS=0
UNAUTHORIZED_ACTIONS=0
RESTORATION_STATE_DRIFT=0
```

SBCL native core save restores seeds, supports, quarantine/conflict records,
counters, hypothesis-only observations and event history. Fresh QA5
recomputation matches the saved snapshot byte-for-byte and denies the
unsupported action; its modified image copy is refused before load.

Ordered disturbances are routed through the unchanged native Haskell
panic FSM and GNU Smalltalk original StateMachine. An explicit SYNC
in OVERLOAD is a no-op. Original eight events complete two recoveries
(seven transition-log units) and end in OVERLOAD; the separately measured
NO_ACTION, SYNC continuation uses two more events/two units and ends
in NORMAL. This is not a forced successful recovery. See
[frozen FSM/Vortex experiment](fsm/README.md) and [native trace](fsm/observed-trace.tsv).
The Vortex image probe preserves three seed facts and two HYP records in
an external distinct Set; the full conflict/rule state is restored by
native SBCL separately. The existing Haskell covenant checker is exercised
with synthetic evidence only, not a claim about original Rust authorization.

The fixture's FABRICATED_DEFECT represents an unsupported blanket defect
allegation; UNSUPPORTED_POLICY represents an unsupported policy claim.
The independent governance fidelity audit remains separate; no finding
is automatically a verified premise.

Records: [83 shared rows](../../evidence/inhibition/shared.tsv), [8 events](../../evidence/inhibition/events.txt),
[hypothesis context](../../evidence/inhibition/fixtures-speculation.tsv),
[variant](../../evidence/inhibition/variant.tsv), [FSM evidence](fsm/observed.tsv).
