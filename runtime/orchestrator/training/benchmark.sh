#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Sourced by check.sh after the complete regression; timed native processes
# use the existing Linux wait4/monotonic-clock measurement utility.
case "${TRAINING_BENCHMARK_REPS:-0}" in
  0) return 0;;
  [1-9]|[1-9][0-9]|100) reps=$TRAINING_BENCHMARK_REPS;;
  *) echo "TRAINING_BENCHMARK_REPS must be 0..100" >&2; exit 2;;
esac
"${CC:-cc}" -std=c99 -O2 -Wall -Wextra -Werror -pedantic runtime/orchestrator/frontend/benchmark/measure.c -o "$work/measure"
{
  printf 'baseline_revision\t'; git rev-parse HEAD
  printf 'source_manifest_sha256\t%s\n' "$source"
  printf 'cpu\t'; grep -m1 'model name' /proc/cpuinfo | cut -d: -f2- | sed 's/^ *//'
  printf 'affinity\t'; grep '^Cpus_allowed_list:' /proc/self/status | cut -f2
  printf 'memtotal\t'; grep '^MemTotal:' /proc/meminfo | awk '{print $2" "$3}'
  printf 'kernel\t'; uname -srm
  printf 'cc\t'; "${CC:-cc}" --version | head -n1
  printf 'ghc\t'; "$ghc_bin" --numeric-version
  printf 'sbcl\t'; "$sbcl_bin" --version
  printf 'go\t'; "$go_bin" version
  printf 'ghc_flags\t-O2 -Wall -Werror -hide-all-packages -package base\n'
  printf 'go_flags\t-buildvcs=false; offline standard library\n'
  printf 'warmup\tcompleted qualification gate; fresh process each sample; warm OS cache\nrepetitions\t%s\n' "$reps"
} > "$out/benchmark-platform.tsv"
printf 'metric\tsample\telapsed_ns\tpeak_child_rss_kib\tunits\n' > "$out/benchmark-samples.tsv"
count=$(wc -l < "$out/haskell.tsv")
measure() {
    metric=$1; units=$2; expected_file=$3; shift 3
    "$work/measure" "$work/timing.tsv" "$@" > "$work/benchmark-stdout"
    cmp "$expected_file" "$work/benchmark-stdout"
    printf '%s\t%s\t%s\t%s\n' "$metric" "$rep" "$(cat "$work/timing.tsv")" "$units" >> "$out/benchmark-samples.tsv"
}
rep=1
while [ "$rep" -le "$reps" ]; do
    measure haskell_generate "$count" "$out/haskell.tsv" "$work/generate" generate "$out/plan.tsv"
    measure lisp_generate "$count" "$out/lisp.tsv" "$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/generate.lisp" --end-toplevel-options generate "$out/plan.tsv"
    measure go_admission "$count" "$out/clean/admission.tsv" "$work/admit" --training-admit "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/haskell.tsv" "$out/candidates.tsv" "$work/bench-admission-$rep"
    cmp "$out/clean/positive.bin" "$work/bench-admission-$rep/positive.bin"
    cmp "$out/clean/counterexamples.bin" "$work/bench-admission-$rep/counterexamples.bin"
    measure haskell_induce 3 "$out/induced-haskell.tsv" "$work/generate" induce "$out/train.tsv"
    measure lisp_induce 3 "$out/induced-lisp.tsv" "$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/generate.lisp" --end-toplevel-options induce "$out/train.tsv"
    measure haskell_predict 765 "$out/heldout-haskell.tsv" "$work/generate" learn "$out/train.tsv"
    measure lisp_predict 765 "$out/heldout-lisp.tsv" "$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/generate.lisp" --end-toplevel-options learn "$out/train.tsv"
    measure haskell_truth_table 765 "$out/heldout-reference-haskell.tsv" "$work/generate" generate "$out/heldout-plan.tsv"
    measure lisp_truth_table 765 "$out/heldout-reference-lisp.tsv" "$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/generate.lisp" --end-toplevel-options generate "$out/heldout-plan.tsv"
    rep=$((rep+1))
done
# Samples grouped by metric, then ordered by measured elapsed time.
{
printf 'metric\tn\tunits_per_batch\tmedian_ms\tp95_ms\tunits_per_second_at_median\tmax_peak_rss_kib\n'
tail -n+2 "$out/benchmark-samples.tsv" | sort -t "$(printf '\t')" -k1,1 -k3,3n | awk -F '\t' '
function emit(   m,p){if(n==0)return;m=(n%2?times[(n+1)/2]:(times[n/2]+times[n/2+1])/2);p=times[int((95*n+99)/100)];printf "%s\t%d\t%d\t%.6f\t%.6f\t%.3f\t%d\n",name,n,units,m/1e6,p/1e6,units*1e9/m,rss;delete times;n=0;rss=0}
$1!=name{emit();name=$1;units=$5}
{times[++n]=$3;if($4>rss)rss=$4}
END{emit()}'
} > "$out/benchmark-summary.tsv"
