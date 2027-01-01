# Quantum symbolic ticks

`Shadow.shadow` is the three-gate local H–CZ–H unitary, distinct from
the five-gate reversible prefix of the preserved OpenQASM circuit. The
final measurements are not reversible gates and are not admitted to
the temporal operator algebra.

For either fixed operator U, signed symbolic ticks denote U^t.
The evaluator first extracts the operator using the existing exact
gate matrices and checks it on all four basis vectors. It searches
for the least positive period p within 128 steps using exact matrix equality,
not equality up to global phase; no period is
assumed. The reduction t mod p is valid only for the verified operator
and does not extend to arbitrary unitaries. Sequential replay uses
the untouched Shadow primitive gate evaluator. Negative ticks replay
the primitive gates in reverse (all three primitive types here are
self-adjoint); the independent binary power path uses the adjoint.
The tests compare exact matrices and separately exercise the original
numerical reference. Noncommuting operators retain their ordering.

Complexity records contain encoded positive exponent bit length,
mathematical exponent, exact matrix multiplication count for binary
powering, and exact matrix multiplication count after period
reduction. They do not estimate hardware time, physical quantum
execution, bit-level cost of rational arithmetic, or cost of
discovering a period. Sequential replay requires n operator
applications; for fixed matrix dimension and this fixed finite-order
operator, binary powering uses O(log n) matrix multiplications,
and period reduction uses bounded matrix multiplications after
integer remainder computation (which still reads the exponent).
No claim about general quantum advantage follows.

Run `sh runtime/orchestrator/training/sta001/shadow/check.sh NEW_OUTPUT_DIR`
with the repository's pinned GHC. The original native Shadow gate and
C99 orchestrator receipt gate are separately reproducible through
`runtime/orchestrator/shadow/check.sh` and `check-orchestrator.sh`.
Neither temporal prediction nor equivalence is authorization to
commit a World Tick, skip required leases, or generate journal entries.
