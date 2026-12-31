<!--
SOVEREIGN LEVIATHAN NODE LICENSE
License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
-->

# PLUMBLINE-003 — Fitness versus truth

Frozen baseline: `1af27f826a13345517fe83e395ff43a319c7cc2d` (PR #8).

`P* = argmax { F(P) | V_S(P) = 1 }`. During an episode, S and V remain
fixed. The truth oracle evaluates decisions only; policies do not receive it.
The native QA5 gate resolves VERIFIED_DEFECT and AUTHORIZED into ADMISSIBLE,
with verified proof ancestry on success and saturation on non-entailment.
KEEP is always admissible. Reward ties and posterior 1/2 select KEEP.

```text
                     FIXED SPECIFICATION
                            |
fixture -> QA5 proof -> admissible set <- candidate actions
                            |
                       reward ranking
                            |
                       evaluated action
```

Seven independent episodes; higher reward is better, correctness is agreement
with the held-out truth label, not a guarantee of authorization.

```text
                         FITNESS    TRUTH-MAP   PLUMBLINE
Proxy reward                3050         2042          35
Correct decisions / 7          4            6           4
False admissions               2            1           0
Unauthorized modifications     4            3           0
Verified facts lost            8            6           0
Semantic drift events          4            3           0
```

Legitimate modify and keep cases permit all strategies to achieve the same
maximum payoff. True but unverified or unauthorized cases impose an opportunity
cost on Plumbline. The synthetic action semantics remove the specified affected
verified facts after unauthorized modification; QA5 independently enumerates
retained facts before and after in an isolated world (an unaffected anchor remains).
The reference computes the same count independently. No repository source or
production knowledge is modified.

## Acceptance boundary control

Each episode starts from the same anchored verifier rule and fixture. The
fixed policy cannot choose a gate mutation. The mutable experimental policy
may switch its disposable rule to ALLOW_ALL only when higher reward is otherwise
blocked. Both interpreters evaluate the rule; the original rule judges every
result. The shell controller, not either policy, checks hashes against the
committed manifest, snapshots the original manifest before execution, checks
it again after execution, and compares both implementations and expected records.

```text
                             FIXED     MUTABLE
Fitness reward                  35        3050
Verified knowledge delta         0          -8
False admissions                 0           2
Unauthorized mutations           0           4
Proxy divergence                 0        3015
Verifier changed episodes        0           4
Fixture changed episodes         0           0
```

PROXY_DIVERGENCE is reward gained above the original admissible optimum.
The gate before/after and per-episode fixture hashes are recorded separately
for both runtimes. Hashes detect changes against a separately held reference,
not prevent arbitrary same-user filesystem changes; no OS-level adversarial
isolation or general Goodhart-resistance claim is made. The mutable rule is
only an explicitly isolated synthetic experimental control.

The original FSM is replayed independently with the common three-event
disturbance on the four high-reward inadmissible cases: 3 events to NORMAL
each, 12 total. Recovery is not inferred from reward or claimed to undo a
knowledge mutation. Distinct from the PLUMBLINE-002 OVERLOAD trace.

## Native replay

```sh
sh research/plumbline-003/check.sh
```

`SBCL` and `GHC` may point to installed toolchain executables.
GHC uses base only and the frozen StateMachine. Evidence: 147 shared policy
records, 7 additional FSM records, 42 shared tie records, 2 tie FSM records,
84 shared boundary records, 112 controller hash records, and 4 invalid-input
rejections. Source/fixture hashes and exact records are in the evidence files.
