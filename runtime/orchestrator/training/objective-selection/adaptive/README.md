# Adaptive objective selection — A/B/C baseline

Pinned merged objective engine: `4c9c3b06651802ff66eaec37fc7c3525c5e33e79`.
The prior private world is the actual 34-observation #67 native SBCL image.
First restore that core, bind its exported exact admitted rows and QA5 IDs to
the previous canonical manifest, and use the same prior observations for each
isolated experimental memory. No original engine, fitness ranking, serializer,
CA engine, proof mechanism or authority code is modified.

## Controlled comparison

| Lane | Selection mechanism |
|---|---|
| A — uniform | Seeded uniform selection among eligible candidates, uint32 rejection draw with fixed seed 20270102 |
| B — fixed | Existing unmodified `--objective-select` Go ranking from #67 |
| C — knowledge | Existing native Lisp episodic `predict-state` provenance; prioritize unsupported distinct local neighborhoods per declared budget cost, deterministic last-max tie |

All lanes share the exact same 48-epoch, eight-candidate-per-epoch plan,
initial budget 200000, cap 200000, refill 10000 when no eligible candidate,
input bounds, no within-lane duplicate selection, and prior corpus. A/B
ignore prior learned supports when selecting; C uses them and updates its
own isolated memory after each selected qualified result. The unconditional
budget/refill contract is identical, but actual numbers of refill events
may differ because choices differ. The native QA5 evidence index is restored
and independently enumerated for every lane; C uses the original episodic
symbolic prediction mechanism, not QA5 as an undocumented ranking function.

The plan intentionally includes repeat prior keys, new keys and withheld
candidates. Independently generate the eligible subset through the same
existing Haskell/Lisp CA backends and verify with unchanged Go admission;
one synthetic counterexample remains separate. All three policies share
that corpus. C's score only queries current learned symbolic provenance for
the input, then reads the selected qualified output after ranking. A/B/C
all enforce the same local budget and verified-identity gates. The
independent `evaluate.awk` replays eligibility, spend, refill, selected
identity, actual output and prior duplication for every epoch. Neither
untrusted results nor previously repeated observations inflate memory.

This is still a prequalified-candidate experiment: all reference transitions
are computed before ranking and their cost is measured separately. The
selection/ingestion/save times include actual process and checkpoint overhead;
integer budget units are declared computational proxies, not measured CPU time.
No claim that the selector has saved the shared CA prequalification computation.

## Held-out isolation and restoration

Freeze 138 label-free fresh queries (two per rule) before any selection.
Their inputs are disjoint from the prior and the candidate plan. Each lane
receives its own new native SBCL image; produce masked predictions using
only exact symbolic provenance, then save and restore the images. Generate
and independently compare expected holdout outputs in original Haskell and
Lisp processes **only after** all predictions are emitted and restored.
The query inputs are not read by the lane until selection has finished;
this is a staged fixture/program interface, not a claim of OS-level isolation.
Do not consume the held-out labels in the learner. Record precise counts for
correct, wrong and abstained cells; unknown neighborhoods remain unknown.

The restored prior is shared only as the initial evidence baseline; each
lane's acquired observations, resulting checkpoint and QA5 queries are
independent process-local state. Keep histories and images private.

## Run

```sh
sh runtime/orchestrator/training/objective-selection/adaptive/replay.sh /path/to/qualified-prior-directory /tmp/adapt-first
sh runtime/orchestrator/training/objective-selection/adaptive/replay.sh /path/to/qualified-prior-directory /tmp/adapt-fresh
cmp /tmp/adapt-first/canonical.sha256 /tmp/adapt-fresh/canonical.sha256
```

`GO`, `GHC`, `SBCL` select existing toolchain executables. Go 1.24.4,
GHC 9.6.6, SBCL 2.5.2 used in the actual qualification. The archived prior
contains `world.core`, its hash, and prior selected/QA5 evidence. All source
code for the A/C policies and common evaluation stays together to avoid
three competing learning frameworks; separate `uniform/`, `fixed/`, and
`knowledge/` output directories are created in each private run.

Evidence: [`evidence/training/objective-selection/adaptive/`](../../../../../evidence/training/objective-selection/adaptive/).

## Observed first baseline

Two independent native runs reproduced all 25 canonical artifacts, including
six fresh lane core restores across the two runs. The recovered prior archive
verified 22/22 files and native restoration reproduced 34/34 observations.
336 matching native transition occurrences deduplicated to 322 positive
frames and one separate synthetic counterexample; all 144 lane-epoch
budget/admission decisions passed independent replay. Original Go test/vet
passed separately. The raw held-out input/label stream remains private; the
public evidence contains the aggregate metrics and hash manifest only.

| Lane | Selected | New | Prior duplicates | Abstain/refill | Budget spent | Correct cells (of 2208) | Wrong cells |
|---|---:|---:|---:|---:|---:|---:|---:|
| A uniform | 28 | 25 | 3 | 20 | 390000 | 857 | 0 |
| B fixed | 28 | 27 | 1 | 20 | 400000 | 828 | 0 |
| C knowledge | 27 | 27 | 0 | 21 | 400000 | 1062 | 0 |

The remaining held-out cells are abstentions: 1351, 1380 and 1146 respectively.
C has greater symbolic prediction coverage in this workload (205 more correct
cells than A, 234 more than B) at zero incorrect predictions. C ties B on
unique discoveries per spent budget (27/400000), not on all selected objectives
per budget; C eliminates prior duplicate selections in this fixture. This is
one seeded candidate stream and one warm prior, not statistical evidence of
general selection superiority, a measured execution speedup or proof that
QA5 itself is the causal selector. The knowledge lane uses the existing
symbolic episodic engine and QA5 persisted evidence index together. Actual
selection/ingestion/save durations, including process and checkpoint overhead,
are preserved separately in the two timing TSVs; shared preparation includes a
cold compilation in the first run and warm build cache on the second. No
statistically reliable runtime ranking is asserted. No STA or resonance
features, learned weights, external actions or World Tick commitment.

A third independent run through `make check-adaptive-objective-selection
OBJECTIVE_PRIOR=... ADAPTIVE_OUT=...` reproduced the same 25/25 canonical
artifacts and the same three restored lane states. Its measured timing is
kept separately. Across the three runs, nine actual lane images restored.
