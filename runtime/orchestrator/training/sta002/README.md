# STA-002 — Polynomial time and temporal reduction

For an operator A and initial state s, a symbolic tick exponent n denotes
A^n(s). The goal is an independently checked expression for the same state,
not the deletion of committed history.

## Cost model

The input contains the state and the encoded nonnegative exponent (including
the sign where a verified inverse exists). For b binary digits and ring
width w, the Rule 90 identity in GF(2)[x]/(x^w−1) gives

```
A = x + x^(-1)
A^(2^k) = x^(2^k) + x^(-2^k)
A^n = product of the factors indexed by the set bits of n
```

Reduction of the shift offset modulo w, exponent parsing, integer operations
and the w-cell transformation count as computation. A single set bit does
not make the complete computation constant-time. Sequential replay is
measured only on bounded controls; a huge sequential workload not executed
is not a timing or extrapolated speedup.

For fixed exact finite-order quantum operators, reduce the exponent by the
verified least period before powering. The local Shadow period is 2 and
its five-gate reversible prefix period is 24. The measured circuit is not
unitary; arbitrary unitary periodicity or an efficient arbitrary quantum
simulation does not follow.

| Lane | Contract |
|---|---|
| Rule 90 | Native polynomial/shift predictions, independent exact references and bounded sequential controls |
| Shadow | PUEIR exact matrix powers, independent primitive gate replay, encoded exponent complexity |
| Learning | Frozen applicable-identity hypotheses, exact labels, existing Go admission and native persistent QA5 |
| Authority | Synthetic manifest rejection and original live ATS lease controls |

No route from symbolic exponent to commitment is added. World Tick records
actual committed progression; a candidate digest, symbolic equality or
claimed future state is not an ATS lease. The C99 witness specifically
rejects a 2^50 World Tick jump even with identical lattice bytes and a
structurally encoded candidate digest. The original ATS gate runs separately
against its own fixtures. No intermediate records or execution authority
are fabricated. Production G7 remains unsealed.

## Reproduction

Use the qualified STA-001 GHC, SBCL, Go, Dex, ATS and C99 toolchains and
the same pinned Dex source, binary, bitcode and compatible prelude cache.
Supply the original T1 checkpoint and restored STA-001 learning directory
from the private archive. These are actual native image and admission
artifacts, not a text answer substituted for the world.

```sh
make check-sta002 STA_T1_CORE=/private/learned.core \
  STA001_LEARNING=/private/replay/learning STA002_OUT=/private/sta002
```

Machine-generated aggregate records are stored under
[evidence/training/sta002](../../../../evidence/training/sta002/).
Private learning data and checkpoint images remain outside the public tree.
