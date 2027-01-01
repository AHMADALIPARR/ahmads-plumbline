#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 4 ] || { echo "usage: expanded-evaluate.sh FROZEN_PREDICTIONS FRESH_APL FRESH_CIRCUITS NEW_OUTPUT" >&2; exit 2; }
pred=$(realpath "$1"); apl=$(realpath "$2"); circuits=$(realpath "$3")
mkdir "$4"; out=$(realpath "$4")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd)
cd "$root"
d=runtime/orchestrator/training/t4b/learning
ghc=${GHC:-ghc}
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
(cd "$pred" && sha256sum -c frozen.sha256)
cmp "$d/expanded-tasks.tsv" "$pred/tasks.tsv"
sha256sum "$d/predict.sh" "$d/restore.lisp" "$d/expanded-tasks.tsv" kernel/inhibition/measure.lisp kernel/inhibition/Reference.hs > "$out/qa5-sources.sha256"
sha256sum "$d/Expanded.hs" "$d/expanded-tasks.tsv" compiler/pueir/kernel/src/Pueir/ExactAlgebra.hs compiler/pueir/stages/OmegaResonance.hs verify/omega/OmegaTypes.hs runtime/orchestrator/shadow/Shadow.hs "$d/../arrays/APL.dx" "$d/../arrays/Reference.hs" "$d/../circuits/Laws.hs" > "$out/reference-sources.sha256"
# Stable names bind these fresh producer outputs without embedding ephemeral paths.
for pair in "APL_CANDIDATE:$apl/candidate.tsv" "APL_REFERENCE:$apl/reference.tsv" "CIRCUIT_LAWS:$circuits/laws.tsv"; do
 path=${pair#*:}; name=${pair%%:*}
 printf '%s  %s\n' "$(sha256sum "$path" | cut -d' ' -f1)" "$name" >> "$out/reference-sources.sha256"
done
qa=$(sha256sum "$out/qa5-sources.sha256" | cut -d' ' -f1)
hs=$(sha256sum "$out/reference-sources.sha256" | cut -d' ' -f1)
printf 'SBCL_QA5\t%s\nHASKELL_EXACT\t%s\n' "$qa" "$hs" > "$out/sources.tsv"
awk -F '\t' -v OFS='\t' -v digest="$qa" '
$3!="ABSTAIN" {
 if ($3!="DEDUCTION_TRUE" && $3!="DEDUCTION_FALSE" && $3!="HYPOTHESIS_TRUE" && $3!="HYPOTHESIS_FALSE") exit 1
 print "SYMBOLIC_TRANSFER","1","BIT",$2,$2 "-input",($3 ~ /_TRUE$/?1:0),"EXACT","0",$1 "-v1","SBCL_QA5",digest
}' "$pred/predictions.tsv" > "$out/candidates.tsv"
"$ghc" -O2 -Wall -hide-all-packages -package base -icompiler/pueir/kernel/src -icompiler/pueir/stages -iverify/omega -iruntime/orchestrator/shadow -icompiler/pueir/native/circuit -outputdir "$tmp" -o "$tmp/exact" "$d/Expanded.hs" > "$out/build.log" 2>&1 || { cat "$out/build.log"; exit 1; }
"$tmp/exact" "$pred/tasks.tsv" "$apl/candidate.tsv" "$apl/reference.tsv" "$circuits/laws.tsv" > "$out/exact-results.tsv"
awk -F '\t' -v OFS='\t' -v digest="$hs" '
NR==FNR { truth[$1]=$3; next }
$3!="ABSTAIN" {
 if (!($2 in truth) || truth[$2]=="UNESTABLISHED") exit 1
 print "SYMBOLIC_TRANSFER","1","BIT",$2,$2 "-input",(truth[$2]=="TRUE"?1:0),"EXACT","0",$1 "-v1","HASKELL_EXACT",digest
}' "$out/exact-results.tsv" "$pred/predictions.tsv" > "$out/reference.tsv"
awk -F '\t' -v OFS='\t' '
NR==FNR { truth[$1]=$3; next }
{ expected=truth[$2]; if(expected!="TRUE"&&expected!="FALSE"&&expected!="UNESTABLISHED") exit 1
 if(expected=="UNESTABLISHED" && $3!="ABSTAIN") exit 1
 status=($3=="ABSTAIN"?"ABSTAIN":($3 ~ ("_" expected "$")?"MATCH":"MISMATCH"))
 print $1,$2,$3,expected,status
}' "$out/exact-results.tsv" "$pred/predictions.tsv" > "$out/evaluation.tsv"
awk -F '\t' -v OFS='\t' '{n[$1,$5]++} END {for(k in n){split(k,v,SUBSEP);print v[1],v[2],n[k]}}' "$out/evaluation.tsv" | sort > "$out/evaluation-counts.tsv"
cat "$out/evaluation-counts.tsv"
