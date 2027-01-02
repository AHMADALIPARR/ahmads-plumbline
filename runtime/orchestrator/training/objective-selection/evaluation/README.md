# Adaptive objective-selection robustness

Baseline: PR #68 head `308bf628e3dfc458203bacdbe1c8ef1805486b22`,
merged as `6242970f7dc6c913ccae05da2e39135f38115caa`.
The SHA-256 lock includes baseline policies, evaluator, generator/replay,
native CA reference sources and original qualification ledger. No baseline
source is edited. The prior is the verified #67 native SBCL image with
34 admitted observations. The baseline's original selection algorithms,
cost bounds, refill semantics, exact admission, QA5 readback and evaluation
are reused directly, not reimplemented.

## Frozen experimental design

* 32 candidate-stream seeds, integers 1 through 32, fixed before any run.
* Generator: core Perl Digest::SHA counter stream with domain-separated
  SHA-256 and unbiased bounded draws. Each seed uses 48 epochs of eight
  candidates, one prior key, six new eligible keys and one withheld novel
  key per epoch. Eligible-key history deduplication and affordability remain
  the baseline contract. Rules at slot 1 can be any ECA rule; other slots
  sample the original prior rule distribution. New input values are sampled
  without replacement in the high-bit prefix 10 domain. Discrete cost bins
  10000..50000 and priorities 0..99 vary by stream.
* Two distinct prefix-11, width-16 held-out inputs per rule in each plan.
  No candidate or prior key is present in that seed's held-out set. Across
  seeds, the same prior can recur and there may be coincident queries;
  no memory is carried forward between seeds. Results are conditional
  on this prior, generator, fixed uniform RNG initialization and domain.
* Exact same plan, prior, cost/refill contract, verified candidates and
  label-free queries across A (uniform), B (fixed) and C (knowledge).
  Each lane runs in a distinct process and saves its own core. Uniform's
  original fixed RNG seed is untouched; the experiment varies candidate
  streams, not uniform RNG seeds.
* Label generation only after all three lanes' predictions and fresh
  image output agree. The harness's independent AWK check covers
  every epoch and Perl independently checks each matched trajectory's
  output shape and correct/wrong/abstained counts.
* All 32 paired sets are repeated from fresh processes. Each seed checks
  the complete baseline 25-artifact canonical manifest; core bytes and real
  timing are intentionally not required to be identical.
* Candidate preparation is shared, independently replayed Haskell/Lisp
  and Go exact admission before selection. Declared budget is not elapsed
  CPU time. Runtime figures are stored separately.

The derivative runner is generated from the hash-locked baseline replay by
a small checked transformation: externalize the generated plans, share the
compiled immutable native tools, bind the generator, seed and derivation in
the source manifest and time cold restoration. It retains the original
policy and independent evaluation source unchanged. This preserves the
original single-stream regression target.

## Statistical contract

The primary comparisons are correct held-out cell coverage (percentage
points), correct cells per 1000 **spent** budget units, and qualified new
discoveries per 1000 spent units. All comparisons are C minus A or C minus B.
A one-step width-16 state prediction is the trajectory unit; each matched
trajectory contributes its own correct/wrong/abstention counts. Public
trajectory comparisons report win/tie/loss by correct cell count, never an
independent-cell confidence interval. The 95% paired t intervals use the
32 seed-level paired differences (df 31, t=2.039513446); they permit
dependence among trajectories and cells within a seed. Intervals are
pointwise, not multiple-comparison-adjusted. This is a controlled
pseudo-random experiment conditional on a fixed prior, not general
statistical evidence about arbitrary computational environments or
a claim that QA5 alone causes the gain.

## Cost measurement

Parallel qualification timings include contention and process overhead.
Separately, seeds 1, 16 and 32 are repeated sequentially, with identical
canonical readback, measuring selection/ingestion/save and fresh
saved-image invocation. For the warm lane, the original prior and selected
rows are loaded with the unchanged Lisp routines, prediction is warmed
once, then five runs each emit 128 complete query sets with resident
knowledge. Compare every output against the actual restored image's
predictions. Warm time includes output writing, excludes memory ingestion,
and uses SBCL's internal real-time clock; cold restore includes process
startup, prediction and QA5 readback, so no pure kernel speed ratio is
asserted between these different workloads.

