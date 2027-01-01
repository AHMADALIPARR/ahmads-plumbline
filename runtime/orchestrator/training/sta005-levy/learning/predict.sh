#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 4 ] || { echo "usage: predict.sh PLUMBLINE_REPO T1_CORE STA002_PERSISTENCE NEW_OUTPUT" >&2; exit 2; }
d=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo=$(realpath "$1");t1=$(realpath "$2");prior=$(realpath "$3");mkdir "$4";out=$(realpath "$4")
cd "$repo"
tmp=$(mktemp -d);trap 'rm -rf "$tmp"' EXIT
ghc=${GHC:-ghc};sbcl=${SBCL:-sbcl}
sha=$(awk -F '\t' '$1=="SBCL_CORE_SHA256"{print $2}' evidence/training/t1/qualification.tsv)
printf '%s  %s\n' "$sha" "$t1"|sha256sum -c -
sha=$(awk -F '\t' '$1=="STA2_STATE_SHA256"{print $2}' evidence/training/sta002/restoration.tsv)
printf '%s  %s\n' "$sha" "$prior/before.tsv"|sha256sum -c -
"$sbcl" --core "$prior/admitted.core" "$out/prior-state.tsv" "$out/prior-t1.tsv" "$out/prior-fresh-queries.tsv" > "$out/prior-restore.log" 2>&1
cmp "$prior/before.tsv" "$out/prior-state.tsv"
cmp "$prior/t1-before.tsv" "$out/prior-t1.tsv"
cmp "$prior/fresh-queries.tsv" "$out/prior-fresh-queries.tsv"
"$sbcl" --core "$t1" --script "$d/restore.lisp" seeds "$out/prior-state.tsv" > "$out/seed-extract.log" 2>&1
awk -F '\t' '$1=="PRIOR_ATOM"{print $2}' "$out/seed-extract.log" > "$out/prior-active.tsv"
test -s "$out/prior-active.tsv"
cp "$d/tasks.tsv" "$out/tasks.tsv"
awk -F '\t' -v OFS='\t' '$3!="-" {print "HYP","ANALOGY_" $1;print "RULE","MAP_" $1,"PRED_" $1 "_" $4,$3,"ANALOGY_" $1 } END{print "CHECKPOINT","LEVY_PREDICT"}' "$out/tasks.tsv" > "$out/fresh.tsv"
awk -F '\t' -v OFS='\t' 'NR==FNR{seen[$1]=1;next}$3!="-" {if(!($3 in seen))exit 1;if(!emitted[$3]++)print "SEED",$3}' "$out/prior-active.tsv" "$out/tasks.tsv" > "$out/projected.tsv"
cat "$out/projected.tsv" "$out/fresh.tsv" > "$out/pretrained.tsv"
"$ghc" -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$tmp" -o "$tmp/ref" kernel/inhibition/Reference.hs > "$out/qa5-build.log" 2>&1
for cohort in fresh pretrained; do
 "$sbcl" --script kernel/inhibition/measure.lisp "$out/$cohort.tsv" "$out/$cohort-ledger.tsv" "$out/$cohort-events.txt" "$out/$cohort-spec.tsv" > "$out/$cohort.log" 2>&1
 "$tmp/ref" "$out/$cohort.tsv" "$out/$cohort-hs.tsv" "$out/$cohort-hs-events.txt" "$out/$cohort-hs-spec.tsv"
 cmp "$out/$cohort-ledger.tsv" "$out/$cohort-hs.tsv"
 cmp "$out/$cohort-events.txt" "$out/$cohort-hs-events.txt"
 cmp "$out/$cohort-spec.tsv" "$out/$cohort-hs-spec.tsv"
 awk -F '\t' -v OFS='\t' -v c="$cohort" 'NR==FNR{if($1=="LEVY_PREDICT"&&$2=="HYPOTHESIS_ONLY")h[$3]=1;next}{t=h["PRED_" $1 "_T"];f=h["PRED_" $1 "_F"];if(t&&f)exit 1;print c,$1,(t?"HYPOTHESIS_TRUE":f?"HYPOTHESIS_FALSE":"ABSTAIN")}' "$out/$cohort-spec.tsv" "$out/tasks.tsv" > "$out/$cohort-predictions.tsv"
done
cat "$out/fresh-predictions.tsv" "$out/pretrained-predictions.tsv" > "$out/predictions.tsv"
(cd "$out";sha256sum tasks.tsv prior-state.tsv prior-active.tsv projected.tsv fresh.tsv pretrained.tsv predictions.tsv > frozen.sha256)
cat "$out/predictions.tsv"
