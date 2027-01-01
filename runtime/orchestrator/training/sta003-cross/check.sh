#!/bin/sh
set -eu
[ "$#" -eq 1 ] || exit 2
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
d="$root/runtime/orchestrator/training/sta003-cross"
sh "$d/prepare.sh" "$1"
out=$(realpath "$1"); cd "$out/bench"
sh run-split.sh train
sort -t "$(printf '\t')" -k1,1 -k4,4n -k2,2 -k3,3 train/medians.tsv | awk -F '\t' -v OFS='\t' 'NR==FNR{feature[$1]=$3;next}!seen[$1]++{print $1,feature[$1],$2 "-" $3}' features.tsv - > train-labels.tsv
sh fitness-admit.sh
export EPISODIC_LISP="$root/runtime/orchestrator/memory/episodic-memory-engine.lisp"
"${SBCL:-sbcl}" --script backend-fit.lisp fitness-admission/admitted-labels.tsv holdout-features.tsv predicted-lisp.tsv backend-fitness.core
"${SBCL:-sbcl}" --core backend-fitness.core holdout-features.tsv restored-predictions.tsv > restore.log 2>&1
cmp restored-predictions.tsv predicted-lisp.tsv
./backend-fit fitness-admission/admitted-labels.tsv holdout-features.tsv > predicted-hs.tsv
cut -f1-3 predicted-hs.tsv | cmp - predicted-lisp.tsv
sha256sum train-labels.tsv holdout-features.tsv predicted-lisp.tsv BackendFit.hs backend-fit.lisp workloads.tsv > frozen.sha256
sh run-split.sh holdout
sha256sum -c frozen.sha256
awk -F '\t' -v OFS='\t' 'NR==FNR{m=$2 "-" $3;k=$1 FS m;cost[k]=$4;if(!($1 in best)||$4<best[$1]){best[$1]=$4;winner[$1]=m};next}{chosen=$3;total=cost[$1 FS chosen]+$4;print $1,chosen,winner[$1],cost[$1 FS chosen],$4,total,best[$1],(total/best[$1])-1}' holdout/medians.tsv predicted-hs.tsv > regret.tsv
test "$(wc -l < train/timings.tsv)" -eq 150
test "$(wc -l < holdout/timings.tsv)" -eq 120
cat regret.tsv
