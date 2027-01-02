# SOVEREIGN-COMPOSITION-002 — frozen finite blind-learning baseline

This experiment builds on merged SOVEREIGN-COMPOSITION-001 (06dad2b).
No original source changes, neural weights, Janet or other additional runtime
lanes, clause-bound changes, World Tick commitments or CERN access.

## Frozen task design

Each of 32 deterministic seeds permutes task order and observations. The full
curriculum has 256 binary elementary rules (8 inputs each), 2,187 ternary
totalistic rules (27 ordered inputs each), and one Conway Life law (512
neighborhoods). Life uses the specified class of all binary outer-totalistic
laws (18 output digits), not a singleton known-Life hypothesis. Each seed also
has nine controls: one incomplete class, one contradiction and one insufficient
budget for each family. Thus 2,453 tasks per lane per seed. All 2,444 complete
laws per seed expose their full observations, not the identity or expected
expression. This is finite identification, not sparse-data generalization.
Seeds are paired order/observation permutations of the same rule universe,
not 32 independent samples of novel mathematical laws.

The evaluator generates two files. Learner processes receive only input
observations, family, opaque shuffled serial identifier and budget; the
separate evaluator key (including cohort and semantic truth) is never opened
by learner source. This is protocol separation, not an adversarial OS sandbox.

Lane A enumerates semantic functions in numeric order and checks observation
consistency until exhausted, contradictory or at least two distinct functions
are found. Two witnesses suffice for UNDERDETERMINED; A does not claim the
exact ambiguous cardinality. B factors observations into class constraints,
intersects exact digit masks generated independently by the existing C3
affine reference, and computes product cardinality. C runs the identical
constraint search, then searches a 16-entry restored program cache keyed by
the fully identified semantic signature. The DSSS typed selector contract
qualified in #80 is the upstream representation contract; this benchmark reuses
the existing C99 selector and decision-tree compiler, not a claim of a
complete DSSS constraint solver. Life's tree uses an explicit five-bit class
index. All identified programs are verified on their entire input domain
(and invalid dual-rail codes for ternary rules) by the existing native evaluator.
No learner can certify merely by finding a first candidate.

Prior: 8 binary and 8 ternary complete training tasks, independently checked
and admitted into existing Go PUEIR. Only their 16 verified compiled DAGs
are made available through existing BIO001 / QA5 digest-bound SBCL batch
restoration. The training prior is fixed before generating evaluation keys.
Each seed restores the same fixed core into a fresh process; validates cache
identity and exact qualified prior bytes; C never sees evaluation answer keys.
Cache lookup follows uniqueness, so previously encountered laws are measured
as retrieval, not discovery. The full evaluation cohort is 16 known, 2,427
unseen laws within known families, 1 cross-family Life law and 9 controls.
There is no claim of structural transfer advantage from a single held-out law.

## Cost contract

All tasks have the same 1,000,000 logical-unit budget except 1-unit controls.
A charges each candidate and actual comparison. All lanes charge observation
scan, compiler recursion visits and finite evaluator DAG-node visits. B/C
charge each constraint mask intersection and each class count. C charges
each cache lookup and copied DAG node/root, plus fixed amortized setup units
per non-low-budget task: charge the full prior training cost again on every
seed and one unit per 64-byte block of core and cache read. This is an explicit
logical work model, not CPU cycles or a universal resource equivalence;
intern scan, process/file framing, PUEIR batch admission and QA5 core-save
operations are not modeled individually. The wall-time ledger measures each
learner end-to-end and each separate fresh restore, and records peak learner
RSS only (not total concurrent system memory). Prior cache construction cost
is recorded and charged, not counted as free retrieval. Low-budget refusals
are handled before work. A may honestly return UNKNOWN on budget exhaustion.

Success and matched costs are scored by cohort, including total spent cost
and unknowns. A/B/C matched costs require all three to identify; B/C matched
cost compares all their jointly identified tasks. PUEIR admits the 2,444
unique complete laws once from seed 1 B after evaluator verification; repeated
seed outcomes do not enlarge the knowledge corpus. No proof or execution
credit claimed for additional runtimes. Janet ablation is a later separate gate.

## Replay

    make check-sovereign-learning LEARNING_OUT=/tmp/learning-first
    make check-sovereign-learning LEARNING_OUT=/tmp/learning-fresh
    cmp /tmp/learning-first/canonical.sha256 /tmp/learning-fresh/canonical.sha256

The two clean replays use C99, Perl Math::BigRat, Go 1.24.4 and SBCL 2.5.2,
with first-seed optimized/UBSan parity for all three lanes. Core byte size
is charged and recorded; native core bytes, wall times and transient logs
are not canonical. Cross-platform reruns may differ in charged restore cost.

## Post-evaluation integrity

    sh runtime/orchestrator/training/morphogenesis/ternary-agent/learning/blind/seal-evidence.sh /tmp/learning-first

This reuses the #80 native WORM wrapper with only its artifact-list
substitution, binding the 15-artifact replay manifest and twelve post-run
evidence identities. This is a separate evidence check, not a fourth lane
or a change to the measured baseline. GHC 9.6.6 used. Two chain anchors
agree; content hashes provide integrity relative to the saved anchor, not
automatically enforced immutable storage.
