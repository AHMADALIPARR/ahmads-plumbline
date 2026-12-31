# Native C99 orchestrator

The supplied Sovereign Multi-Agent Orchestration Engine is imported as
`orchestrator.c`. It is a standalone local scheduler prototype, not an
alternative implementation of Plumbline's ATS authority, authenticated
journal, native symbolic world or compiler.

## Build and replay

From the repository root:

```sh
sh runtime/orchestrator/check.sh
```

The smoke gate builds the actual C99 source with the system C compiler,
runs the original four-agent/four-task demo and checks its completion,
iteration count, and in-memory linkage report. It does not certify a
formal theorem. The shell uses a temporary build directory, removed on
exit; the C program requires only the C standard library. The original
printf formats target LP64 hosts (Linux x86-64/aarch64).

## Imported implementation

- 32 agent slots, 256 task slots, 4096 bytes per agent state.
- 16 MiB bump arena, 65536 in-memory audit records.
- Six-decimal fixed-point arithmetic, capability-mask matching and
  deterministic array-order scheduling.
- Bounded tick loop and simulated completion on every tenth tick.
- In-memory FNV-derived linkage records; original time-based metadata.

The source retains the supplied author attribution, air-gapped deployment
notice, architecture comments and original banner. Three mechanical
adaptations were made at import: add the missing opening comment delimiter,
include <stddef.h> for offsetof, and give the large orchestrator object
static storage duration rather than stack allocation. No scheduling or
mathematical behavior was intentionally changed. The original header's
formal claims and license notice are preserved as supplied, not endorsed
as proven or relicensed. Review the air-gapped-only license compatibility
with the repository's existing terms before merging.

## Qualification boundary

| Property | Actual implementation / outstanding obligation |
|---|---|
| Entropy | Current per-agent probability vector is one-hot, so the measured Shannon entropy is zero. This is not a bound on operational uncertainty or global state diversity. |
| Termination | Iteration cap bounds the demo; unmatched tasks can remain ready. No O(n²) convergence proof or real task execution is supplied. |
| Priority | Tasks are visited in insertion order; the task-priority bonus is constant across candidate agents for a given task. Priority-ordered dispatch is not established. |
| Arithmetic and memory | Fixed-size arrays and a bump arena are present; arbitrary-input overflow, bounds and lifetime safety are not formally verified. |
| Persistence | No memory mapping, file serialization or restoration is implemented in this source. |
| Audit | FNV expansion is not SHA-256; the unkeyed hash construction is not Ed25519. The verifier checks links and later magic values but does not recompute record hashes or authenticate payloads. The in-memory array is not durable WORM storage. |
| Locality | No network I/O calls in the supplied program; wall-clock timestamps prevent byte-identical replay without an explicit clock input. |
| Authority | Capability masks are scheduler eligibility, not linear ownership, proof admission or a production authority grant. |

The original simulation is intentionally retained. A subsequent integration
should bind task completion to actual native execution results and reuse
the existing Plumbline components: `kernel/symbolic/`, `kernel/calculus/`,
`runtime/poplog/`, `runtime/vortex/`, `verify/linear/`,
`verify/refinement/` and the persistent authority journal. Do not replace
the existing SHA-256 implementation with the imported FNV construction.

Native smoke execution and formal qualification are not credited at import.

## N-array formal completion gates

The supplied G1–G7 Lean specification and independent check are in
[verify/orchestrator](../../verify/orchestrator/). Run
`make check-orchestrator-lean` inside the restored pinned Mathlib
environment. This is distinct from `make check-orchestrator` (native
C99 smoke replay). No formal completion or C-to-Lean correspondence
is credited at import; see the verification directory for the original
contract and review findings.

## Shadow circuit model

The original two-qubit OpenQASM circuit is retained under
`quantum/qasm/shadow_operator.qasm`. The [Haskell model](shadow/)
uses exact PUEIR algebra and the independent numerical reference.
Run `make check-orchestrator-shadow` to check the frozen circuit.
This is a pure circuit calculation, not a scheduler action, OS signal,
or new authority gate. Native execution is pending.

## Entropy-admitted resonance reference

The original import above is retained without edits. The separate
[resonance implementation](resonance/) uses actual population entropy,
bounded task kernels, Cartesian priority partitioning, checked arithmetic
and SHA-256/Ed25519 signed in-memory journals.

```sh
make check-orchestrator-resonance
make check-orchestrator-revised-lean
make check-somatic-lean
```

The original `make check-orchestrator-lean` remains the fail-closed gate
for the unchanged supplied G1–G7 contract. The revised proof gate cannot
turn that failure into credit for the original assertions.

## SnapKitty LISP Machine frontend

The [recovered CRT terminal](frontend/) preserves the original xterm/Tauri HTML as a reference and provides a local HTML/CSS/JavaScript entry point. Open `frontend/index.html`. Native `lisp_eval`, `lisp_stats`, and `lisp_checkpoint` handlers must be recovered and qualified before live operation. No new interpreter or fake checkpoint state is provided.

## World ticks

The [world tick contract](ticks/) binds complete supplied snapshot bytes to a deterministic lease-scoped checkpoint manifest using existing C99 SHA-256. Run `make check-world-ticks`. Native snapshot serialization, durable ATS/WORM publication and authenticated restoration remain separate integration obligations.

## Episodic memory

The [recovered Lisp and Haskell episodic memory engines](memory/) retain exact transition evidence, rule induction, ranked recall and per-cell prediction provenance. Run `make check-episodic-memory` for the independent finite replay. Ingest only admitted transitions; live lease-scoped ingestion and authenticated world image restoration remain integration obligations.

### Connected native terminal

The local [CLI bridge](frontend/) routes commands to the existing Lisp,
Vortex and C99/ATS backends. `make check-native-cli CLI_OUT=/tmp/plumbline-native-cli`
runs the bounded native integration gate. Checkpoint publication remains
UNSEALED; the original cellular memory and execution kernels are unchanged.
