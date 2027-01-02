#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off
[ "$#" -eq 2 ] || { echo 'usage: replay.sh QUALIFIED_OBJECTIVE_ARCHIVE_DIRECTORY NEW_OUTPUT' >&2; exit 2; }
prior=$(realpath "$1"); mkdir "$2";out=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd);cd "$root"
d=runtime/orchestrator/training/objective-selection/adaptive;base=runtime/orchestrator/training/objective-selection;mem=runtime/orchestrator/memory;t1=runtime/orchestrator/training/t1;g=compiler/pueir/kernel/go
go=${GO:-go};ghc=${GHC:-ghc};sbcl=${SBCL:-sbcl};h(){ sha256sum "$1"|cut -d' ' -f1; };now(){ date +%s%N; }
# The prior public canonical manifest binds all selected observations and QA5
# output; the archived core has its own separately retained digest.
manifest="$root/$base/canonical.sha256";test "$(h "$prior/selection/selected.tsv")" = "$(awk '$2=="selection/selected.tsv"{print $1}' "$manifest")"
test "$(h "$prior/restored/qa5.tsv")" = "$(awk '$2=="restored/qa5.tsv"{print $1}' "$manifest")"
(cd "$prior"; sha256sum -c core.sha256);mkdir "$out/prior"; "$sbcl" --noinform --core "$prior/world.core" "$out/prior"
cmp "$prior/selection/selected.tsv" "$out/prior/recalled.tsv";cmp "$prior/restored/qa5.tsv" "$out/prior/qa5.tsv";test "$(wc -l < "$out/prior/recalled.tsv")" -eq 34
mkdir "$out/build"; "$ghc" -O2 -Wall -Werror -hide-all-packages -package base -i"$mem" -outputdir "$out/build" -o "$out/ca" "$t1/Acquire.hs"
# Identical frozen plans for all lanes; 48 groups of eight candidates, including
# a replay of one prior observation per group. Last candidate is withheld
# from verified execution so eligibility is not identical to enumeration.
awk -F '\t' 'BEGIN{OFS="\t"}{r[NR]=$2;s[NR]=$3}END{for(ep=0;ep<48;ep++)for(i=0;i<8;i++){j=(ep+i*3)%NR+1;if(i==0){rule=r[j];seed=s[j]}else{rule=(i==1?(ep*29)%256:r[j]);x=32768+ep*8+i;seed="";for(k=0;k<16;k++){seed=(x%2) seed;x=int(x/2)}}print ep,rule,seed,10000+(ep*7+i*13)%5*10000,(ep+i)%100}}' "$out/prior/recalled.tsv" > "$out/objective-plan.tsv"
awk -F '\t' 'BEGIN{OFS="\t"}NR%8!=0{print $2,$3,1}' "$out/objective-plan.tsv" > "$out/ca-plan.tsv"
# Freeze label-free held-out inputs before any lane starts; distinct from all
# previous and candidate inputs (high two bits 11 versus 10/00).
cut -f2 "$out/objective-plan.tsv"|sort -nu|awk 'BEGIN{OFS="\t"}{r=$1;for(i=0;i<2;i++){x=49152+2*r+i;s="";for(k=0;k<16;k++){s=(x%2) s;x=int(x/2)};print r,s}}' > "$out/holdout.tsv"
prep=$(now); "$out/ca" generate "$out/ca-plan.tsv" > "$out/reference.tsv"; "$sbcl" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$t1/acquire.lisp" --end-toplevel-options generate "$out/ca-plan.tsv" > "$out/native.tsv";cmp "$out/reference.tsv" "$out/native.tsv"
sha256sum "$d/lane.lisp" "$d/evaluate.awk" "$d/replay.sh" "$g/objective_operator.go" "$g/objective_operator_cli.go" "$mem/EpisodicMemoryEngine.hs" "$mem/episodic-memory-engine.lisp" > "$out/sources.sha256";(cd "$out";sha256sum objective-plan.tsv holdout.tsv prior/recalled.tsv prior/qa5.tsv ca-plan.tsv) >> "$out/sources.sha256"
source=$(h "$out/sources.sha256");ref=$(h "$out/reference.tsv");license=OPAQUE_INTERNAL_RESEARCH;printf 'TRAINING_POLICY_V1\t%s\t%s\t%s\n' "$source" "$ref" "$license" > "$out/policy.tsv";anchor=$(h "$out/policy.tsv")
awk -v h="$source" -v l="$license" '{printf "%s\t%s\t%s\tNATIVE_CANDIDATE\n",h,l,$0}' "$out/native.tsv" > "$out/candidates.tsv"
awk -F '\t' -v h="$source" -v l="$license" 'NR==1{printf "%s\t%s\t%s\t%s\t%s%s\tSYNTHETIC_CONTROL\n",h,l,$1,$2,(substr($3,1,1)=="0"?"1":"0"),substr($3,2)}' "$out/native.tsv" >> "$out/candidates.tsv"
(cd "$g"; "$go" build -o "$out/pueir" .)
"$out/pueir" --training-admit "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/reference.tsv" "$out/candidates.tsv" "$out/admitted" > "$out/admit.log"
"$out/pueir" --training-check "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/reference.tsv" "$out/admitted/positive.bin" "$out/admitted/counterexamples.bin" > "$out/readback.tsv"
"$out/pueir" --training-export "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/reference.tsv" "$out/admitted/positive.bin" "$out/admitted/counterexamples.bin" > "$out/export.tsv"
awk -F '\t' 'BEGIN{OFS="\t"}$8=="REFERENCE_EQUAL"{print $5,$4,$6,$11}' "$out/export.tsv" > "$out/qualified.tsv"
printf 'shared_native_prequalification_ns\t%s\n' "$(( $(now)-prep ))" > "$out/timing.tsv"
for lane in uniform fixed knowledge;do
 start=$(now);mkdir "$out/$lane" "$out/$lane/restore"
 if [ "$lane" = fixed ];then
   "$out/pueir" --objective-select "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/reference.tsv" "$out/admitted/positive.bin" "$out/admitted/counterexamples.bin" "$out/objective-plan.tsv" "$(h "$out/objective-plan.tsv")" "$out/$lane/selection" > "$out/$lane/summary.tsv"
 else mkdir "$out/$lane/selection";fi
 "$sbcl" --script "$d/lane.lisp" "$lane" "$out/prior/recalled.tsv" "$out/objective-plan.tsv" "$out/qualified.tsv" "$out/$lane/selection/selected.tsv" "$out/$lane/selection/ledger.tsv" "$out/holdout.tsv" "$out/$lane" "$out/$lane/world.core" > "$out/$lane/save.log" 2>&1
 printf '%s_selection_ingestion_save_ns\t%s\n' "$lane" "$(( $(now)-start ))" >> "$out/timing.tsv"
 (cd "$out/$lane";sha256sum world.core > core.sha256;sha256sum -c core.sha256)
 "$sbcl" --noinform --core "$out/$lane/world.core" "$out/$lane/restore" > "$out/$lane/restore.log" 2>&1
 cmp "$out/$lane/predictions.tsv" "$out/$lane/restore/predictions.tsv";cmp "$out/$lane/qa5.tsv" "$out/$lane/restore/qa5.tsv"
 awk -v lane="$lane" -f "$d/evaluate.awk" "$out/prior/recalled.tsv" "$out/objective-plan.tsv" "$out/qualified.tsv" "$out/$lane/selection/selected.tsv" "$out/$lane/selection/ledger.tsv" > "$out/$lane/metrics.tsv"
