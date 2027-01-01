# Native OpenQASM / Scala recovery

The original three manifold files and historical Scala source stay at their
existing paths, byte-identical. The separate [revised QASM](revised/)
sources replace illegal array-shaped gate formal parameters with typed
subroutines, keep the ordered operations, and return measured syndrome
registers explicitly to the caller. Surface initialization is a reset
subroutine, not a unitary gate. Color Code is a definition-only library,
not a full 256-logical-qubit application. These are mechanical source
normalizations, not proven equivalences or validated QEC algorithms.
In particular, the historical recovery tables are unchanged.

The Scala [revised header processor](../../compiler/scala/revised/QiskitTranspiler.scala)
uses Scala 2.11-compatible APIs. It preserves the dialect and includes,
counts literal top-level register widths, and emits lexical operation
hints, not circuit depth. Optional theta binding replaces a single
top-level input declaration without changing its uses. It never routes,
decomposes, simulates or certifies a circuit. Existing outputs are not
overwritten.

```sh
make check-scala-header
make check-shadow-orchestrator SHADOW_OUT=/tmp/shadow-native-new
make check-openqasm3 QASM_OUT=/tmp/qasm-compile-new
```

For the last command provide QASM3_COMPILER (absolute path of a real
offline native OpenQASM 3 compiler adapter) and QASM3_COMPILER_SHA256
(the independently recorded adapter hash). Its two arguments are source
path and output artifact path; it must perform syntax and semantic
analysis and compile to a nonempty compiler artifact, returning nonzero
on errors. It must not merely copy or reformat input. Record the actual
compiler binary/version, dependency and adapter hashes alongside the
output archive. The gate checks a valid tiny circuit and an undefined-gate
negative control, records diagnostics from the preserved originals and
then compiles all three revised sources. No simulator or external service
is required. Do not attempt dense state-vector simulation of thousands
of qubits. Compilation does not establish fault-tolerant recovery.

The standalone Shadow orchestrator target reuses the existing GHC exact
gate, GenerationReference and C99 generation-check. Prior committed
evidence reports 56/56 native circuit checks and two signed Shadow
receipts; see [qualification](../../evidence/entropy-controller/qualification.tsv).
This target adds no new scheduler, authority or registry and does not
require native Dex. A typed signed test receipt is not a production ATS
grant or durable world commit. G7 remains unsealed.

The revised Scala and QASM sources and the new replay targets have not
been natively compiled in the edit environment. Record actual exit
codes and outputs in the qualification ledger before upgrading status.
