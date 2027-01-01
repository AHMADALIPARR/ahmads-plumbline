# JCL-GATE-001 — Algebraic job-control crossover

Status: native projection and exact readout qualified in the tested scope; full job execution remains pending.

The existing PUEIR v2 fixtures already assign the quantum gate type directly
to a JCL instruction's opcode (see
[format_v2_test.go](../../compiler/pueir/kernel/go/format_v2_test.go)
and [serialization5_test.go](../../compiler/pueir/kernel/go/serialization5_test.go)).
This lane makes that crossover explicit without replacing the existing
Turing records, v2 serializer, Haskell semantic authority or ATS registry.

| Gate job | Original code | Algebraic inverse | Overlapping control opcode |
|---|---:|---|---|
| H | 0 | H | SUBMIT |
| X | 1 | X | AWAIT |
| T | 5 | T-adjoint | BATCH |
| Rz(theta) | 10 | Rz(-theta) | Unassigned |
| CNOT | 11 | CNOT | Unassigned |
| T-adjoint | 20 | T | Unassigned; local PUEIR extension |

Keep the numeric values. Do not overload the control semantics of SUBMIT,
AWAIT or BATCH with quantum transformations. A raw uint16 cannot identify
the namespace. GateJob is an explicit caller-selected projection, bound
to the source circuit, instruction order, gate IDs and ordered operands.
The circuit retains rotation parameters; the instruction alone is not
a complete gate description.

## Implementation

[gate_jobs.go](../../compiler/pueir/kernel/go/gate_jobs.go) uses the original
constructors and canonical validators. ProjectGateJobs builds a manifest
with one instruction per gate; ValidateGateJobBinding checks exact positional
correspondence. EncodeGateJobFrame and DecodeGateJobFrame use the unchanged
QIP_ v2 codec and a domain-separated SHA-256 pin over the complete frame.
The caller must obtain the pin from independently trusted gate-domain
provenance. Neither a digest nor a valid manifest grants ATS authority.
No raw v2 record is automatically dispatched as either job or gate.

[gate_jobs_test.go](../../compiler/pueir/kernel/go/gate_jobs_test.go)
supplies mapping, binary round-trip, parameter binding, opcode overlap,
malformed gate and invalid correspondence controls. Run in a disposable
checkout from the repository root:

    cd compiler/pueir/kernel/go
    go test -run '^TestGateJob' -count=1 -v
    go vet ./...

Full existing regression should also be run in a prepared checkout.
The original gate projection tests and full Go regression pass under Go 1.24.4 in the qualified readout experiment.

## Reversible/algebraic state machine

In the supported unitary domain a gate job denotes a state transformation
U. For an ordered sequence U1, ..., Un, the composite acts as Un ... U1.
The inverse applies the adjoints in reverse instruction order. Reuse the
existing PUEIR/Haskell circuit semantics, including T-adjoint and the Rz
parameter convention; do not create a second evaluator. Qualify exact
finite Clifford/T fixtures and numerical rotation parity separately.
Measurement, external I/O, resource reservation, cancellation and commit
are not asserted reversible. A job-control loop is not a quantum gate.

## JCL-EXEC-001 follow-on

Bind the existing control namespace (SUBMIT through LOOP) separately to
typed Go control flow, bounded execution and existing backends. A parallel
schedule must preserve dependency order and use deterministic evidence
collection; it must not imply arbitrary quantum gates commute. Require
explicit operand schemas, error/timeout propagation, replay parity and
ATS refusal controls before any runtime dispatch is admitted. No new
job executor or gate evaluator is introduced here. No universal-machine
or quantum hardware execution claim. No Godot dependency: DreamPlanet
may consume qualified traces through a later optional frontend.

## Exact amplitude routing readout

The [qualified readout lane](readout/README.md) uses exact PUEIR-compatible
Q(√2,i) coefficients, hard eligibility filtering, strict squared-modulus
argmax, and optional seeded load balancing across equal maxima. It adds
two explicit Go readout dispatch operations without interpreting the
control namespace. The original projection and canonical frame tests
pass under the pinned native Go compiler; full job dispatch and general
JCL execution remain separate obligations.
