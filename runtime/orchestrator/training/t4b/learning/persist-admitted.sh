#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 3 ] || { echo "usage: persist-admitted.sh VERIFIED_T1.core VERIFIED_CONTINUATION NEW_OUTPUT" >&2; exit 2; }
t1=$(realpath "$1"); c=$(realpath "$2")
mkdir "$3"; out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd)
cd "$root"
d=runtime/orchestrator/training/t4b/learning
sbcl=${SBCL:-sbcl}
sha=$(awk -F '\t' '$1=="SBCL_CORE_SHA256"{print $2}' evidence/training/t1/qualification.tsv)
printf '%s  %s\n' "$sha" "$t1" | sha256sum -c -
cmp "$c/continued.tsv" "$c/continued-hs.tsv"
cmp "$c/continued-events.txt" "$c/continued-hs-events.txt"
cmp "$c/continued-spec.tsv" "$c/continued-hs-spec.tsv"
# Replay the already independently verified final fixture into the restored
# T1 image and save the complete post-admission world, not only predictions.
"$sbcl" --core "$t1" --script "$d/persist-admitted.lisp" "$c/complete-fixture.tsv" "$c/admitted-observations.tsv" "$c/continued-hs.tsv" "$out/ledger.tsv" "$out/events.txt" "$out/spec.tsv" "$out/admitted.core" "$out/before-state.txt" "$out/t1-before.tsv" > "$out/save.log" 2>&1 || { tail -40 "$out/save.log" >&2; exit 1; }
cmp "$c/continued.tsv" "$out/ledger.tsv"
cmp "$c/continued-events.txt" "$out/events.txt"
cmp "$c/continued-spec.tsv" "$out/spec.tsv"
cmp "$c/t1-after.tsv" "$out/t1-before.tsv"
sha256sum "$out/admitted.core" | cut -d' ' -f1 > "$out/core.sha256"
printf '%s  %s\n' "$(cat "$out/core.sha256")" "$out/admitted.core" | sha256sum -c -
"$sbcl" --core "$out/admitted.core" "$out/after-state.txt" "$out/t1-after.tsv" "$out/fresh-queries.tsv" > "$out/restore.log" 2>&1 || { tail -40 "$out/restore.log" >&2; exit 1; }
cmp "$out/before-state.txt" "$out/after-state.txt"
cmp "$out/t1-before.tsv" "$out/t1-after.tsv"
awk -F '\t' '{print "FRESH_" $1 "_" ($2=="1"?"T":"F")}' "$c/admitted-observations.tsv" | sort > "$out/expected-fresh.tsv"
cmp "$out/expected-fresh.tsv" "$out/fresh-queries.tsv"
printf 'POST_ADMISSION_REPLAY_PARITY\t3/3\nPOST_ADMISSION_STATE_DRIFT\t0\nPOST_ADMISSION_T1_RECORDS\t%s\nPOST_ADMISSION_FRESH_RELATION_QUERIES\t%s\n' "$(wc -l < "$out/t1-after.tsv")" "$(wc -l < "$out/fresh-queries.tsv")" > "$out/qualification.tsv"
cat "$out/qualification.tsv"
