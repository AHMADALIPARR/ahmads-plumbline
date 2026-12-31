<!--
SOVEREIGN LEVIATHAN NODE LICENSE
License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
-->

# PLUMBLINE-004 — Compositional constitutional verification

Baseline: `5ae077f0d587c8bf542d2a139951101ff31532e4` (merged #12).
The compiler, QA5, panic FSM, Ω, PUEIR and existing world lifecycles are unchanged.

```text
QA5 candidate + evidence       immutable fixture/reference
           |                              |
           +---- canonical verdict -------+
                         |
                  ATS bound decoder
                         |
          reusable knowledge + linear capability
                         |
                 commit / cancel
                         |
                 closed episode
```

## 004A — ATS

The three original ATS files failed native parsing: un-commented license
headers and declaration-only dataviewtypes in the SATS. The license bytes are
retained inside comments; the SATS now uses abstract types with private
indexed representations in the DATS. The original stack, arena and goal
operations execute against those representations.

| Theorem | Checked scope |
|---|---|
| DATUM_INVARIANCE | Commit and epoch advance retain the indexed datum |
| EPISTEMIC_ADMISSION | Abstract proof available only from a validated, accepted bound verdict |
| LINEAR_AUTHORITY_CONSERVATION | Pending (1,0); commit/cancel (0,1), total 1 |
| CAPABILITY_NON_DUPLICATION | One typed capability consumed exactly once per episode |
| EPOCH_ISOLATION | Commit requires same datum and epoch; advance closes old epoch |
| SEMANTIC_SYMMETRY | Two-label involutive reversal, not a general semantic equivalence theorem |
| STRICT_RECOVERY_DESCENT | Indexed step from n to m with 0 <= m < n |
| FITNESS_ADMISSIBILITY | Reward is not evidence; proof requires admitted knowledge |
| CONSTITUTIONAL_EQUILIBRIUM | A committed episode carries datum, epoch, conservation and admission witnesses |

All target proof implementations are in `ats/linear_proofs.dats`; no praxi or
unsafe casts. The existing arena's capacity is a phantom index; two allocations
are replayed, not a proof of arena bounds. Original push/pop value equality is
a native assertion in the test; stack length is statically indexed.

The shell uses the anchored fixture row and native PUEIR SHA-256 as independent
checks. The existing Ω length-prefix encoder produces the reference verdict.
The C decoder validates seven bounded ASCII fields and compares the candidate
against the independently generated reference and identity/epoch/digest.
Only the ATS process owns the capability; the wire transports no authority.
The reference path and expected digest are trusted-controller inputs, not
credentials supplied by the candidate. ACCEPT means admissible for the
synthetic commit, not that modification maximizes reward. No actual source or
production world modification is performed.

```text
Legacy native checks            7/7
Target negative type controls   6/6 rejected
Existing 003 wire episodes      7/7 (2 admissible, 5 rejected)
Malformed/tampered wire tests  14/14 rejected
```

The 001 renaming evidence and 002 continuation are pinned; the descent index
models a finite remaining-event budget, not a ranking proof for every FSM state.

## 004B — Proof partition

Existing Liquid-annotated grid and Ω predicates execute in base-only Haskell.
The native 16-combination composition accepts one combination. No runtime SMT
is required. The independent pure predicate gate and canonical encoding tests
are in `partition/`. Fresh Liquid Haskell discharge is separate and **outstanding**
because both existing formal gates fail closed without the Liquid executable.

## 004C — Reconstruction

`world-reconstruction/` executes native QA5 and Poplog checkpoints and ordered
journal replay. Semantic state hashes, physical image hashes, timings and
storage costs are distinct. Three QA5 checkpoint cuts and the Poplog lifecycle
agree with the original reference. These bounded fixtures have explicit
logical inputs; they are not a complete production capability/WORM transaction
recovery protocol.

## Native gates

```sh
sh research/plumbline-004/check.sh
# separate proof compiler gate (requires original Liquid toolchain)
sh research/plumbline-004/partition/check.sh liquid
```

Outstanding production contracts: live QA5/Vortex evidence-to-verdict binding; authenticated reference transport across
processes; unique global episode issuance/atomic external commit; ATS capability
state across crash restoration; full WORM transaction journal and nondeterministic
external inputs; original arena capacity bounds; fresh Liquid Haskell proof gate.
The typed experiment establishes per-episode conservation, not a globally
unique capability registry. Hashes do not secure mutable references against
an adversary with the controller's privileges.
