# T4B · Array and circuit transfer

T4A remains an independent exact cellular reduction lane. T4B uses the
existing pinned Dex LLVM backend, PUEIR exact algebra, native QA5,
restored SBCL memory and the existing Go admission path. Original
mathematical sources, circuit fixtures and historical counterexamples
are not edited.

## Scope and arithmetic

- Array fixtures: fixed shapes, explicit periodic stencil boundary,
  scan identity versus padded fold, ordered outer/matrix/Kronecker
  products. Comparisons are exact for the chosen representable integer
  and dyadic values; this is not a universal floating-point proof.
- The historical threshold amplitude transition is a scalar nonlinear
  cellular rule, not an 8-by-8 unitary. Its norm-changing witness is
  retained as negative evidence, not a quantum gate.
- Circuit fixtures: explicit least-significant-qubit index convention,
  with control/target mappings stated in the circuit lane. Native Dex
  F32 probability results are compared to independent Haskell at a
  pinned componentwise absolute tolerance. Exact Haskell algebra and
  numerical execution are distinct lanes. QASM emission is not compiler
  acceptance, state-vector simulation is not hardware execution, and
  no manifold QEC workload is admitted.
- A TNS_ training record extends the existing canonical Go
  serialization policy: domain, dimensions, type, operator, input,
  output, exact/approximate classification, pinned bound, versioned
  fixture signature, backend and source provenance. It uses exact
  rationals in the comparator, preserves refuted claims separately and
  does not grant production authority. A finite fixture signature is
  not a global semantic equivalence proof.

## Reproduction

Recover the archived Dex compiler, source tree and runtime bitcode
using the pinned artifacts described in `array/dex/validation/recovery/`.
Set `DEX`, `DEX_ROOT`, `DEX_SHA256`, `DEX_UPSTREAM_MANIFEST`,
`GHC`, `SBCL`, `SBCL_HOME`, and `OMEGA_GO` to verified native paths.
A writable `XDG_CACHE_HOME` can reuse the Dex prelude cache; never
substitute a different compiler or bypass the source hash gate.

```sh
make check-training-t4b T4B_T1_SHARD=/path/to/t1 \
  T4B_T3_SHARD=/path/to/t3 T4B_OUT=/path/to/new-output
```

The initial transfer task runs predictions before the exact evaluator
generates expected labels. The same supplied laws and analogical
mapping rules are present in both cohorts; only the pretrained cohort
receives the three admitted cellular relation facts. Analogy-derived
predictions remain isolated hypotheses until independent comparison.
The continued restored world receives only verified observations from
the Go positive stream. The original T1 memory record is checked again.
These bounded tests do not establish autonomous mathematical discovery
or general cross-domain intelligence.

Raw observations, prediction freezes, negative records and restored
images remain private; public evidence consists of aggregate records,
source hashes, reproducible commands and artifact digests.

## Expanded blinded transfer

The initial 13 prompts remain fixed. A separate 16-prompt plan covers
APL, matrix and tensor algebra, circuit/Shadow identities, and exact
resonance. The same prediction mechanism is used; newly executed
native/reference producer results label the expanded prompts only
after the prediction freeze.

```sh
make check-training-t4b-expanded T4B_T1_SHARD=/path/to/t1 \
  T4B_T3_SHARD=/path/to/t3 T4B_OUT=/path/to/new-expanded-output
```

Set `DEX_CACHE_SEED` to a compatible verified prelude cache directory
if available. The two native replay lanes copy it separately; no
cached expected target labels enter the prediction phase.

| Evaluation | Fresh correct / refuted / abstain | Pretrained correct / refuted / abstain |
|---|---:|---:|
| Initial 13 | 5 / 0 / 8 | 9 / 2 / 2 |
| Expanded 16 | 6 / 0 / 10 | 10 / 5 / 1 |

The initial catalog-guided hypotheses matched 4/6, and the expanded
catalog-guided hypotheses matched 4/9. The supplied-law deductions
account for 5 and 6 correct predictions per cohort, respectively.
The independent computational baselines yield exact target verdicts
for all 13 initial and 15 expanded prompts; the physical mapping
prompt has no established reference and both cohorts abstain. These
are deliberately selected finite workloads, not accuracy estimates
for arbitrary mathematical problems. Refuted analogies are isolated
in the negative stream.

Full serialized digests can change when a source-bound training envelope is issued against a new verifier dispatch identity. T0–T3 computation and relation parity were replayed separately; the archived earlier envelopes and hashes remain unchanged.

The bounded Dex translation exercises fixed dimensions only. General dependent-shape polymorphism, arbitrary complex states, an OpenQASM compiler run and physical quantum execution remain outside this qualification. No positive manifold-QEC record is emitted.

The post-admission save/restore experiment replays the verified native
continuation fixture into the actual original T1 SBCL image, checks
the native ledger against the independently matched continuation, and
saves that equivalent post-admission world. A fresh process loading
the saved image checks canonical knowledge and answers new queries.
It does not claim identical allocation addresses or process identity.

```sh
make check-training-t4b-persist T4B_T1_SHARD=/path/to/t1 \
  T4B_CONTINUATION=/path/to/verified-run/continued \
  T4B_OUT=/path/to/new-post-admission-output
```

The expanded replay persists two separate post-admission contexts:
four acquired catalog matches, and ten verified target-specific facts
(four acquired plus six supplied-law confirmations). Restored queries
over the ten facts exercise APL, tensor, circuit, matrix and resonance
relationships without granting authority to the five refuted or the
unestablished physical-mapping claims.
