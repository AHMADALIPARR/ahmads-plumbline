#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off
[ "$#" -eq 2 ] || { echo 'usage: benchmark.sh QUALIFIED_PRIOR ROBUSTNESS_OUTPUT' >&2; exit 2; }
prior=$(realpath "$1"); out=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd);cd "$root"
d=runtime/orchestrator/training/objective-selection/evaluation
sha256sum -c "$d/baseline.sha256" >/dev/null
export ROBUST_ROOT="$root" ROBUST_GENERATOR="$d/generate.pl" ROBUST_DERIVE="$d/derive.pl"
export ROBUST_CA="$out/ca" ROBUST_PUEIR="$out/pueir"
export SBCL="${SBCL:-sbcl}"
mkdir "$out/benchmark"
printf 'seed\tlane\trepetition\tmeasurement\tns\n' > "$out/benchmark/timing.tsv"
# Sequential repetition, choose seeds before inspecting outcomes.
for seed in 1 16 32;do
 export ROBUST_SEED="$seed";s=$(printf '%02d' "$seed");dst="$out/benchmark/seed-$s"
 sh "$out/seed-runner.sh" "$prior" "$dst" > "$dst.log" 2>&1
 cmp "$dst/canonical.sha256" "$out/first-$s/canonical.sha256"
 for lane in uniform fixed knowledge;do
  awk -F '\t' -v s="$seed" -v l="$lane" 'BEGIN{OFS="\t"}$1==l"_selection_ingestion_save_ns"{print s,l,0,"cold_selection_ingestion_save",$2}$1==l"_restore_query_ns"{print s,l,0,"cold_restore_query",$2}' "$dst/timing.tsv" >> "$out/benchmark/timing.tsv"
  mkdir "$dst/$lane/warm"
  "$SBCL" --script "$d/warm.lisp" "$dst/prior/recalled.tsv" "$dst/$lane/selection/selected.tsv" "$dst/holdout.tsv" "$dst/$lane/warm" > "$dst/$lane/warm.tsv" 2> "$dst/$lane/warm.log"
  for f in "$dst/$lane/warm/"*.tsv;do cmp "$f" "$dst/$lane/restore/predictions.tsv";done
  test "$(wc -l < "$dst/$lane/warm.tsv")" -eq 5
  awk -F '\t' -v s="$seed" -v l="$lane" 'BEGIN{OFS="\t"}{if($1!=NR-1||$2<=0)exit 1;print s,l,$1,"warm_resident_128_query_batches",$2}' "$dst/$lane/warm.tsv" >> "$out/benchmark/timing.tsv"
  rm "$dst/$lane/world.core"
 done
done
