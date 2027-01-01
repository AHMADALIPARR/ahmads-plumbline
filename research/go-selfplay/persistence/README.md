# AZ-006 — persistent Lisp board-game experience

Pinned main: `5726ae0cde2cf376ac58ee75515a3f43285836bb` (merged AZ-005B).
The earlier standalone AGPL-only C++ experiment remains untouched and
separate. This adapter uses the existing qualified Go data interface;
no source from the board-game engine is linked into the Lisp world. No
claim of combined-work license approval. Synthetic board-game evidence
only. No new evaluator, serializer, learning framework or dependencies.

## Recover rather than regenerate

The input is the previously admitted AZ-005B directory, not unverified
raw self-play. Check every one of its 16 committed canonical artifact
hashes against the exact prior manifest; use unchanged PUEIR
`--tensor-check` on both streams, then `--tensor-admit` with the pinned
source/reference policy to reconstruct and compare all five binary,
TSV and ledger files. No new C++ compilation or generation is needed.
The recovered private AZ-005B archive passed all 28 file digests before
this run. That archive is deliberately not committed to the repository.

## Actual existing episodic engine and QA5

Each of 335 qualified rows becomes one `plumbline.episodic:make-episode`
with its original exact TSV bytes, frame and source digests, history,
move and policy metadata. The episode key is the original game/ply
signature, not the board bytes. Use `record-episode`, `recall`,
`recall-by-agent`, `episode-content-digest`, `memory-invariants-p`,
and `memory-snapshot` from the original engine. The existing
`approved` outcome means only a locally accepted observation, not
permission to take an action. Trust 1 and timestamp/recall time 0 are
explicit logical fixture values, not wall time, confidence in a learned
policy or a WORM seal. No evaporation or elapsed-time policy is claimed.

Admit only exact rows in the prior verified qualified TSV; check the
pinned file digest again inside Lisp. A duplicate uses the existing
engine's duplicate rejection; an altered row with the same signature
and even a syntactically valid changed frame digest is refused. The
existing clone-on-recall interface prevents mutation of a returned copy
from changing the stored record. Keep rejected/capped input available
as separate test evidence, never as episodes, seeds or training targets.

Retrieve all 36 completed histories by game and sort by ply. Compare
all 335 stored prefixes to the actual ordered preceding actions. Use
native QA5 `supported` and its original proof-ancestry validation on
one game's retrieved episode IDs at a time; do not expand the original
500-clause bound or pretend simultaneous global closure. Both source
and restored worlds answer all 335 record queries, and a fresh
conjunctive inference from two actual admitted observations recognizes
the history witness while an unsupported ID remains inactive.

In the actual corpus, `AZ005_G11_P006` and `AZ005_G12_P006` have the
same width, komi, visible pre-state, mover, ko and pass count, but
*different* ordered histories and legal action masks. The respective
masks are `0,0,0,1,1` and `0,0,0,0,1`. Both records remain independently
retrievable with different frame digests. This is a witnessed positional
superko distinction in the admitted data, not a new training example.

## Native checkpoint restoration

Save the actual SBCL world containing the existing episodic memory
singleton; unload the native SHA-256 library before saving. Restore
from a fresh process using a relocated digest library and verify the
checkpoint and shared-library hashes before loading. Restore without
reading the original qualified TSV; emit it from actual recalled episode
contents. Compare the exact TSV with its source, plus the record-digest
index, canonical `memory-snapshot`, chronological prefixes, QA5 retrieval
and witness/control records. Reject a modified input TSV before core
creation; reject a modified core before native loading. The image is
local research state and contains no WORM-sealed episodes. No ATS issuer,
World Tick or production authority is invoked. The scoped world is a
new experimental SBCL image, not a mutation of the earlier T1/BIO images.

## Replay

Use Go 1.24.4, SBCL 2.5.2.debian and the existing C99 SHA-256 source
(`GO`, `SBCL` and `CC` override the executable paths). From repository root:

```sh
sh research/go-selfplay/persistence/replay.sh /path/to/az005b-admission /tmp/az006-first
sh research/go-selfplay/persistence/replay.sh /path/to/az005b-admission /tmp/az006-fresh
cmp /tmp/az006-first/canonical.sha256 /tmp/az006-fresh/canonical.sha256
cmp research/go-selfplay/persistence/canonical.sha256 /tmp/az006-first/canonical.sha256
```

The two actual clean native runs matched 10/10 canonical artifacts;
7/7 before/after state artifacts per run and all 335 exact rows in
both restored processes. Actual core sizes: 34,476,248 and 34,509,024
bytes. Native heap bytes are not required to match across processes;
individual checkpoint hashes verify the images, while deterministic
payloads match byte-for-byte. Three exploratory adapter attempts failed
on Lisp syntax/package binding and received no qualification credit.
See `qualification.tsv` and `canonical.sha256`. No learned weights,
MATLAB training, generalized planner, full historical episodic
ATS regression or claim of policy quality. Raw game data, private
checkpoint and reconstructed binary evidence remain outside Git.
