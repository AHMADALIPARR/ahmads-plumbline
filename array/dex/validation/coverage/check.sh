#!/bin/sh
set -eu
cd "$(dirname "$0")/../../../.."
: "${GHC:=ghc}"
dir=array/dex/validation/coverage
sha256sum -c "$dir/source.sha256" >&2
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
awk -F '\t' 'NR>1 {print $1 "\t" $2}' "$dir/operations.tsv" | LC_ALL=C sort > "$tmp/ledger"
for f in array/dex/original/*.dex; do
    awk -v name="$(basename "$f" .dex)" '/^def / {n=$2; sub(/\(.*/, "", n); print name "\t" n}' "$f"
done | LC_ALL=C sort > "$tmp/definitions"
cmp "$tmp/definitions" "$tmp/ledger"
"$GHC" -O1 -Wall -Wno-unused-imports -outputdir "$tmp" -icompiler/pueir/kernel/src -icompiler/pueir/native/circuit -icompiler/pueir/frontend -iquantum/circuits -iverify/refinement "$dir/Coverage.hs" -o "$tmp/coverage" >&2
"$tmp/coverage" > "$tmp/results"
awk -F '\t' 'NR>1 {n=split($4,ids,","); for(i=1;i<=n;i++) print ids[i]}' "$dir/operations.tsv" | LC_ALL=C sort -u > "$tmp/required"
awk -F '\t' '$2=="PASS" {print $1}' "$tmp/results" | LC_ALL=C sort -u > "$tmp/executed"
test -z "$(comm -23 "$tmp/required" "$tmp/executed")"
cat "$tmp/results"
printf 'ORIGINAL_DEFINITIONS=%s\n' "$(wc -l < "$tmp/ledger")"
printf 'INDEPENDENT_HASKELL_CHECKS=%s\n' "$(wc -l < "$tmp/results")"
printf 'FRESH_NATIVE_DEX_CHECKS=0\n'
