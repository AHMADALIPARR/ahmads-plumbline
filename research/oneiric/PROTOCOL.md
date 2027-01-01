# ONEIRIC-001 — Research protocol

## 1. Distinct time and evidence domains

Use an integer simulation index k and separately record any physical
model time t, measured host runtime, observation availability cutoff and
committed World Tick. The simulation index is not a clock or authority.

For a finite state space S, let T be a deterministic transition and K
a declared stochastic transition kernel. A history H_k contains only
observations available by cutoff k.

| Operation | Definition | Evidence boundary |
|---|---|---|
| Prospection | distribution of X_(k+h) conditioned on H_k | May use past episodes only |
| Retrodiction | distribution of X_j conditioned on H_k, j < k | Later observations explicitly available |
| Reversal | T inverse on a declared bijective domain | Requires actual inverse/uniqueness proof |
| Boundary-value inference | feasible paths satisfying both endpoints and all transitions | Both endpoints supplied; not prediction |
| Physical retrocausality | hypothesized intervention dependence toward earlier events | Not established by these computations |

A block-style representation of a finite path is a tuple of constrained
states across simulation indices, not a claim about the ontology of time.
A reversible map, a conditioned probability and a causal intervention are
different mathematical objects. No backward signalling is assumed.

## 2. Constructive episodic simulation

Reuse the existing Lisp episodic engines. Select only episodes satisfying
the declared availability cutoff and applicable provenance/trust checks.
Construct candidate scenarios by composing compatible qualified
transitions; preserve source episode IDs, transformation IDs, seeds,
backend/version, conditions and rejection reasons. Do not mutate the
original evidence or synthesize historical observations.

Use the existing STA direct/polynomial references and Lévy finite-path
diagnostic lane. SIA measures support, collisions and information loss;
never identify its finite entropy/MI diagnostics with subjective experience.
Only use Vanish resident artifacts after their respective execution and
authority gates qualify that exact configuration.

The initial experiment should use a small enumerated finite state space
and synthetic cellular paths. No human dream dataset is required. Freeze
training inputs and held-out initial conditions before scoring; fix a
prediction horizon, deterministic sampling schedule and baseline policies.
For stochastic fixtures record the PRNG algorithm and seed; do not expose
the held-out generator state or outcomes to the predictor.

## 3. Exact controls and proof obligations

| ID | Proposed control | Required conclusion |
|---|---|---|
| O-01 | Identity dynamics | Every simulated state equals the initial state |
| O-02 | Bijective finite permutation | Forward followed by inverse restores every state |
| O-03 | Periodic Rule 90, odd width | Complementary seeds collide after one step; inverse is not unique |
| O-04 | Finite two-endpoint paths | Every accepted path satisfies both boundaries and every local transition |
| O-05 | Inconsistent boundaries | Empty feasible set, no fabricated path |
| O-06 | Hidden future perturbation | Frozen forecast bytes are unchanged when unavailable future labels change |
| O-07 | Later observation supplied | Retrospective result may change, but is not relabelled as a forecast |
| O-08 | Phase equal to 89/2462 after a symbol transformation | Existing dream consistency predicate fails |
| O-09 | Anchor-disturbing dynamics | General zero-phase preservation cannot be asserted without its hypothesis |
| O-10 | Unprovided experiential mapping | Abstain; no G construction or consciousness conclusion |

For O-03, use the existing SIA finite reference and the existing STA
polynomial/step reference. The algebraic reason is that adding the
all-ones vector leaves the Rule 90 output unchanged over GF(2).
Do not recover a unique preimage merely by selecting one representative.

Use Lean/Agda only for claims actually represented by definitions and
hypotheses; separate decidable finite fixtures from universal proofs.
Preserve the original Somatic and Consciousness Ω sources and all
unresolved obligations. No new axiom, admission or proof-by-statistical
agreement is permitted in the new lane.

## 4. Learning evaluation

Evaluate a fresh learner, an episodic learner, direct known-transition
prediction, persistence, and a declared stochastic baseline where
appropriate. Compare on the same frozen held-out records, including
unseen starting states and deliberately unavailable future labels.

For deterministic cases record exact prediction match, applicable
certificate and abstention. For probabilistic cases record Brier score
and calibrated distributions, including sample count, uncertainty and
coverage. Report both abstention rate and accuracy on answered cases.
Score retrospective inference separately. Measure recall, backend
startup, execution, memory and total wall cost separately.

A finite synthetic performance improvement is not a claim of precognition,
human dreaming, biological cognition or quantum retrocausality.

## 5. Evidence and authority

Suggested canonical record fields: experiment ID, evidence class,
cutoff, simulation index, input and episode hashes, transition and
backend digests, seed (when applicable), prediction/distribution,
applicability conditions, reference digest, scoring result and
authority status.

Predictions are hypothetical and isolated; do not write them as
historical facts or committed transitions. Bind verified observations,
counterexamples and abstentions through existing Go and QA5 interfaces.
Do not grant execution, seal, issue a lease, advance the World Tick or
modify the WORM journal from a simulation result. Use only the existing
ATS authority boundary. No new registry or evaluator.

Qualification requires fresh native execution, independent reference
parity, documented assumptions, negative controls and archive replay.
Nothing in this document represents a measured result.

## 6. ParrMath constraint verification (ONEIRIC-002 extension)

The preserved Wolfram paclet exposes a real-polynomial predicate by
`VerifyPolynomial[expr, vars]` (universal quantification via Resolve).
It is a candidate independent verification backend, not the trajectory
enumerator and not itself a solver for the proposed experiential mapping.

For explicit initial and terminal conditions, a later lane can encode
binary cell variables with x(x−1)=0 and each transition as its qualified
Boolean polynomial relation. The endpoint constraints and every local
transition must hold simultaneously; infeasible, unique and nonunique
cases remain distinct. A supplied witness verifies one feasible path,
not completeness of the solution set. An unavailable licensed symbolic
backend must abstain rather than return a fabricated certificate.

The [ParrMath native subgate](parrmath/README.md) isolates arithmetic
qualification from Wolfram SDK compilation, LibraryLink loading and
real-polynomial verification. No original paclet or native wrapper
source is altered.
