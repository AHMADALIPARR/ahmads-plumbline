# STA-005 — stochastic symbolic time and Lévy characterization

Original research: Ahmad Ali Parr, [levy-characterization-lean](https://github.com/AHMADALIPARR/levy-characterization-lean)
at `84517561719046f6082bc93846584faf2f5dae8f`, attributed to the published
Bray-Ali mathematical model. This is a qualification of mathematical
software, not a new physical, biological, or medical claim.

The [frozen original tree](../../../../archive/upstream/levy-characterization-lean/)
includes all 30 tracked files: original Lean development, R diagnostics,
Wolfram/ParrMath interfaces, other reference sources and original AGPL-3.0-only
license. Original-derived formal, numeric and CAS adapters in this lane
retain AGPL-3.0-only. The Plumbline QA5 learning and integration wrappers
retain the Plumbline license; they do not change the upstream license.
No Python is executed; the original visualization file is archival.

## Original formal qualification

Actual Lean 4.36.0. The original Lake build exits 1 (missing root module),
LevyModel, BrayAliModel and AesGF256 exit 0, RKernels exits 1 and its
12 named theorem declarations remain unresolved. The three-module
qualified import adapter exits 0, all-original imports exit 1.
35 named proofs have no Lean axiom dependencies but are conditional on
their stated abstract interfaces/hypotheses. Two named theorem bodies
depend on explicit project axioms, seven explicit axioms remain, and
one AES finite theorem uses Lean native_decide's generated axiom.
No proof credit is given for RKernels or for a claimed concrete stochastic theorem
from an abstract interface axiom.

The actual secular-source expression for the stated rare coefficient is
eps²/(1+eps²+(E+D/2)²/(2t²)), eps=(E+D/2)/(E-D/2).
It is not the displayed README expression. The independent native rational
fixture t=1,U=2/3,D=2,E=-2 satisfies the secular identity and yields
eps=1/3 and source p=2/29 versus displayed 2/3. It is an arithmetic
difference in this fixture, not a new physical-probability claim.
The paper and on-shell kappa definitions remain distinct.
The original `eps_lo_le_hi` theorem establishes ordering of endpoints,
not a general interval containment of eps. The independent fixture
lies in [3/35,3/2]; this supplies no universal containment proof.
All unsupported source statements and compiler diagnostics are retained.

## Native stochastic diagnostics

Five **synthetic rounded dyadic** input ensembles, 128 paths × 64 increments,
and separately a 16×16 bounded slice. Existing R mathematical formulas are
the executable reference. Independent Haskell exact rational path
arithmetic and Fortran real64 path loops match all 46,560 path components
and 60 summary values (scaled tolerance 1e-12). Actual pinned native Dex
typed Float64 arrays match those components, plus 25,344 innovation and
observation components, within scaled absolute tolerance 5e-7 × max(1,abs(ref)).
The native Dex text renderer uses about seven significant decimal digits;
this is not bitwise Float64 equality. Original R rounded outputs and KS
diagnostic warnings remain evidence, not claims of Brownianity.

The discrete left-endpoint identity W²−QV=2S₂ holds exactly on the
declared 640 finite paths. Scaling increments by two multiplies finite
QV by four. Drift/mismatch alter finite diagnostics; finite QV need not
be literally invariant under drift. Finite path diagnostics and moments
do not prove continuity, adaptedness, conditional martingale relations,
Gaussian increments or Lévy characterization.

## Learning, CAS and authority

Original QA5 and base-only Haskell references replay frozen source-informed
hypotheses. Fresh: 14 abstentions. Pretrained: four exact matches, one exact
refutation, four finite numerical matches, five unsupported abstentions.
Go exact and numeric evidence streams are separate; only matched finite
exact observations enter persistent knowledge. Numerical classifications
remain finite sample evidence, not theorem credit. Fresh native restoration
retains all 512 T1 records, four new queries, no prior drift; 60 canonical
artifacts reproduced.

The read-only `cas/LevyCas.hs` adapter accepts the existing PUEIR
S-expression form `(levy-path-1-64 (list increments...) (list filters...))`.
The 1/64 step is fixed by the qualified normalization. It uses the exact
rational diagnostic reference and emits terminal state, quadratic
variation, transform, left-endpoint sum, second/fourth moments and prefix
values, with authority UNADMITTED. A known exact fixture and five malformed
or unapproved controls execute; no private CAS code or new evaluator is
introduced. An actual licensed frontend can call this bounded interface.
It is not a new authority or a stochastic proof oracle.

Mathematical, stochastic and operational World Tick time stay separate.
No diagnostic or prediction issues leases or commits an authoritative state.
The independent existing World Tick/ATS gate checks 6 boundary controls,
34 World Tick assertions and eight lease cases. G7 remains unsealed.

## Reproduction

Use the exact Lean 4.36.0 binary (LEAN_BIN), native R4.5 (R_BIN/R_HOME),
GHC8.10.7, Fortran14.2, original qualified Dex with pinned source and runtime,
SBCL2.5.2, Go1.24.4, and original ATS compiler as in STA-002.
Recover T1 and STA002 images from their existing verified archive manifests.

```sh
make check-sta005-levy STA_T1_CORE=/path/learned.core \
  STA002_PERSISTENCE=/path/sta002/learning/persistence \
  STA005_LEVY_OUT=/path/new-run
```

The composite wrapper explicitly checks the expected nonzero original
formal status separately from numeric, learning, CAS and authority.
A successful scoped replay is not a successful original formal build.
Aggregate evidence: [ledger](../../../../evidence/training/sta005-levy/).
Private raw samples and images remain outside the repository.

The original portable formal replay retained exit 1, the numerical portable
gate and the independent learning replay both exited 0. Root verification of
the retained source, formal classifications, two numerical replays, learning
manifest, CAS result and native authority results exited 0. Numeric replay:
29/29 canonical files and 27/27 fixture files byte-identical. The composed
fresh wrapper is available for further execution; the retained verifier
does not represent another full rebuild. Original proof debt remains open.
