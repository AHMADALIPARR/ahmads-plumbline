#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" = 3 ] || { echo "usage: compare.sh FIRST_RUN SECOND_RUN DIGEST_TSV" >&2; exit 2; }
a=$(realpath "$1"); b=$(realpath "$2"); dest=$3
: > "$dest"
for path in rule90/haskell.tsv rule90/lisp.tsv rule90/counts.tsv rule90/bounded-check.tsv rule90/dex-reference.tsv rule90/dex-1.tsv rule90/dex-2.tsv shadow/records.tsv learning/prior-state.tsv learning/prior-t1.tsv learning/prior-fresh-queries.tsv learning/prior-active.tsv learning/projected.tsv learning/fresh.tsv learning/pretrained.tsv learning/predictions.tsv learning/frozen.sha256 learning/exact-results.tsv learning/evaluation.tsv learning/evaluation-counts.tsv learning/sources.tsv learning/candidates.tsv learning/reference.tsv learning/policy.tsv learning/admitted/qualified.tsv learning/admitted/mismatches.tsv learning/admitted/positive.bin learning/admitted/counterexamples.bin learning/admitted/admission.tsv learning/persistence/admitted.tsv learning/persistence/before.tsv learning/persistence/after.tsv learning/persistence/t1-before.tsv learning/persistence/t1-after.tsv learning/persistence/fresh-queries.tsv learning/persistence/ledger.tsv learning/persistence/spec.tsv learning/persistence/complete.tsv learning/persistence/hs.tsv learning/persistence/hs-spec.tsv learning/qualification.tsv authority/boundary.tsv authority/plasma/results.tsv; do
 cmp "$a/$path" "$b/$path"
 printf '%s\t%s\n' "$(sha256sum "$b/$path"|cut -d' ' -f1)" "$path" >> "$dest"
done
printf 'CANONICAL_COMPARISONS=%s/%s\n' "$(wc -l < "$dest")" "$(wc -l < "$dest")"
