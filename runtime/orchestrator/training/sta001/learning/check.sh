#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 3 ] || { echo "usage: check.sh T1_CORE VERIFIED_T4B_ALL_OBSERVED NEW_OUTPUT" >&2; exit 2; }
t1=$(realpath "$1");prior=$(realpath "$2");mkdir "$3";out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd);cd "$root"
d=runtime/orchestrator/training/sta001/learning
tmp=$(mktemp -d);trap 'rm -rf "$tmp"' EXIT
# Verify original native image and its canonical state before replaying the
# independently checked complete prior fixture into T1's extensible image.
printf '%s  %s\n' "$(cat "$prior/post-admit/core.sha256")" "$prior/post-admit/admitted.core"|sha256sum -c -
sha=$(awk -F '\t' '$1=="SBCL_CORE_SHA256"{print $2}' evidence/training/t1/qualification.tsv)
printf '%s  %s\n' "$sha" "$t1"|sha256sum -c -
"${SBCL:-sbcl}" --core "$prior/post-admit/admitted.core" "$out/prior-state.tsv" "$out/prior-t1.tsv" "$out/prior-queries.tsv" > "$out/prior-restore.log" 2>&1
cmp "$prior/post-admit/before-state.txt" "$out/prior-state.tsv"
cmp "$prior/post-admit/t1-before.tsv" "$out/prior-t1.tsv"
cmp "$prior/post-admit/fresh-queries.tsv" "$out/prior-queries.tsv"
sh "$d/predict.sh" "$t1" "$prior/complete-fixture.tsv" "$out/prediction" > "$out/predict.log" 2>&1
# Reconstituted prior ledger must match historical native admitted image.
awk -F '\t' '$2!="STA_PREDICT"' "$out/prediction/ledger.tsv" > "$tmp/prior.tsv"
cmp "$prior/post-admit/ledger.tsv" "$tmp/prior.tsv"
sh "$d/evaluate.sh" "$out/prediction" "$out/evaluation"
(cd compiler/pueir/kernel/go; export GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOCACHE=${GOCACHE:-$tmp/go-cache}; mkdir -p "$GOCACHE"; "${OMEGA_GO:-go}" build -buildvcs=false -o "$tmp/admit" .)
e="$out/evaluation"
sha256sum -c "$e/qa5-sources.sha256" > "$out/qa5-source-readback.log"
sha256sum -c "$e/reference-sources.sha256" > "$out/reference-source-readback.log"
printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(sha256sum "$e/sources.tsv"|cut -d' ' -f1)" "$(sha256sum "$e/reference.tsv"|cut -d' ' -f1)" > "$e/policy.tsv"
anchor=$(sha256sum "$e/policy.tsv"|cut -d' ' -f1)
"$tmp/admit" --tensor-admit "$e/policy.tsv" "$anchor" "$e/sources.tsv" "$e/reference.tsv" "$e/candidates.tsv" "$out/admitted"
"$tmp/admit" --tensor-check "$e/policy.tsv" "$anchor" "$e/sources.tsv" "$e/reference.tsv" "$out/admitted/positive.bin" "$out/admitted/counterexamples.bin"
sh "$d/persist.sh" "$t1" "$out/prediction" "$out/admitted/qualified.tsv" "$out/persistence" > "$out/persist.log" 2>&1
cat "$e/evaluation-counts.tsv" "$out/admitted/admission.tsv" > "$out/qualification.tsv"
grep '^STA_' "$out/persist.log" >> "$out/qualification.tsv"
cat "$out/qualification.tsv"
