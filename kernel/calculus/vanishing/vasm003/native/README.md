# VASM-003: bounded composition of independently qualified memory artifacts

This gate evaluates 16,384 identical, independently qualified zero-polynomial
components with the existing VASM-002 resident VM. The linked monolithic
16,384-module object is not assumed executable. Its original stack limit is
1,024 entries and the original component leaves a stack value at each
assertion. A composition of 16,384 independent *observations* is instead
partitioned into resident images of 1, 16 or 64 modules.

The reused fixed component is
`(x - 2)(x - 2) - (x^2 - 4x + 4)`, with native PUEIR evidence of exact
polynomial identity. The fixed 20-opcode body pushes all inputs from its
own image's symbol/literal operands, reads only its own stack values,
reaches four live local stack slots and leaves exactly one zero value.
Verification of image digests accesses immutable image sections, not prior
polynomial values. Concatenation drops each internal HALT. For these exact
body bytes, the local-suffix invariant ensures no prior result is consumed;
for n repetitions the expected live stack peak is n+3. This does not prove
partitionability of other bytecode, cross-component data flow, generalized
VM equivalence, or equivalence of verification digests from different
objects. Each separately loaded object must pass its own original digest
verification.

At build time, pinned VASM-002 code is regenerated with only additional
stack high-water and first-cleanup depth observations. The original
dispatch and original polynomial arithmetic are still reused. Exact
input instruction bytes, repeated-body count, depth requirements, and
independent PUEIR results are checked before runtime. For each partition,
the original trace is captured and compared byte-for-byte to independently
qualified original CLI trace. Each emitted component observation is parsed
from its actual ASSERT_ZERO plus VERIFY_PROOF trace and includes its local
instruction indices. All partition decoded-image digests remain unchanged
and each invocation uses fresh mutable stack/interner state. The complete
component result sequence is compared for all three chunk sizes.

A separate negative schedule runs one 16-component positive partition,
then the original linked 64-zero + one nonzero (-1) partition, followed by
a planned positive partition. The failure is observed, its prior successes
are retained as unadmitted observations, and the final planned partition
is not executed. There is no authoritative output, claimed WORM history,
synthetic intermediate receipt, execution-lease issuance, or enlarged
stack. All evidence records remain UNADMITTED.

## Reproduce

```sh
sh check.sh VASM002_SOURCE ORIGINAL_VANISH_LISP QUALIFIED_VASM001_CORPUS QUALIFIED_VASM001_SCALE NEW_OUTPUT
```

CPU affinity defaults to 4 (CPU override allowed). Stages are measured in
actual nanoseconds: resident image open, execution including trace formatting
and capture, independent trace/digest checks including writing observation
rows, and close. External process elapsed time/peak RSS includes setup and
all output. These measured workloads do not establish asymptotic throughput
or speedup for arbitrary components. Raw observations and deterministic
replay manifests are distinct from timing observations.
