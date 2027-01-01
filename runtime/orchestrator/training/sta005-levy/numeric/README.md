# STA-005 — finite stochastic diagnostic replay

Source: `AHMADALIPARR/levy-characterization-lean`, commit
`84517561719046f6082bc93846584faf2f5dae8f`. Historical
`scripts/levy_diagnostics.R` is executed byte-identically, with digest
`34d0386bafe70d271f17b977d45fdd3035795f5e90d6e4d227547806f48b05dc`.
The source license is AGPL-3.0-only. This implementation is synthetic
finite mathematical research, not a physical, biological, or validation
claim about any experimental process.

## Construction

128 seeded PRNG-generated normal-reference paths, 64 dyadic increments
per path (dt = 1/64, T = 1). R 4.5.0 uses Mersenne-Twister/inversion/
rejection and seed 20270101; normal-reference increments are rounded to
denominator 4096 for exact rational checks. This is a discretized, rounded
normal sample, not a continuous Gaussian process. Deterministic predictable
filter coefficients alternate 1 and 1.5 independently of increments.

| Tag | Construction |
|---|---|
| brownian | rounded reference increments |
| drift | add 1.5 dt to each increment |
| variance | double each increment |
| matched | dY = dW + 2 L dt; subtract the same 2 L dt |
| mismatch | subtract L dt from the same dY (gamma = 1, gamma_f = 1/4) |

Every tag uses the same reference draws; they are paired controls, not
independent statistical replications. The 16 by 16 bounded subset is the
first 16 paths and increments of the full data, T = 1/4.

## Diagnostics

The original R script runs unchanged for good=matched and bad=mismatch,
then the same check() runs for all five tags. It displays QV mean, four
Bessel-standardized z-scores and kurtosis, plus the existing KS test on
a 5,000-increment sample. Seed 20270102 fixes the KS sampling. The original
report's rounded values are compared to the full-precision R adapter;
KS is preserved as historical R output only. Rounded input creates ties
and the native KS warning is retained, so its p-values are descriptive,
not rigorous continuous-normal calibration.

The native typed Dex Float64 lowering implements scan, terminal sum, QV,
martingale sums S=sum(L*dW), S2=sum(Wpre*dW), second/fourth moments,
kurtosis, sample-variance z-scores and the innovation map. It receives
actual fixture dyadic numerator matrices; it constructs the other four
control matrices and dY itself. No precomputed output enters Dex.

Base-only Haskell independently calculates all pre-values, path statistics
and moments with rational arithmetic, checks matched/mismatch/variance and
discrete left-endpoint identities, and converts to Double only for reporting
and square-root z-scores. GNU Fortran real64 independently computes all
statistics with explicit path loops and sample-mean standard errors.
All three backends share the input fixtures but not implementations.

The exact discrete identity W^2 - QV = 2*S2 is checked in R, Haskell and
Fortran. Dex agrees on the individual path outputs, but the original
Dex CLI prints approximately seven significant decimal digits for its
Float64 results; the pinned source's showFloat64_internal uses
__FLT_DECIMAL_DIG__ - 2. Therefore Dex text parity is approximate,
scaled absolute tolerance 5e-7 times max(1,abs(reference)), not bitwise
Float64 equality. R/Fortran/Haskell reporting uses tolerance 1e-12.
Nonfinite and malformed rows and wrong output arity fail closed.
Degenerate zero-standard-error cases are excluded from this finite scope,
rather than silently changing the historical R division behavior.

Drift and mismatch increase the martingale-transform z-score strongly
while finite QV remains close to T; finite QV is not literally unchanged.
Variance scaling multiplies realized QV by exactly four per path.
A finite statistic cannot discharge continuity, filtration, adaptedness,
local-martingale or exact QV hypotheses of Lévy's characterization, nor
prove Brownianity or any physical proposition. No claim is made about
the unverified extended Lean diagnostic definitions or axioms.

## Replay

`sh check.sh /path/to/original/scripts/levy_diagnostics.R NEW_OUTPUT_DIRECTORY`

Use R 4.5.0, GHC 8.10.7, GNU Fortran 14.2.0, and the recovered Dex compiler
from 25e2e389b90403ae2f8d67fb6d52f47d23c439ee. Environment selectors:
R_BIN, R_HOME (when relocating R), GHC, FC, FC_SETUP_FLAGS (optional
relocatable -B/-L flags), DEX, DEX_ROOT, DEX_SHA256, DEX_UPSTREAM_MANIFEST,
DEX_CACHE_SEED. The script rejects failed execution, native diagnostic text,
nonfinite output and mismatched lengths; it records compiler versions,
source hashes, exact fixtures, summaries and parity ledger. Recompilation
does not modify original source or publish raw private fixtures.
