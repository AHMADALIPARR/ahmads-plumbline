#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 3 ] || { echo "usage: check.sh T1_CORE VERIFIED_STA001_LEARNING NEW_OUTPUT" >&2; exit 2; }
t1=$(realpath "$1");prior=$(realpath "$2");mkdir "$3";out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd);cd "$root"
d=runtime/orchestrator/training/sta002/learning
tmp=$(mktemp -d);trap 'rm -rf "$tmp"' EXIT
ghc=${GHC:-ghc}; sbcl=${SBCL:-sbcl}
sha=$(awk -F '\t' '$1=="SBCL_CORE_SHA256"{print $2}' evidence/training/t1/qualification.tsv)
printf '%s  %s\n' "$sha" "$t1"|sha256sum -c -
# Archive must first have been verified against its external manifest.
"$sbcl" --core "$prior/persistence/admitted.core" "$out/prior-state.tsv" "$out/prior-t1.tsv" "$out/prior-fresh-queries.tsv" > "$out/prior-restore.log" 2>&1
cmp "$prior/persistence/before.tsv" "$out/prior-state.tsv"
cmp "$prior/persistence/t1-before.tsv" "$out/prior-t1.tsv"
cmp "$prior/persistence/fresh-queries.tsv" "$out/prior-fresh-queries.tsv"
"$sbcl" --core "$t1" --script "$d/restore.lisp" seeds "$out/prior-state.tsv" > "$out/seed-extract.log" 2>&1
awk -F '\t' '$1=="PRIOR_ATOM"{print $2}' "$out/seed-extract.log" > "$out/prior-active.tsv"
test -s "$out/prior-active.tsv"
# Same hypothetical rules in both cohorts; prior-qualified premises are
# projected from the actual restored native positive set into pretrained only.
cp "$d/tasks.tsv" "$out/tasks.tsv"
awk -F '\t' -v OFS='\t' '$3!="-" {print "HYP","ANALOGY_" $1;print "RULE","MAP_" $1,"PRED_" $1 "_" $4,$3,"ANALOGY_" $1 } END{print "CHECKPOINT","STA2_PREDICT"}' "$out/tasks.tsv" > "$out/fresh.tsv"
awk -F '\t' -v OFS='\t' 'NR==FNR{seen[$1]=1;next}$3!="-" {if(!($3 in seen))exit 1;if(!emitted[$3]++)print "SEED",$3}' "$out/prior-active.tsv" "$out/tasks.tsv" > "$out/projected.tsv"
cat "$out/projected.tsv" "$out/fresh.tsv" > "$out/pretrained.tsv"
"$ghc" -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$tmp" -o "$tmp/ref" kernel/inhibition/Reference.hs > "$out/qa5-build.log" 2>&1
for cohort in fresh pretrained; do
 "$sbcl" --script kernel/inhibition/measure.lisp "$out/$cohort.tsv" "$out/$cohort-ledger.tsv" "$out/$cohort-events.txt" "$out/$cohort-spec.tsv" > "$out/$cohort.log" 2>&1
 "$tmp/ref" "$out/$cohort.tsv" "$out/$cohort-hs.tsv" "$out/$cohort-hs-events.txt" "$out/$cohort-hs-spec.tsv"
 cmp "$out/$cohort-ledger.tsv" "$out/$cohort-hs.tsv"
 cmp "$out/$cohort-events.txt" "$out/$cohort-hs-events.txt"
 cmp "$out/$cohort-spec.tsv" "$out/$cohort-hs-spec.tsv"
 awk -F '\t' -v OFS='\t' -v c="$cohort" 'NR==FNR{if($1=="STA2_PREDICT"&&$2=="HYPOTHESIS_ONLY")h[$3]=1;next}{t=h["PRED_" $1 "_T"];f=h["PRED_" $1 "_F"];if(t&&f)exit 1;print c,$1,(t?"HYPOTHESIS_TRUE":f?"HYPOTHESIS_FALSE":"ABSTAIN")}' "$out/$cohort-spec.tsv" "$out/tasks.tsv" > "$out/$cohort-predictions.tsv"
