# Sovereign entropy and cellular admission

Upstream revision `6ea4ee356268f731188694503a5a00a320b190fd` is preserved
under `upstream/` with its original license and exact checksums.
The Python constants and scheduler are archived reference text only, not
runtime dependencies. The supplied original theories are not modified.

```sh
make check-entropy-original           # original Lean and Agda, fail closed
make check-entropy-revised            # independent witness and certified bounds
make check-entropy-generations ENTROPY_GENERATION_OUT=/tmp/entropy-run
```

The Lean targets require the same pinned Lean 4.19/Mathlib environment as
`verify/orchestrator/`; original Agda uses the native executable and data
directory. The generation gate requires the verified GHC/base and Dex
executable and source/data directory (DEX, DEX_ROOT, DEX_SHA256). It also
replays the original Dex fixtures and Shadow circuit.

## Cooling certificate

Let F be the nonnegative integer count of unsatisfied equal-spin edges;
let margin d be a nonnegative scaled integer, in millionths. The supported
schedule is the original ICP default:

T(F) = 0.1 + 0.9 exp(−2F).

The original statement T(1) ≤ 0.2218 is independently refuted; the exact
value is approximately 0.2218017549. This is a rounding error in that
specific assertion, not a refutation of the binary entropy bound. The
original Lean import-only mechanical repair also has elaboration errors.

`CoolingCertificate.lean` proves 135335/10⁶ ≤ exp(−2) ≤ 135336/10⁶ and
directed floor/ceiling recurrences for all nonnegative F. C99 carries the
temperature enclosure with integer multiplications/divisions; the
stabilized 0/1 pair is proven invariant. For F=1 the emitted interval is
[221801,221803] micro-temperature units.

Admission requires d ≥ 4 × upper rounded T; the analytic certificate
proves 0 ≤ H(exp(d/T)) ≤ 0.1 nats ≤ the unchanged 0.20-nat limit. Otherwise
the decision is unqualified and abstains. This is a conservative sufficient
condition, not an assertion that every rejected decision exceeds the limit.
Haskell independently calculates integer bounds and exact frustration
counts. The 14-row Lean evaluation checks actual native bound values.

| Entropy domain | Contract |
|---|---|
| Agent population | Existing seven-state ≤0.20-nat gate, unchanged. |
| Binary execution decision | Conservative temperature/margin certificate above. |
| Spatial cellular field | Not constrained by the decision gate; emergent structure is not suppressed. |
| Quantum operation | Exact Shadow amplitudes and measurement probabilities; not conflated with binary admission entropy or population entropy. |

The pinned CUDA-Q source counts equal spins as frustration F and uses
negative ZZ coupling. Algebraically ∑ZZ = 2F−E and −∑ZZ = E−2F.
For minimization of equal-spin frustration the compatible sign is positive
ZZ, up to the additive constant. Lean proves the identity; C99/Haskell
execute the finite edge-count examples. The CUDA-Q reference and its sign
are preserved unchanged and are not claimed natively executed.

## Limits

The independent formal contracts establish the mathematical interval and
conditional admission, and abstract commit equality. Native parity does
not establish a complete C semantic refinement, correctness of arbitrary
caller-provided evidence, or convergence of a blocked scheduler. The
original Lean and safe Agda gates remain nonzero. No G7 production seal,
ATS execution authority, durable WORM/Poplog restoration, or hallucination
elimination claim is granted.
