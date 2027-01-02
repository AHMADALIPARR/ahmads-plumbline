# Qualified code promotion — training estate

Baseline `2186485e2def2dbc97b31bb58f2d705a81d90611`. Keep executable roles
separate from experimental specifications, immutable source archives and evidence.
This is a location promotion for existing bounded, merged capabilities, not an
upgrade of their qualification scope.

| Role | Stable code path | Historical evidence |
|---|---|---|
| Board-game experience generation | `runtime/orchestrator/training/selfplay/generation/` | `research/go-selfplay/experience/` |
| Serialized experience verification | `runtime/orchestrator/training/selfplay/admission/` | `research/go-selfplay/experience/admission/` |
| Persistent experience | `runtime/orchestrator/training/selfplay/persistence/` | `research/go-selfplay/persistence/` |
| Observation validation and PTM | `compiler/pueir/semantics/observation/` | `research/bio-semantics/` |
| Existing semantic admission | `compiler/pueir/kernel/go/` | Original Go regression and tensor evidence |
| Existing fixed-rule organisms | `runtime/orchestrator/training/bio001/` | Original qualified bounded run |
| Existing temporal/structural training | `runtime/orchestrator/training/sta*`, `sia001`, `t1`–`t4b` | Original bounded research gates |

Do not duplicate or relocate an entire historical implementation just to promote
its role. Preserve historical links and pinned artifact identities using relative
symlinks for the precise eight moved source files. The historical replay scripts,
all public evidence, third-party originals, licenses, and authority code are
unchanged. Existing Git symlink convention is reused; qualification requires a
checkout supporting symlinks. All eight destination blob hashes are identical to
their original source blob hashes.

New stable make entry points: `check-selfplay-generation`,
`check-selfplay-admission`, `check-selfplay-persistence`, `check-semantic-observations`.
No output changes, new dependencies, new learning authority or learned weights.

## Not promoted by this change

- Original C++/MATLAB sources and the exact historical repair patch remain in the
  standalone upstream archive and research qualification domain; no linkage.
- MATLAB training, full typed artifact lineage, solver and diagnostic/therapy
  specifications remain outside the qualified runtime.
- Resonance is a separate mathematical lane and requires scoped integration and
  independently held-out feature evaluation before learning promotion.
- Original research lanes MQS, ONEIRIC, MUTMAL and JCL crossover remain distinct;
  this promotion does not change their qualification scopes.

## Observed relocation replay

All four stable make targets executed after the move; their 4 + 16 + 10 + 18
canonical artifact hashes exactly matched the committed historical manifests.
The native SBCL restoration again recalled 335/335 completed observations and
QA5 retrieval succeeded. The source aliases resolved to all eight original blobs.
See [relocation qualification](evidence/training-promotion-qualification.tsv)
and [source map](evidence/training-promotion.tsv).
