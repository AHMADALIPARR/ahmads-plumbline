#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
[ "$#" = 1 ] || exit 2
mkdir "$1"; out=$(realpath "$1")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd)
cd "$root"
d=runtime/orchestrator/training/sta001/symbolic
sha256sum -c kernel/symbolic/source.sha256
cat "$d/definitions.sexp" "$d/queries.sexp" | paste - "$d/expected.txt" > "$out/expected.tsv"
"${SBCL:-sbcl}" --script kernel/symbolic/kernel.lisp full "$d/definitions.sexp" "$d/queries.sexp" > "$out/full.tsv"
"${SBCL:-sbcl}" --script kernel/symbolic/kernel.lisp save "$d/definitions.sexp" "$out/kernel.core" > "$out/prefix.tsv"
(cd "$out"; sha256sum kernel.core > core.sha256; sha256sum -c core.sha256)
"${SBCL:-sbcl}" --noinform --core "$out/kernel.core" "$d/queries.sexp" > "$out/queries.tsv"
cat "$out/prefix.tsv" "$out/queries.tsv" > "$out/restored.tsv"
cmp "$out/full.tsv" "$out/expected.tsv"
cmp "$out/restored.tsv" "$out/expected.tsv"
printf 'SYMBOLIC_EXPRESSION_RECORDS\t%s/%s\n' "$(wc -l < "$out/restored.tsv")" "$(wc -l < "$out/expected.tsv")"
