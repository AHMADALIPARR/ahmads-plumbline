# DSSS-RECOVERY-001 — source-locked solver architecture

Upstream: [SNAPKITTYWEST/dsss](https://github.com/SNAPKITTYWEST/dsss/tree/7c89343f0b174d5d71dc6e02e7ced5e60483da93)
Pinned revision: 7c89343f0b174d5d71dc6e02e7ced5e60483da93.

The adjacent source-lock.tsv records the 16 selected files inspected at this revision: 14 implementation/policy files, README, and LICENSE. This is a scoped inventory, not a full repository inventory. Original sources are not copied into Plumbline or relabeled. DSSS uses BSL-1.1 as its primary license (research, evaluation and open-source use permitted, production commercial use restricted), with BSD-3-Clause for contributions and a stated 2030-01-01 change date subject to its original terms. Do not infer compatibility with Plumbline's licensing terms or a new commercial grant. Keep checkout separate pending explicit integration/license review.

## Reproduce the source identity audit

From a network-enabled machine, in a fresh external directory:

```sh
git clone --no-checkout https://github.com/SNAPKITTYWEST/dsss.git dsss-reference
git -C dsss-reference checkout --detach 7c89343f0b174d5d71dc6e02e7ced5e60483da93
# Set LOCK to the absolute path of this directory's source-lock.tsv.
set -eu
test "$(git -C dsss-reference rev-parse HEAD)" = 7c89343f0b174d5d71dc6e02e7ced5e60483da93
tab=$(printf '\t')
count=0
while IFS="$tab" read -r expected path; do
    [ "$expected" = blob_sha ] && continue
    actual=$(git -C dsss-reference hash-object -- "$path")
    test "$actual" = "$expected"
    count=$((count+1))
done < "$LOCK"
test "$count" -eq 16
printf 'verified=%s\n' "$count"
```

GitHub source reads resolved all 16 blob IDs at the pinned revision. External checkout and native replay were not performed here: direct GitHub DNS resolution failed in the execution environment; GHC, Idris 2, Scala and Futhark were unavailable. No compiler or solver qualification is credited.

## Integration classification

| Source family | Candidate Plumbline role | Current limitation |
|---|---|---|
| Circuit TypeNat, DSL, Core, Vec, Gate | compiler/pueir typed widths, finite indices, selector lowering | Compiler checks pending; Fits i 0 uses saturated Nat subtraction; Slice uses Fits but not ValidSlice |
| Circuit Builder, Lower/Pass | compiler/pueir DAG and typed lowering certificates | State and HashMap dependencies; explicit error stubs for constant/input/unary/binary/mux/concat/extract/register lowering |
| Idris TypeNet, CADModel | verify/refinement resource/shape constraints | Undefined types and incomplete propagation; no QTT or termination credit |
| Futhark kernel | array constraint batch evaluation | det4x4 is diagonal product only; is_orthogonal returns true; not a valid geometry verifier |
| Scala ConstraintSolver | compiler/scala symbolic parsing | Fastparse dependency, restricted symbols and fixed-width integers; no complete SMT-LIB parsing or proof translation credited |
| Python Trig | historical theory specification only | interval consistency and orthogonality return true; incomplete CAD; no Python runtime integration |
| Circom | future separate constraint experiment | circomlib dependency and finite-field semantics; no ZK proof or general nonlinear solver credit |
| SGMT stylesheet | solver tactic policy candidate | policy must never change source semantics or create admission authority |

C3-kernel is linked by the upstream README as solver foundation. It was not recovered or independently inspected by this gate. No general CDCL(T), CAD completeness, certificate, solver superiority, or physics correctness claim.

## Proposed first executable gate

DSSS-TYPED-001: a dependency-minimal typed circuit derivative after source/license review. Compile valid widths and negative cases (zero width, mismatched composition, reversed slice, out-of-range endpoints); prove or verify finite selector equivalence to the existing ternary grammar, preserve DAG semantics and deterministic serialization. Reuse existing PUEIR admission rather than inventing a new authority registry. Only then address the SMT parser or nonlinear arithmetic. CERN applications must use separate Lorentz-signature contracts, not SO(3) or ordinary Euclidean orthogonality as a substitute.

No new runtime dependency, upstream source modification, CERN branch change, or World Tick commitment.

## Actual source recovery and first native slice
The earlier source-lock-only status above is historical. The pinned Git tree was recovered and all 28 blob identities inventoried in full-source.tsv. All 26 non-GIF files are preserved byte-identically under original/, including the original licensing. Two large demonstration GIFs remain pinned upstream by blob identity, outside the executable import. The new original-compile-exits.tsv records seven original Circuit module compile attempts (all exit 1 with GHC 9.6.6). Original source defects are not silently repaired.

The isolated derivative in [compiler/constraints/typed](../../../compiler/constraints/typed/) implements and qualifies positive widths, strict wiring and classical combinational lowering to the existing ternary grammar. Two fresh runs agree byte-for-byte on 1,760 independent C99/Haskell rows. Four invalid type controls and five unsupported circuit controls fail closed. See the derivative README and replay script. All remaining source families retain their original uncovered obligations; no new runtime dependencies or license changes.
