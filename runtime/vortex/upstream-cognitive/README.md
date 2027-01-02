# Panic/Vortex cognitive dependency

Connects the recovered upstream `WatsonAgent`, `QuantumVortex` and `VortexLattice`
to the existing GNU Smalltalk Panic FSM and VortexAgent image. The original
sources remain in `archive/upstream/sov-kernel-monster-smalltalk/original`;
the qualified existing `BobQuantumMath.gst.st` supplies Complex and Matrix.
The original BOB Fortran RNG is the independent reference for the image-resident
seeded RNG port. No native pointer remains inside the recoverable image.

Run the bounded production entry point:

```sh
sh runtime/vortex/upstream-cognitive/run.sh events.txt 42
make check-panic-cognitive COGNITIVE_PANIC_OUT=/tmp/new-cognitive-replay
```

One event per line: SHIFT, REDUCE, NO_ACTION, SYNC, TIMEOUT, ESCALATE_REQ.
The entire stream is validated before dispatch. The existing FSM decides
transitions; only logged accepted NORMAL work can run the upstream
perceive/reason/learn/decide/act/reflect cycle. RECOVERY buffers tokens;
SYNC can drain them; a drain ending outside NORMAL withholds modeled
cognition. ESCALATE remains terminal. The same image includes VortexAgent
identity and capability governance; simulated observations remain in Watson's
local graph, never promoted implicitly to VortexAgent knowledge.

Compatibility repairs: GNU dialect, explicit initialization, missing
energy setter, Complex magnitude/exp and Array2D-to-existing-Matrix
adapter, defined 2D extent (reject unsupported z), reciprocal neighbor
uniqueness, deterministic measurement RNG, normalized phase requirement,
exact-fraction state output to avoid old GST's float-printer failure.
The native image uses logical simulation state and seeded BOB-compatible
RNG rather than wall-clock entropy; known initial phase simulation is not
a physical quantum measurement/entanglement claim. The original sequential
Hamiltonian update order is preserved. The original entropy-named method
is a graph-degree ratio, not a thermodynamic quantity.

The replay compares 1,024 RNG upper-53-bit values with original Fortran,
checks the recovered math/lattice controls, dispatches a bounded 10-event
stream, compares independent fresh executions, then restores at every
prefix cut with the existing authenticated image-restoration driver.
No raw image is committed. PUEIR/QA5 admission of actual learning data and
MUTMAL receipt ingestion remain separate next integration obligations; no
new World Tick or authority claim.
