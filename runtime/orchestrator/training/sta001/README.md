# STA-001 — Sovereign Symbolic Time Algebra

Symbolic time is an operator exponent, not a physical clock, scheduler tick,
committed World Tick, or permission. For a fixed map A, define E(0)=I and
E(t+s)=E(t)∘E(s). This is a monoid action for natural ticks; signed ticks
require an independently established inverse. Across different operators
composition retains explicit order. A finite orbit may have a nonzero
transient, so reducing every exponent modulo its eventual period is invalid.

| Lane | Model | Native reference |
|---|---|---|
| Symbolic expressions | Typed-by-convention temporal heads; no authority | Original symbolic kernel, fresh restored SBCL |
| Rule 90 | GF(2)[x]/(x^w−1), A=x+x^-1 | Original Lisp/Haskell episodic step; native Dex CAReconcile |
| Shadow | Fixed exact local unitary and reversible circuit prefix | Original Shadow gates and PUEIR exact matrices |
| Learning | Frozen speculative QA5 hypotheses, independent exact labels | Existing Go typed admission, original SBCL world |
| Authority | Operational World Tick and lease conservation | Original C99/ATS/independent Haskell gates |

The [Rule 90](rule90/README.md) and [Shadow](shadow/README.md) contracts
specify the bounded experiments. For encoded exponent bit length b, the
Rule 90 shift method uses at most b rotation-XOR stages. In the fixed
four-dimensional unitary model, binary powering uses O(b) matrix
multiplications before period reduction; remainder computation still reads
the exponent. Neither counts arbitrary-precision bit work as constant nor
establishes quantum advantage. The timings measure process wall time
including launch, not a general hardware complexity claim.

The expression fixture composes same-operator terms only; differing widths
and operator identities retain ordering. These are unadmitted symbolic
terms, not runtime type certificates or leases.

The exact three-gate local Shadow operator and the five-gate unitary prefix
are distinct. Measurement is not included in reversible powers. No
physical-time correspondence is assumed.

## Reproduction

Use the pinned native GHC, SBCL, Dex and Go toolchains from T4B, ATS/Postiats
and C99. Supply the verified T1 core and T4B all-observed continuation from
the private archive, not a serialized answer substituted for a world.
Set the existing GHC, SBCL, SBCL_HOME, LD_LIBRARY_PATH, OMEGA_GO, GOCACHE,
DEX, DEX_ROOT, DEX_SHA256, DEX_UPSTREAM_MANIFEST, DEX_CACHE_SEED and PATSHOME
environment variables for their installed locations. The qualified Dex cache
seed is independently hash-checked before copying.

```sh
make check-sta001 STA_T1_CORE=/private/learned.core \
  STA_T4B_OBSERVED=/private/expanded-final/all-observed \
  STA_OUT=/private/sta001-fresh
```

The symbolic evaluators do not receive a registry or signing authority.
The independent operational regressions exercise the actual World Tick
successor rule (skipped ticks rejected), lease issuance and consumption
(including replay, expiry, revocation, stale epoch and scope rejection),
and signed generation replay. They do not commit a symbolic jump or
fabricate intermediate WORM records. Production G7 remains unsealed.

Learning uses explicitly supplied analogies and acquired premises;
catalog-guided hypotheses are not autonomous theorem discovery.
Negative hypotheses are preserved as counterexamples apart from positive
memory. Raw training records and native core images stay in the private
archive; published [evidence](../../../../evidence/training/sta001/)
contains bounded aggregate results and deterministic digests.
