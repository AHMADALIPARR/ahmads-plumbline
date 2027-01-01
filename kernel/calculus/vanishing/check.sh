#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
[ "$#" = 1 ] || exit 2
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd);cd "$root"
d=kernel/calculus/vanishing
mkdir "$1";out=$(realpath "$1")
(cd archive/upstream/vanishing-calculator/original;sha256sum -c ../provenance/source.sha256)> "$out/source-lock.log"
"${GHC:-ghc}" -Wall -O2 -hide-all-packages -package base -icompiler/pueir/kernel/src -outputdir "$out/ghc" -o "$out/reference" "$d/Reference.hs"
"$out/reference" generate > "$out/generated.sexp"
cat "$d/fixtures.sexp" "$out/generated.sexp" > "$out/requests.sexp"
"$out/reference" check "$out/requests.sexp" > "$out/reference.tsv"
sh "$d/run.sh" "$out/requests.sexp" "$out/native" > "$out/native-results.tsv"
cmp "$out/reference.tsv" "$out/native-results.tsv"
test "$(wc -l < "$out/reference.tsv")" = 258
printf '%s\n' '(commit x)' > "$out/negative-only.sexp"
sh "$d/run.sh" "$out/negative-only.sexp" "$out/negative-only" > "$out/negative-only.tsv"
grep -Fx "$(printf '1\tREJECTED\tUNADMITTED')" "$out/negative-only.tsv"
awk -F'\t' 'BEGIN{OFS="\t"}{if($3!="UNADMITTED")exit 1;n[$2]++}END{for(k in n)print k,n[k]}' "$out/native-results.tsv"|sort > "$out/counts.tsv"
cat "$out/counts.tsv"