done
# Expected hold-out results are generated only after all three prediction
# streams are frozen and restored byte-for-byte.
awk -F '\t' 'BEGIN{OFS="\t"}{print $1,$2,1}' "$out/holdout.tsv" > "$out/holdout-plan.tsv"
"$out/ca" generate "$out/holdout-plan.tsv" > "$out/holdout-ref.tsv"; "$sbcl" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$t1/acquire.lisp" --end-toplevel-options generate "$out/holdout-plan.tsv" > "$out/holdout-native.tsv"; cmp "$out/holdout-ref.tsv" "$out/holdout-native.tsv"
printf 'lane\tselected\tnew\tredundant_prior\tabstained\tbudget_spent\trefill\tfinal_budget\tvalid_decisions\tcorrect_cells\twrong_cells\tabstained_cells\n' > "$out/metrics.tsv"
for lane in uniform fixed knowledge;do
 paste "$out/holdout-ref.tsv" "$out/$lane/restore/predictions.tsv" | awk -F '\t' 'BEGIN{OFS="\t"}$1!=$4||$2!=$5||length($3)!=length($6){exit 1}{for(i=1;i<=length($3);i++){b=substr($6,i,1);if(b=="?")a++;else if(b==substr($3,i,1))c++;else w++}}END{print c+0,w+0,a+0}' > "$out/$lane/holdout-metrics.tsv"
 paste "$out/$lane/metrics.tsv" "$out/$lane/holdout-metrics.tsv" >> "$out/metrics.tsv"
done
# Prove no hold-out input was present in the prior or candidate plans.
awk -F '\t' 'FILENAME==ARGV[1]{seen[$2 FS $3]=1;next}FILENAME==ARGV[2]{seen[$2 FS $3]=1;next}{if($1 FS $2 in seen)exit 1}' "$out/prior/recalled.tsv" "$out/objective-plan.tsv" "$out/holdout.tsv"
(cd "$out";sha256sum objective-plan.tsv holdout.tsv prior/recalled.tsv prior/qa5.tsv reference.tsv native.tsv policy.tsv admitted/positive.bin admitted/counterexamples.bin readback.tsv qualified.tsv uniform/selection/ledger.tsv uniform/selection/selected.tsv uniform/restore/predictions.tsv uniform/restore/qa5.tsv fixed/selection/ledger.tsv fixed/selection/selected.tsv fixed/restore/predictions.tsv fixed/restore/qa5.tsv knowledge/selection/ledger.tsv knowledge/selection/selected.tsv knowledge/restore/predictions.tsv knowledge/restore/qa5.tsv holdout-ref.tsv metrics.tsv > canonical.sha256)
cat "$out/metrics.tsv"
