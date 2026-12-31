# Shadow Operator — exact two-qubit circuit model

The supplied [OpenQASM 2.0 source](../../../quantum/qasm/shadow_operator.qasm)
is retained with its original gate order and interpretive comments.
The Haskell model consumes the actual file through a deliberately
restricted, fail-closed reader for this frozen circuit. It does not
claim general OpenQASM parsing or compilation.

```text
|q1 q0> basis order: 00, 01, 10, 11

|00> -- H0 -- CX0,1 --> (|00> + |11>)/sqrt(2)
     -- H0 -- CZ0,1 -- H0 --> (|00> + |10>)/sqrt(2)
     -- measure q1, then q0 --> 00 or 10 with probability 1/2 each
```

The exact algebra is the existing PUEIR module
`Pueir.ExactAlgebra` over Q(sqrt(2), i). The independent comparison
uses the existing `Semantics.applyCircuit` with its 1e-9 tolerance.
The model explicitly embeds gates using q0 as the least-significant
bit; it does not reinterpret a fixed matrix under another endianness.

The middle H-CZ-H sequence equals CX with q1 as control and q0 as
target. It is self-inverse, not recursive. The first two gates prepare
a Bell pair with nonzero amplitude determinant. The shadow sequence
produces a separable state BEFORE measurement. For this input only,
q0 is deterministically zero, independent of the outcome of q1.

| c1 c0 | Exact predicted probability |
|---|---:|
| 00 | 1/2 |
| 01 | 0 |
| 10 | 1/2 |
| 11 | 0 |

Measurement is ordinary computational (Z) basis measurement. No
orthogonality to an independently specified HellLoop invariant,
physical paradox, theta constraint, annihilation, or OS process
termination follows from the circuit. The supplied SIGKILL label is
interpretive only. No signals or process-killing operations are added.

## Native gate

From the repository root:

```sh
make check-orchestrator-shadow
```

The gate checks the frozen QASM syntax and sequence, exact amplitudes,
normalization, Bell entanglement, final separability, all four Born
probabilities, ordered projections, malformed inputs, all four basis
vectors for the reverse-CX identity and involution, and all six
unitary prefixes for each of the four basis inputs against the
independent numerical implementation (56 checks planned).

Status at import: source and test harness added; native GHC execution
not yet performed. The probability table above is an algebraic
prediction, not an observed test log or quantum hardware experiment.

## Orchestrator boundary

This is a pure circuit calculation, not an execution capability or a
proof of G1–G7. It is separate from the C99 task scheduler and ATS
authority, and cannot grant authority or change the persistent
journal. No photon experiment or holdout is accessed.
