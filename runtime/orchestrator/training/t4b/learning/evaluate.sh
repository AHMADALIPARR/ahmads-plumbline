#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 2 ] || { echo "usage: evaluate.sh FROZEN_PREDICTIONS NEW_OUTPUT" >&2; exit 2; }
pred=$(realpath "$1")
mkdir "$2"; out=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd)
cd "$root"
d=runtime/orchestrator/training/t4b/learning
ghc=${GHC:-ghc}
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
(cd "$pred" && sha256sum -c frozen.sha256)
cmp "$d/tasks.tsv" "$pred/tasks.tsv"
# Candidate claims are frozen before generating independent expected labels.
sha256sum "$d/predict.sh" "$d/restore.lisp" "$d/tasks.tsv" kernel/inhibition/measure.lisp kernel/inhibition/Reference.hs > "$out/qa5-sources.sha256"
sha256sum "$d/ExactTransfer.hs" "$d/tasks.tsv" compiler/pueir/kernel/src/Pueir/ExactAlgebra.hs > "$out/reference-sources.sha256"
qa=$(sha256sum "$out/qa5-sources.sha256" | cut -d' ' -f1)
hs=$(sha256sum "$out/reference-sources.sha256" | cut -d' ' -f1)
printf 'SBCL_QA5\t%s\nHASKELL_EXACT\t%s\n' "$qa" "$hs" > "$out/sources.tsv"
awk -F '\t' -v OFS='\t' -v digest="$qa" '
$3!="ABSTAIN" {
 if ($3!="DEDUCTION_TRUE" && $3!="DEDUCTION_FALSE" && $3!="HYPOTHESIS_TRUE" && $3!="HYPOTHESIS_FALSE") exit 1
 print "SYMBOLIC_TRANSFER","1","BIT",$2,$2 "-input",($3 ~ /_TRUE$/?1:0),"EXACT","0",$1 "-v1","SBCL_QA5",digest
}' "$pred/predictions.tsv" > "$out/candidates.tsv"
"$ghc" -O2 -Wall -Werror -Wno-unused-imports -hide-all-packages -package base -i"compiler/pueir/kernel/src" -outputdir "$tmp" -o "$tmp/exact" "$d/ExactTransfer.hs" > "$out/build.log" 2>&1 || { cat "$out/build.log"; exit 1; }
"$tmp/exact" "$pred/tasks.tsv" > "$out/exact-results.tsv"
awk -F '\t' -v OFS='\t' -v digest="$hs" '
NR==FNR { truth[$1]=$3; next }
$3!="ABSTAIN" {
 if (!($2 in truth)) exit 1
 print "SYMBOLIC_TRANSFER","1","BIT",$2,$2 "-input",(truth[$2]=="TRUE"?1:0),"EXACT","0",$1 "-v1","HASKELL_EXACT",digest
}' "$out/exact-results.tsv" "$pred/predictions.tsv" > "$out/reference.tsv"
awk -F '\t' -v OFS='\t' '
NR==FNR { truth[$1]=$3; next }
{ expected=truth[$2]; if(expected!="TRUE"&&expected!="FALSE") exit 1
 status=($3=="ABSTAIN"?"ABSTAIN":($3 ~ ("_" expected "$")?"MATCH":"MISMATCH"))
 print $1,$2,$3,expected,status
}' "$out/exact-results.tsv" "$pred/predictions.tsv" > "$out/evaluation.tsv"
awk -F '\t' -v OFS='\t' '{n[$1,$5]++} END {for(k in n){split(k,v,SUBSEP);print v[1],v[2],n[k]}}' "$out/evaluation.tsv" | sort > "$out/evaluation-counts.tsv"
cat "$out/evaluation-counts.tsv"
