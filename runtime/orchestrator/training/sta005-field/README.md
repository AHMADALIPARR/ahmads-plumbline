# STA-005 — exact quadratic-field resonance lane

Independent from the stochastic Lévy lane. Preserve the original
`runtime/vortex/resonance.clj`, its historical numerical display and the
existing exact Haskell `OmegaResonance` algebra. Actual Clojure 1.10.1
and SICMUtils 0.22.0 on OpenJDK 21 were used: SICMUtils 0.22.0's POM
declares Clojure 1.10.1, and the attempted Clojure 1.12.0 load failed
with a class type-hint error. The original repository does not specify
a SICMUtils version; this is a pinned tested combination, not a claim
of recovering an unrecorded historical environment. No original
source changes were made.

For z = aφ+b, φ²=φ+1: multiplication yields
(ac+ad+bc)φ+(ac+bd), σ(z)=−aφ+(a+b), and
N(z)=b²+ab−a². Decimal biases are explicitly interpreted as rational
tenths, and the original `symbol-sum-exact` is evaluated with those exact
inputs. The original floating report remains a floating report:
actual coefficient and numerical conjugate JVM types were Double.
The rational result is 872/5 φ + 534/5, norm −1916/5.

Fast doubling uses exact BigInt operations. φ^0=1, and for negative
exponents φ^−n=(-1)^n σ(φ^n). The historical checked-long Fibonacci
function rejects n=92 and the historical phi-power-exact rejects zero;
these execution observations are preserved, not repaired in the original.
Materialized output magnitude is bounded to |n|≤65,536 for this experiment:
the arithmetic operation count grows logarithmically in n but output
bit length grows linearly in |n|. No arbitrary 4,096-bit exponent or
constant-time result materialization is claimed.

SICMUtils D computes the derivative of the two rational coefficient
polynomials in an external variable x, with φ held constant. A simplified
symbolic zero is a SICMUtils Literal (freeze converts it to the exact
integer zero); both symbolic identities and exact point values are
checked. This is not differentiation of the algebraic generator φ
with respect to itself.

## Native qualification

625 pair records verify addition, multiplication, rational norm,
conjugation, inverse (except zero), and identities; 139 power records
include positive, zero and negative exponents; 54 exact derivative
records; five original bias/TRS results. All 823 match the existing
Haskell exact arithmetic reference. Six invalid inputs rejected.

The learning lane uses native Q(√2) PUEIR source observations, explicit
hypothetical analogies and original QA5. It is not autonomous theorem
discovery. Fresh: 9 abstentions. Pretrained: 5 matches, 3 refutations,
1 unsupported abstention. Generator-specific facts (negation by
conjugation, square=2, inverse=generator/2) do not transfer to φ. Go
admission retains refutations separately and only matched finite
observations enter the restored QA5 world. Prior truth snapshot matches
and 512 prior episodic records replay. Five fresh queries are answered.
Neither field result nor mathematical shadow grants execution authority.

## Reproduction

Use the verified private SICMUtils JVM bundle with the exact jar hash
manifest in this directory; classpath order is recorded. The bundle
contains the 38 resolved runtime jars with pinned Clojure/spec versions.
The repository's dependency declaration is preserved; no dependency
stubs or vendored replacement libraries are used. Set GHC, SBCL,
OMEGA_GO and prior verified STA002/T1 archives as in STA-002.

```sh
SICM_BUNDLE=/path/jar-bundle make check-sta005-field \
  STA_T1_CORE=/path/learned.core \
  STA002_PERSISTENCE=/path/sta002/learning/persistence \
  STA005_FIELD_OUT=/path/fresh-field-run
```

Benchmark times are measured within the resident JVM after class loading;
the separate process measurement includes startup and library loading.
No universal optimal strategy, physical-time meaning, new machine-checked
theorem credit or automatic World Tick commit is asserted.

[Aggregate evidence](../../../../evidence/training/sta005-field/)

## Measured native replay

Two fresh runs produced byte-identical 823-record canonical results,
all five Go admission artifacts, five restored field queries and original
512 T1 records. The integrated field gate exited 0. Five matched finite
source-field analogies were admitted; three generator-specific refutations
remain separate. Original QA5, ATS and World Tick semantics unchanged:
the independently run inherited 6/6 boundary, 34/34 World Tick and 8/8
lease controls passed; G7 unsealed.

At exponent 65,536, median resident Clojure fast-doubling time was
2.779 ms versus 82.808 ms for arbitrary-precision iterative Fibonacci
in the first run, and 4.747 ms versus 141.347 ms in the fresh run (five
samples each, with full exact pair comparison). The smaller exponent
32 case favored iterative calculation. These are measured computation
costs, not an assertion that all temporal operators can jump in
logarithmic elapsed time. Raw timings remain in the private archive.
