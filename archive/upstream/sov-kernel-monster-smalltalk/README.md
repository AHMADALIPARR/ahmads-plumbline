# Sovereign Smalltalk source recovery

Upstream: [SNAPKITTYWEST/sov-kernel-monster](https://github.com/SNAPKITTYWEST/sov-kernel-monster/tree/67714b41708660edd69647498f1a7f8a20b96067/smalltalk), commit `67714b41708660edd69647498f1a7f8a20b96067`.

All five tracked files under upstream `smalltalk/` and all four root license files are preserved without modification in this isolated archive. Copyright: Ahmad Ali Parr — Bel Esprit D'Accord Trust; preserve the original Sovereign Source License v3.0, FSL and institutional notices. No relicensing, runtime dependency, or broader usage grant is asserted. No training/evaluation use is admitted by this recovery.

| Source | Responsibility |
|---|---|
| BobQuantum.st | BOB C ABI library, RNG, lattice, state, Hamiltonian, world, complex/matrix support |
| QuantumVortex.class.st | Vortex object state, neighbor relationships, phase and observation |
| VortexLattice.class.st | Grid and local Hamiltonian/evolution scaffold |
| WatsonAgent.class.st | Perception, belief, confidence and goal queue scaffold |
| CMakeLists.txt | Upstream build/install declaration (not a runtime validation) |

## Qualification ledger

- Upstream source and license Git blobs: 9/9 exact destination object identities at recovery.
- GNU Smalltalk 3.2.5 recovered from the official Debian archive into isolated temporary storage; positive control passed. Four original Smalltalk files each produced load diagnostics (all exit 0 despite errors). A separate pure math derivative passed six checks; see `derivative/REPLAY.md`. Pharo and Squeak remain unavailable.
- No BOB native ABI invocation, VM image restoration, physics claim, agent training, authorization, or World Tick credit.
- No changes to Plumbline's existing panic FSM, Vortex runtime or frozen learning baseline.

## Source-review obligations for a separate derivative

- `BobQuantum.st` ends mid-method in `Matrix >> column: c [\n    | arr`; exact original tail preserved. A separately inferred suffix completes it, but the original dialect remains incompatible with GNU Smalltalk.
- The upstream CMake target only depends on `bob_quantum`, and installs only `BobQuantum.st`; it does not validate or install the three Vortex/Watson classes.
- The Vortex and Watson classes call `BobRNG new seed:`, `integerFrom:to:`, `uniform` and `normal`; the recovered RNG exposes `initializeWithSeed:`, `nextIntegerInRange:to:`, `nextDouble`, `nextGaussianWithMean:sigma:` instead. Reconcile against the real ABI, not a mock FFI.
- VortexLattice allocates a two-dimensional array while accepting three dimensions and adding z-direction neighbor offsets; its accessor ignores z. It also calls an `energy:` setter absent from QuantumVortex. These are source-review findings, not executed failures.
- QuantumVortex measurement uses global Random rather than the seeded lattice RNG. Deterministic replay and explicit state validation are outstanding.
- Scalar phase averaging and neighbor counts are not established quantum entanglement or von Neumann entropy. Do not grant quantum or biological execution credit.

The existing panic/Vortex image restoration and authority boundary stay in `runtime/panic/` and `runtime/vortex/`. Source recovery makes the intended class model auditable without replacing either. A separately qualified derivative can map object snapshots and bounded transitions to the existing PUEIR/QA5 admission path; only existing authority can commit a world state. The original source remains locked.
