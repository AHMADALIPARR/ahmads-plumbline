#!/bin/sh
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 2 ] || { echo "usage: evaluate.sh FROZEN_PREDICTIONS NEW_OUTPUT" >&2; exit 2; }
pred=$(realpath "$1"); mkdir "$2"; out=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd); cd "$root"
d=runtime/orchestrator/training/sta001/learning
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
(cd "$pred"; sha256sum -c frozen.sha256)
"${GHC:-ghc}" -O2 -Wall -hide-all-packages -package base -iruntime/orchestrator/memory -icompiler/pueir/kernel/src -iruntime/orchestrator/shadow -icompiler/pueir/native/circuit -outputdir "$tmp" -main-is Main -o "$tmp/exact" "$d/Exact.hs" > "$out/build.log" 2>&1
"$tmp/exact" "$pred/tasks.tsv" > "$out/exact-results.tsv"
sha256sum "$d/restore.lisp" "$d/predict.sh" "$d/tasks.tsv" kernel/inhibition/measure.lisp > "$out/qa5-sources.sha256"
sha256sum "$d/Exact.hs" runtime/orchestrator/memory/EpisodicMemoryEngine.hs runtime/orchestrator/shadow/Shadow.hs compiler/pueir/kernel/src/Pueir/ExactAlgebra.hs > "$out/reference-sources.sha256"
qa=$(sha256sum "$out/qa5-sources.sha256"|cut -d' ' -f1); hs=$(sha256sum "$out/reference-sources.sha256"|cut -d' ' -f1)
printf 'SBCL_QA5\t%s\nHASKELL_EXACT\t%s\n' "$qa" "$hs" > "$out/sources.tsv"
awk -F '\t' -v OFS='\t' -v digest="$qa" '$3!="ABSTAIN"{print "SYMBOLIC_TRANSFER","1","BIT",$2,$2 "-input",1,"EXACT","0",$1 "-v1","SBCL_QA5",digest}' "$pred/predictions.tsv" > "$out/candidates.tsv"
awk -F '\t' -v OFS='\t' -v digest="$hs" 'NR==FNR{truth[$1]=$2;next}$3!="ABSTAIN"{if(!(truth[$2]=="TRUE"||truth[$2]=="FALSE"))exit 1;print "SYMBOLIC_TRANSFER","1","BIT",$2,$2 "-input",(truth[$2]=="TRUE"?1:0),"EXACT","0",$1 "-v1","HASKELL_EXACT",digest}' "$out/exact-results.tsv" "$pred/predictions.tsv" > "$out/reference.tsv"
awk -F '\t' -v OFS='\t' 'NR==FNR{truth[$1]=$2;next}{print $1,$2,$3,truth[$2],($3=="ABSTAIN"?"ABSTAIN":truth[$2]=="TRUE"?"MATCH":"MISMATCH")}' "$out/exact-results.tsv" "$pred/predictions.tsv" > "$out/evaluation.tsv"
awk -F '\t' -v OFS='\t' '{n[$1,$5]++}END{for(k in n){split(k,v,SUBSEP);print v[1],v[2],n[k]}}' "$out/evaluation.tsv"|sort > "$out/evaluation-counts.tsv"
cat "$out/evaluation-counts.tsv"
