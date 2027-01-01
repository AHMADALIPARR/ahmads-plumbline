# Lévy finite stochastic relationship learning

This gate works only with synthetic finite paths, not a physical record
or a proof of the Lévy characterization. The upstream mathematical
contract is revision `84517561719046f6082bc93846584faf2f5dae8f` of
levy-characterization-lean, preserved in the separate source/formal lane.
The original R diagnostics come from that revision. The independent
Haskell reference here consumes the actual synthetic rounded dyadic
matrices from the native numerical lane.

`check.sh PLUMBLINE_REPO T1_CORE VERIFIED_STA002_PERSISTENCE NATIVE_R_RESULTS NEW_OUTPUT`

The independently archived STA002 native core must first have been restored
through its archive hash manifest. Its actual readback is checked against
the pinned canonical state, original T1 episode records and seven prior
fresh queries. Prior active atoms are projected into an isolated QA5
hypothesis world. Both fresh and pretrained cohorts receive identical
supplied analogy rules; the prior atoms are deliberately **not** treated
as stochastic premises or learned stochastic theorems. Predictions and
active premise sets are frozen before the reference evaluates any target
data. Original QA5 and base-only Haskell Horn semantics are compared.

The exact output labels are finite propositions on the held-out synthetic
128×64 increment matrices:

- Quadratic variation of doubled increments equals four times original
  pathwise QV; the corresponding terminal value doubles.
- The matched residual equals the original rounded noise exactly, and is
  independently reconstructed as `dY - 2 L dt`.
- Exact finite QV equality after adding drift is tested, not assumed from
  the **limiting** continuous quadratic-variation theorem.
- The pre-increment integral obeys `2 sum(Wpre*dW)=W_T^2-QV` on all
  640 paths across the five tags. This is an algebraic identity only.

The numerical output labels refer to these particular synthetic samples.
The full R and Haskell summaries (six statistics per five tags) must match
within `1e-10*max(1,abs(R))`. The Haskell statistics use rational path
computations and floating-point square roots only for sample z-scores.
The predeclared numerical predicates are: drift mean QV within 0.2 of one,
scaled mean QV within 0.8 of four, absolute drift and mismatch transform
z-scores exceeding 3. A margin of 0.05 on either side of the chosen
decision boundary is inconclusive. These are descriptive thresholds,
not a distributional hypothesis-test guarantee, calibrated p-values,
or a proof of Brownian behavior. A bounded or full native Dex parity
check is separately reported by the numerical lane according to what
actually executes; this learning gate does not claim additional Dex credit.

The original Go typed serializer receives two separate streams,
FINITE_EXACT and FINITE_NUMERIC, each with the fixed independent reference
and source provenance. The bit encoding is exact for the *verdict*, not
a claim of exact floating-point equivalence. An inconclusive diagnostic
is excluded from either admission stream even when a speculative
prediction was produced. Finite numerical matches remain sample evidence;
only matched finite-exact propositions enter persistent observations.
The original physical-time, Gaussian-theorem, continuous-martingale,
physical-innovation, and WORM queries are left unsupported.

Persistent continuation replays the already verified full STA002 fixture
in the original extensible T1 image. Its entire canonical state must match
the actual archived custom-toplevel image before adding new observations.
Only Go-read-back matched finite-exact propositions are added. Fresh SBCL
process readback and independent Haskell authoritative/speculative ledger
checks follow. Existing verified knowledge, original episode rows and
hypothesis quarantine are preserved. No new execution capability, lease,
World Tick or WORM entry is created.

The supplied analogies and held-out exact/reference tests provide bounded
relationship evaluation, not autonomous mathematical discovery. Raw
matrices, logs and physical image artifacts remain in the private archive.