done
cat "$out/fresh-predictions.tsv" "$out/pretrained-predictions.tsv" > "$out/predictions.tsv"
(cd "$out";sha256sum tasks.tsv prior-state.tsv prior-active.tsv projected.tsv fresh.tsv pretrained.tsv predictions.tsv > frozen.sha256)
(cd "$out";sha256sum -c frozen.sha256)
# No exact target computation is executed until the hypothesis file is frozen.
"$ghc" -O2 -Wall -hide-all-packages -package base -iruntime/orchestrator/memory -icompiler/pueir/kernel/src -iruntime/orchestrator/shadow -icompiler/pueir/native/circuit -outputdir "$tmp" -main-is Main -o "$tmp/exact" "$d/Exact.hs" > "$out/exact-build.log" 2>&1
"$tmp/exact" "$out/tasks.tsv" > "$out/exact-results.tsv"
awk -F '\t' -v OFS='\t' 'NR==FNR{truth[$1]=$2;next}{if(truth[$2]=="UNESTABLISHED"&&$3!="ABSTAIN")exit 1;print $1,$2,$3,truth[$2],($3=="ABSTAIN"?"ABSTAIN":$3~("_" truth[$2] "$")?"MATCH":"MISMATCH")}' "$out/exact-results.tsv" "$out/predictions.tsv" > "$out/evaluation.tsv"
awk -F '\t' -v OFS='\t' '{n[$1,$5]++}END{for(k in n){split(k,v,SUBSEP);print v[1],v[2],n[k]}}' "$out/evaluation.tsv"|sort > "$out/evaluation-counts.tsv"
sha256sum "$d/restore.lisp" "$d/check.sh" "$d/tasks.tsv" kernel/inhibition/measure.lisp > "$out/qa5-sources.sha256"
sha256sum "$d/Exact.hs" runtime/orchestrator/memory/EpisodicMemoryEngine.hs runtime/orchestrator/shadow/Shadow.hs compiler/pueir/kernel/src/Pueir/ExactAlgebra.hs > "$out/reference-sources.sha256"
qa=$(sha256sum "$out/qa5-sources.sha256"|cut -d' ' -f1);hs=$(sha256sum "$out/reference-sources.sha256"|cut -d' ' -f1)
printf 'SBCL_QA5\t%s\nHASKELL_EXACT\t%s\n' "$qa" "$hs" > "$out/sources.tsv"
awk -F '\t' -v OFS='\t' -v digest="$qa" '$3!="ABSTAIN"{print "SYMBOLIC_TRANSFER","1","BIT",$2,$2 "-input",($3=="HYPOTHESIS_TRUE"?1:0),"EXACT","0",$1 "-v1","SBCL_QA5",digest}' "$out/predictions.tsv" > "$out/candidates.tsv"
awk -F '\t' -v OFS='\t' -v digest="$hs" 'NR==FNR{truth[$1]=$2;next}$3!="ABSTAIN"{if(!(truth[$2]=="TRUE"||truth[$2]=="FALSE"))exit 1;print "SYMBOLIC_TRANSFER","1","BIT",$2,$2 "-input",(truth[$2]=="TRUE"?1:0),"EXACT","0",$1 "-v1","HASKELL_EXACT",digest}' "$out/exact-results.tsv" "$out/predictions.tsv" > "$out/reference.tsv"
(cd compiler/pueir/kernel/go;export GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOCACHE=${GOCACHE:-$tmp/go-cache};mkdir -p "$GOCACHE";"${OMEGA_GO:-go}" build -buildvcs=false -o "$tmp/admit" .)
sha256sum -c "$out/qa5-sources.sha256" > "$out/qa5-source-readback.log"
sha256sum -c "$out/reference-sources.sha256" > "$out/reference-source-readback.log"
printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(sha256sum "$out/sources.tsv"|cut -d' ' -f1)" "$(sha256sum "$out/reference.tsv"|cut -d' ' -f1)" > "$out/policy.tsv"
anchor=$(sha256sum "$out/policy.tsv"|cut -d' ' -f1)
"$tmp/admit" --tensor-admit "$out/policy.tsv" "$anchor" "$out/sources.tsv" "$out/reference.tsv" "$out/candidates.tsv" "$out/admitted"
"$tmp/admit" --tensor-check "$out/policy.tsv" "$anchor" "$out/sources.tsv" "$out/reference.tsv" "$out/admitted/positive.bin" "$out/admitted/counterexamples.bin"
# Only independently read-back matching pretrained claims are persisted; no
# predicted counterexample, mismatch, or unsupported symbol is an admission.
mkdir "$out/persistence"
p="$out/persistence"
awk -F '\t' -v OFS='\t' 'NR==FNR{if($1=="pretrained"&&$5=="MATCH")wanted[$2]=($3=="HYPOTHESIS_TRUE"?1:0);next}$1=="SYMBOLIC_TRANSFER"&&$9=="pretrained-v1"&&($4 in wanted){if(NF!=12||$6!=wanted[$4]||length($12)!=64||$12~/[^0-9a-f]/||seen[$4]++)exit 1;print $4,$6,$12}END{for(k in wanted)if(!seen[k])exit 1}' "$out/evaluation.tsv" "$out/admitted/qualified.tsv"|sort > "$p/admitted.tsv"
test -s "$p/admitted.tsv"
"$sbcl" --core "$t1" --script "$d/restore.lisp" admit "$prior/prediction/complete.tsv" "$out/prior-state.tsv" "$prior/persistence/admitted.tsv" "$p/admitted.tsv" "$p/admitted.core" "$p/before.tsv" "$p/t1-before.tsv" "$p/ledger.tsv" "$p/spec.tsv" > "$out/persist.log" 2>&1
"$sbcl" --core "$p/admitted.core" "$p/after.tsv" "$p/t1-after.tsv" "$p/fresh-queries.tsv" > "$out/restore.log" 2>&1
cmp "$p/before.tsv" "$p/after.tsv"
cmp "$out/prior-t1.tsv" "$p/t1-before.tsv"
cmp "$p/t1-before.tsv" "$p/t1-after.tsv"
awk -F '\t' '{print "FRESH_OBS_" $1 "_" ($2=="1"?"T":"F")}' "$p/admitted.tsv"|sort > "$p/expected-queries.tsv"
cmp "$p/expected-queries.tsv" "$p/fresh-queries.tsv"
# Independent Haskell verifies full canonical admission ledger, not only prediction.
{
 cat "$prior/prediction/complete.tsv"
 awk -F '\t' -v OFS='\t' '{print "SEED","OBS_" $1 "_" ($2=="1"?"T":"F")}' "$prior/persistence/admitted.tsv"
 printf 'CHECKPOINT\tSTA_ADMITTED\n'
 awk -F '\t' -v OFS='\t' '{print "SEED","OBS_" $1 "_" ($2=="1"?"T":"F")}' "$p/admitted.tsv"
 printf 'CHECKPOINT\tSTA2_ADMITTED\n'
} > "$p/complete.tsv"
"$tmp/ref" "$p/complete.tsv" "$p/hs.tsv" "$p/hs-events.txt" "$p/hs-spec.tsv"
cmp "$p/ledger.tsv" "$p/hs.tsv"
cmp "$p/spec.tsv" "$p/hs-spec.tsv"
cat "$out/evaluation-counts.tsv" "$out/admitted/admission.tsv" > "$out/qualification.tsv"
printf 'STA2_T1_RECORDS\t%s\nSTA2_FRESH_QUERIES\t%s\nSTA2_RESTORE_STATE_DRIFT\t0\nSTA2_PRIOR_STATE_MATCH\t1\nSTA2_ADMISSION_REFERENCE_PARITY\t2/2\n' "$(wc -l < "$p/t1-after.tsv")" "$(wc -l < "$p/fresh-queries.tsv")" >> "$out/qualification.tsv"
cat "$out/qualification.tsv"