## Commands

```sh
make check-adaptive-objective-robustness OBJECTIVE_PRIOR=/path/to/prior ROBUSTNESS_OUT=/tmp/robustness
make bench-adaptive-objective-robustness OBJECTIVE_PRIOR=/path/to/prior ROBUSTNESS_OUT=/tmp/robustness
```

`GO`, `GHC`, `SBCL` select the existing compilers/runtimes.
`ROBUST_JOBS` controls parallel work (default one). The qualification
keeps all selected records, predictions, manifests, and core hash receipts
in a private output directory. It retains the three first-seed cores and
discards other cores *only after* successful fresh native restoration
and canonical validation. The raw archive and all per-input histories are
not published. Public evidence is strictly aggregate and manifest hashes.
No STA, no resonance, no new learning framework or weights, no committed
World Ticks.

## Native observations

32/32 first passes and 32/32 fresh deterministic replays completed using
GHC 9.6.6, Go 1.24.4, SBCL 2.5.2 and Perl 5.40.1 (core Digest::SHA
6.04), Linux x86-64, Intel Xeon Platinum 8573C. Four concurrent workers
were used for qualification; the separate benchmark used one pinned CPU.
Original Go tests and vet both exited zero. Every seed matched 25
canonical artifacts (800/800); 192 native lane cores were freshly restored
and checked. Candidate native replay covered 10,752 occurrence rows per
pass, deduplicated to 10,028 eligible positive frames in the 32 separate
streams and 32 independent synthetic counterexamples per pass. There were
4,608 checked decisions per pass.

| Lane | Spent budget | New observations | Prior duplicates | Correct cells | Wrong cells | Abstentions | Coverage | Correct/1000 spent |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Uniform | 13,030,000 | 727 | 128 | 27,799 | 0 | 38,377 | 42.01% | 2.133461 |
| Fixed | 13,040,000 | 794 | 58 | 26,636 | 0 | 39,540 | 40.25% | 2.042638 |
| Knowledge | 12,970,000 | 819 | 40 | 34,603 | 0 | 31,573 | 52.29% | 2.667926 |

Each lane evaluated 4,136 complete held-out trajectories, 66,176 cells.
The correct-per-budget improvement holds on 32/32 seed pairs against
both controls. The mean paired coverage differences and pointwise 95%
intervals are C−A +10.287 pp [9.309, 11.265], C−B +12.044 pp
[11.049, 13.038]. Worst observed coverage differences remained positive
(+5.877 and +6.058 pp). Mean paired yield differences were +0.536
[0.474, 0.598] and +0.628 [0.567, 0.689] correct cells/1000 actual units.
At individual trajectory level some differences are negative: C vs A
615 wins, 3427 ties, 94 losses; C vs B 657 wins, 3397 ties, 82 losses.
The pointwise discovery-per-budget interval against fixed ranking
includes zero. The knowledge lane still repeated 40 prior observations.
These non-superior comparisons and redundancies remain in the ledger.
No claim of zero duplicates across streams or general discovery
superiority, and no claim of measured computational time savings.

Public results: [robustness evidence](../../../../../evidence/training/objective-selection/robustness/).

### Pinned-CPU lifecycle timing

| Lane | Cold selection + ingestion + save (ms) | Cold image restore + query + QA5 (ms) | Warm 128 query sets (ms) |
|---|---:|---:|---:|
| Uniform | 2129.284 | 248.395 | 60.000 |
| Fixed | 2138.767 | 266.029 | 55.999 |
| Knowledge | 2058.993 | 278.984 | 59.985 |

Medians of 3 cold samples per lane, 15 warm batches per lane. Seeds 1,
16, and 32 passed the separate canonical replays. 5,769 complete resident
prediction outputs (including 9 warmups) matched their actual restored
counterparts. Raw timings are in [cold](../../../../../evidence/training/objective-selection/benchmarks/cold/)
and [warm](../../../../../evidence/training/objective-selection/benchmarks/warm/)
evidence. These are process lifecycle observations, not proof of lower
runtime or higher computational throughput.
