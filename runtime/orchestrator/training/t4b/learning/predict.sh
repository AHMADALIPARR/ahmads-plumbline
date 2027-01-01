#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 3 ] || [ "$#" -eq 4 ] || { echo "usage: predict.sh VERIFIED_T3.tsv VERIFIED_T1.core NEW_OUTPUT [TASKS]" >&2; exit 2; }
t3=$(realpath "$1"); t1=$(realpath "$2")
if [ "$#" -eq 4 ]; then taskfile=$(realpath "$4"); else taskfile=; fi
mkdir "$3"; out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd)
cd "$root"
d=runtime/orchestrator/training/t4b/learning
ghc=${GHC:-ghc}; sbcl=${SBCL:-sbcl}
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
sha=$(awk -F '\t' '$1=="SBCL_CORE_SHA256"{print $2}' evidence/training/t1/qualification.tsv)
printf '%s  %s\n' "$sha" "$t1" | sha256sum -c -
sha=$(awk '$2=="./qualified.tsv" {print $1}' evidence/training/t3/replay.sha256)
test "${#sha}" -eq 64
printf '%s  %s\n' "$sha" "$t3" | sha256sum -c -
cp "${taskfile:-$d/tasks.tsv}" "$out/tasks.tsv"
awk -F '\t' -v OFS='\t' '
BEGIN {
 wanted["(commutes (eca 30) (eca 204))"]="CATALOG_COMM"
 wanted["(involution (eca 51))"]="CATALOG_INV"
 wanted["(commutes (eca 30) (eca 90))"]="CATALOG_NONCOMM"
}
$1 in wanted { if (seen[$1]++ || NF != 4 || ($2!="TRUE" && $2!="FALSE")) exit 1; print wanted[$1],$0; n++ }
END { if (n!=3) exit 1 }
' "$t3" > "$tmp/catalog.tsv"
sort "$tmp/catalog.tsv" > "$out/catalog.tsv"
# Ground Horn rules encode supplied laws and explicit *hypothetical* analogies.
# The target evaluator is not loaded or executed in this phase.
awk -F '\t' -v OFS='\t' '
{
 id=$1; kind=$3
 if(kind ~ /^LAW_/) {
   print "SEED","STRUCT_" id
   print "RULE","LAW_" id,"PRED_" id "_T","STRUCT_" id
 } else if(kind ~ /^CATALOG_/) {
   if (kind!="CATALOG_COMM" && kind!="CATALOG_INV" && kind!="CATALOG_NONCOMM") exit 1
   print "HYP","ANALOGY_" id
   print "RULE","MAP_T_" id,"PRED_" id "_T","PRIOR_" kind "_T","ANALOGY_" id
   print "RULE","MAP_F_" id,"PRED_" id "_F","PRIOR_" kind "_F","ANALOGY_" id
 } else if (kind!="UNKNOWN") exit 1
}
END { print "CHECKPOINT","BASELINE" }
' "$out/tasks.tsv" > "$out/fresh-fixture.tsv"
{
 awk -F '\t' -v OFS='\t' '{print "SEED","PRIOR_" $1 "_" ($3=="TRUE"?"T":"F")}' "$out/catalog.tsv"
 cat "$out/fresh-fixture.tsv"
} > "$out/pretrained-fixture.tsv"
"$ghc" -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$tmp" -o "$tmp/ref" kernel/inhibition/Reference.hs > "$tmp/build.log" 2>&1 || { cat "$tmp/build.log"; exit 1; }
for k in fresh pretrained; do
 "$tmp/ref" "$out/$k-fixture.tsv" "$out/$k-hs.tsv" "$out/$k-hs-events.txt" "$out/$k-hs-spec.tsv"
done
"$sbcl" --script kernel/inhibition/measure.lisp "$out/fresh-fixture.tsv" "$out/fresh.tsv" "$out/fresh-events.txt" "$out/fresh-spec.tsv" > "$out/fresh.log" 2>&1
"$sbcl" --core "$t1" --script "$d/restore.lisp" "$out/pretrained-fixture.tsv" "$out/pretrained.tsv" "$out/pretrained-events.txt" "$out/pretrained-spec.tsv" "$out/transfer.core" "$out/before-state.txt" "$out/t1-before.tsv" "$out/pretrained-hs.tsv" > "$out/pretrained.log" 2>&1 || { tail -40 "$out/pretrained.log"; exit 1; }
for k in fresh pretrained; do
 cmp "$out/$k.tsv" "$out/$k-hs.tsv"
 cmp "$out/$k-events.txt" "$out/$k-hs-events.txt"
 cmp "$out/$k-spec.tsv" "$out/$k-hs-spec.tsv"
 awk -F '\t' -v OFS='\t' -v agent="$k" '
 FILENAME==ARGV[1] {if($3=="ACTIVE") active[$4]=1;next}
 FILENAME==ARGV[2] {if($2=="HYPOTHESIS_ONLY") hyp[$3]=1;next}
 {
 t="PRED_" $1 "_T"; f="PRED_" $1 "_F"
 if (active[t] && active[f] || hyp[t] && hyp[f]) exit 1
 print agent,$1,(active[t]?"DEDUCTION_TRUE":active[f]?"DEDUCTION_FALSE":hyp[t]?"HYPOTHESIS_TRUE":hyp[f]?"HYPOTHESIS_FALSE":"ABSTAIN")
 }' "$out/$k.tsv" "$out/$k-spec.tsv" "$out/tasks.tsv" > "$out/$k-predictions.tsv"
done
cat "$out/fresh-predictions.tsv" "$out/pretrained-predictions.tsv" > "$out/predictions.tsv"
(cd "$out" && sha256sum tasks.tsv catalog.tsv fresh-fixture.tsv pretrained-fixture.tsv fresh-predictions.tsv pretrained-predictions.tsv predictions.tsv) > "$out/frozen.sha256"
sha256sum "$out/transfer.core" | cut -d' ' -f1 > "$out/core.sha256"
test "$(wc -l < "$out/t1-before.tsv")" -eq 512
sha=$(awk '$2=="checkpoint-post.tsv"{print $1}' evidence/training/t1/replay.sha256)
printf "%s  %s\n" "$sha" "$out/t1-before.tsv" | sha256sum -c -
cat "$out/predictions.tsv"
