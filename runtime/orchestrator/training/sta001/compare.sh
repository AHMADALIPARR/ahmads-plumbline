#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" = 4 ] || { echo "usage: compare.sh FIRST_RUN SECOND_RUN FIRST_SYMBOLIC_OUTPUT DIGEST_TSV" >&2; exit 2; }
a=$(realpath "$1"); b=$(realpath "$2"); sym=$(realpath "$3"); dest=$4
: > "$dest"
for path in symbolic/full.tsv symbolic/expected.tsv symbolic/prefix.tsv symbolic/queries.tsv symbolic/restored.tsv; do
  base=${path#symbolic/}
  cmp "$sym/$base" "$b/$path"
  printf '%s\t%s\n' "$(sha256sum "$b/$path"|cut -d' ' -f1)" "$path" >> "$dest"
done
for path in rule90/haskell.tsv rule90/lisp.tsv rule90/counts.tsv rule90/dex.tsv rule90/dex-reference.tsv rule90/direct.tsv rule90/sequential.tsv shadow/records.txt learning/qualification.tsv learning/prior-state.tsv learning/prior-t1.tsv learning/prior-queries.tsv learning/prediction/predictions.tsv learning/prediction/fixture.tsv learning/prediction/complete.tsv learning/prediction/ledger.tsv learning/prediction/spec.tsv learning/prediction/t1-before.tsv learning/prediction/frozen.sha256 learning/evaluation/exact-results.tsv learning/evaluation/evaluation.tsv learning/evaluation/evaluation-counts.tsv learning/evaluation/candidates.tsv learning/evaluation/reference.tsv learning/evaluation/policy.tsv learning/evaluation/sources.tsv learning/admitted/qualified.tsv learning/admitted/mismatches.tsv learning/admitted/positive.bin learning/admitted/counterexamples.bin learning/admitted/admission.tsv learning/persistence/admitted.tsv learning/persistence/before.tsv learning/persistence/after.tsv learning/persistence/t1-before.tsv learning/persistence/t1-after.tsv learning/persistence/sorted-queries.tsv plasma/results.tsv; do
  cmp "$a/$path" "$b/$path"
  printf '%s\t%s\n' "$(sha256sum "$b/$path"|cut -d' ' -f1)" "$path" >> "$dest"
done
printf 'CANONICAL_COMPARISONS=%s/%s\n' "$(wc -l < "$dest")" "$(wc -l < "$dest")"
