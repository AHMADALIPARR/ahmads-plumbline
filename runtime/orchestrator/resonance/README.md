# Entropy-admitted C99 resonance orchestrator

The original imported `../orchestrator.c` remains the independent historical
simulation and smoke gate. This implementation executes bounded add,
equality verification, quadratic-field norm, and arena-store operations.
It is a cooperative logical-agent controller, not a concurrent OS process
launcher or a production authority integration.

```sh
make check-orchestrator-resonance
make -C runtime/orchestrator/resonance verify
```

## Contract

| Resource | Bound |
|---|---:|
| Agent slots | 32 |
| Task slots | 256 |
| Fixed-point scale | 1,000,000 |
| Arena bytes | 16,777,216 |
| Signed in-memory records | 65,536 |
| Committed ticks | 10,000 |
| Population Shannon entropy | 0.20 nats |

Priority order is critical, high, normal, low; insertion order breaks task
ties. Eligibility requires all requested capability bits. Among eligible
agents the exact cost is completed-tasks + cyclic class distance × TRS/400,
where TRS=(872φ+534)/5 and φ²=φ+1, recovered from the existing
OmegaResonance source. The comparison of signed quadratic-field pairs uses
integer squares, no floating approximation. Equal scores favor the lower
agent index. Greedy matching is deterministic, not an optimal matching or
starvation-freedom theorem.

At each committed phase the seven-state population histogram must be
uniform, or have one outlier among 20–32 agents. The latter is certified by
H ≤ 1/20+3/n ≤ 1/5, emitted as a rounded-up integer micro-nat bound.
Every histogram in the declared finite domain is tested against a separate
long-double Shannon reference. Invalid mixed phases fail transactionally;
capability blockage, incomplete resource allocation, task failure, and
entropy rejection are explicit statuses. No convergence claim is made.

The 32×256 Cartesian assignment array is reconstructed from four priority
regions before committing every phase. All seven C array operations use
bounded integers, checked intermediates and transactional outputs.
The rational Lean algebra is exact; C scaled multiplication truncates
toward zero and conservatively rejects overflowing intermediates.
Only the exercised integral fixtures and entropy table are credited as
direct cross-language parity.

## Signed journal

The engine has no network, filesystem, wall-clock or RNG calls. The CLI
prints native results; the core receives a caller-provided signing seed and
uses logical sequence/tick values. The demo seed is deliberately public
and must not be used for deployment. Canonical SHA-256 bytes include sequence,
event, actor, task, payload and previous digest, excluding C padding.
Every digest is signed using Ed25519. The verifier validates every signature,
sequence, digest, link and the caller's trusted count, public key and head.
The cryptographic sources are pinned and statically compiled; no external
runtime package is needed. See [provenance](crypto/PROVENANCE.md).

An in-memory journal is not durable immutable storage. Its append-only API
and signed chain detect tampering under a separately authenticated anchor.
No claim is made of key protection, rollback prevention without a trusted
anchor, crash-atomic persistence, or a formal cryptographic proof. G7 remains
UNSEALED. The source-level formal model is not a complete C semantic
refinement or production ATS authority grant.

## Cellular expansion

The [generation controller](generation/) executes real finite cellular blocks
through the same C99 workers and append-only signed journal. A separate
[entropy controller](../../../verify/entropy-controller/) certifies binary
decision entropy independently of seven-state occupancy or cellular entropy.
All original G1–G7 files, gates and source identities remain unchanged.
