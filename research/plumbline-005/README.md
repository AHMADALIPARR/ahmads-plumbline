<!--
SOVEREIGN LEVIATHAN NODE LICENSE
License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
-->

# PLUMBLINE-005 — Persistent linear authority

Baseline `898f21f19ac99680809f091b8e86d2917a8d966f` (merged PR #13).

```text
QA5 proof ancestry + Vortex vote -> bound verdict + evidence digest
                                   |
                          ATS checked verdict
                                   |
                      single locked registry namespace
                                   |
      Haskell WORM replay/plan -> indexed ATS conservation proof
                                   |
     retain evidence objects -> fsync -> atomic journal rename -> fsync
                                   |
                    authoritative authorization history
                                   |
       Poplog checkpoint head -> restore -> cancel old live authority
```

The registry is one canonical, owner-controlled local directory. Its
namespace is a fixed 64-hex identity; serials are monotonically issued,
never reset on process restart. The journal is the authoritative state;
no raw ATS capability is serialized. A fresh ATS capability is constructed
only after the locked journal validates the pending transaction and is
consumed before publication. The persistent capability identity is
(namespace, serial, issuance epoch). Restore advances the epoch once,
cancels all prior live entries, and preserves committed/cancelled history.

Each journal event uses Ω length-prefix framing and existing SHA-256,
binding namespace, sequence, predecessor seal, operation, serial, epoch,
artifact and auxiliary digest. The Haskell reducer validates the complete
history and planned append, including referenced content objects. ATS
independently checks the count transition and proves

`issued = live + committed + cancelled`

for issue, commit, cancel, and restore. The C layer does not decide
admissibility. It serializes concurrent native processes with a stable lock,
retains independently hashed evidence objects before publishing a journal
that references them, checks that the previous bytes remain its exact prefix,
and publishes one appended record via file fsync, atomic rename and directory
fsync. A rejected request cannot modify the authoritative journal. Unreferenced
objects or temporary files can remain after crashes; they confer no authority.

The controller is trusted to select the canonical registry root, original
planner executable, and reference producer. The process-death controls cover
before rename, after rename, and after directory sync but before acknowledgment.
An uncertain publication requires replay, not blind retries. This is not a
literal storage power-loss test, distributed consensus, protection against
same-owner file replacement/whole-store rollback or an arbitrary hostile
planner. External side effects are not atomic with this log; the commit in
this experiment is the authoritative journal transition itself.

## Native restoration

The actual Poplog image stores a reference to a prior authorization head
inside the existing world evidence. After a later commit and issuance, native
restore advances the world epoch. The Haskell replay requires the restored
state's checkpoint head to be an authenticated ancestor in the current
journal and binds physical image and canonical state digests as retained
objects. It cancels old live entries without reviving a capability consumed
after the checkpoint. No change to the original Poplog lifecycle or panic FSM.

The live evidence gate runs QA5 proof ancestry and actual Vortex votes;
the base-only binding uses the existing Ω/PUEIR canonical wire contract.
Its witness is a bounded native QA5/Vortex fixture, not a claim about arbitrary
live agents or the authority of a hash. Positive and negative verdicts are
recorded separately in `live-evidence/`.

## Replay

```sh
sh research/plumbline-005/live-evidence/check.sh
sh research/plumbline-005/authority/check.sh
```

Use the existing native ATS/Postiats, GHC, SBCL, GNU Smalltalk and Poplog
runtimes. The fault-injection macro is enabled only for the process-death
test binary; the ordinary build has no fault hooks. The original Liquid
proof gates are separate from these runtime checks.

No compiler rewrite, no GitHub Actions changes, no new proof axioms or
unsafe casts. Scope: one trusted local namespace and finite bounded journal
(4 MB journal, 1 MiB retained object, at most 10,000 issued capabilities).
