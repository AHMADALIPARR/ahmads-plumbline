#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Sourced after qualification; same measured-process boundary as T0.
case "${T1_BENCH_REPS:-0}" in
0) return 0;;
[1-9]|[1-9][0-9]|100) reps=$T1_BENCH_REPS;;
*) echo 'T1_BENCH_REPS must be 0..100' >&2; exit 2;;
esac
"${CC:-cc}" -std=c99 -O2 -Wall -Wextra -Werror -pedantic runtime/orchestrator/frontend/benchmark/measure.c -o "$work/measure"
{
 printf 'baseline_revision\t';git rev-parse HEAD
 printf 'source_manifest_sha256\t%s\n' "$source"
 printf 'cpu\t';grep -m1 'model name' /proc/cpuinfo|cut -d: -f2-|sed 's/^ *//'
 printf 'affinity\t';grep '^Cpus_allowed_list:' /proc/self/status|cut -f2
 printf 'memtotal\t';grep '^MemTotal:' /proc/meminfo|awk '{print $2" "$3}'
 printf 'kernel\t';uname -srm
 printf 'cc\t';"${CC:-cc}" --version|head -1
 printf 'ghc\t';"$ghc_bin" --numeric-version
 printf 'sbcl\t';"$sbcl_bin" --version
 printf 'go\t';"$go_bin" version
 printf 'ghc_flags\t-O2 -Wall -Werror -hide-all-packages -package base\n'
 printf 'go_flags\t-buildvcs=false; offline standard library\n'
 printf 'cold_definition\tfresh process; warm OS cache; same as T0\nwarm_definition\tloaded process; independent workload per iteration\nrepetitions\t%s\n' "$reps"
} > "$out/benchmark-platform.tsv"
printf 'metric\tsample\telapsed_ns\tpeak_child_rss_kib\tunits\n' > "$out/cold-samples.tsv"
: > "$work/empty"
measure() {
 metric=$1; units=$2; expected=$3; shift 3
 "$work/measure" "$work/timing.tsv" "$@" > "$work/bench-stdout"
 cmp "$expected" "$work/bench-stdout"
 printf '%s\t%s\t%s\t%s\n' "$metric" "$rep" "$(cat "$work/timing.tsv")" "$units" >> "$out/cold-samples.tsv"
}
rep=1
while [ "$rep" -le "$reps" ]; do
 measure haskell_startup 1 "$work/empty" "$work/acquire" startup
 measure lisp_startup 1 "$work/empty" "$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/acquire.lisp" --end-toplevel-options startup
 measure haskell_generate 768 "$out/train-reference.tsv" "$work/acquire" generate "$out/train-plan.tsv"
 measure lisp_generate 768 "$out/train-candidate.tsv" "$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/acquire.lisp" --end-toplevel-options generate "$out/train-plan.tsv"
 measure go_admission 768 "$out/clean/admission.tsv" "$work/go-admit" --training-admit "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/train-reference.tsv" "$out/candidate.tsv" "$work/bench-go-$rep"
 cmp "$out/clean/positive.bin" "$work/bench-go-$rep/positive.bin"
 cmp "$out/clean/counterexamples.bin" "$work/bench-go-$rep/counterexamples.bin"
 measure haskell_induce 256 "$out/induced-hs.tsv" "$work/acquire" induce "$out/full.tsv"
 measure lisp_induce 256 "$out/induced-cl.tsv" "$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/acquire.lisp" --end-toplevel-options induce "$out/full.tsv"
 measure haskell_predict 6144 "$out/predict-hs.tsv" "$work/acquire" predict "$out/full.tsv" "$out/query-plan.tsv"
 measure lisp_predict 6144 "$out/predict-cl.tsv" "$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/acquire.lisp" --end-toplevel-options predict "$out/full.tsv" "$out/query-plan.tsv"
 measure haskell_truth_table 6144 "$out/holdout-reference-hs.tsv" "$work/acquire" generate "$out/holdout-plan.tsv"
 measure lisp_truth_table 6144 "$out/holdout-reference-cl.tsv" "$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/acquire.lisp" --end-toplevel-options generate "$out/holdout-plan.tsv"
 rep=$((rep+1))
done
printf 'metric\tsample\telapsed_ns\tpeak_process_rss_kib\tunits\n' > "$out/warm-samples.tsv"
warm() {
 metric=$1; units=$2; expected=$3; shift 3
 "$work/measure" "$work/process.tsv" "$@" > "$work/warm-stdout" 2> "$work/warm-time"
 : > "$work/warm-expected"; i=0
 while [ "$i" -lt "$reps" ]; do cat "$expected" >> "$work/warm-expected";i=$((i+1));done
 cmp "$work/warm-expected" "$work/warm-stdout"
 test "$(wc -l < "$work/warm-time")" -eq "$reps"
 rss=$(cut -f2 "$work/process.tsv")
 awk -v m="$metric" -v rss="$rss" -v units="$units" '/^[0-9]+$/&&$1>0{printf "%s\t%d\t%s\t%s\t%s\n",m,NR,$1,rss,units;next}{exit 1}' "$work/warm-time" >> "$out/warm-samples.tsv"
}
for mode in generate induce predict; do
 case "$mode" in
 generate) units=768; expected="$out/train-reference.tsv"; set -- generate "$out/train-plan.tsv";;
 induce) units=256; expected="$out/induced-hs.tsv"; set -- induce "$out/full.tsv";;
 predict) units=6144; expected="$out/predict-hs.tsv"; set -- predict "$out/full.tsv" "$out/query-plan.tsv";;
 esac
 warm "haskell_$mode" "$units" "$expected" "$work/acquire" repeat "$reps" "$@"
 warm "lisp_$mode" "$units" "$expected" "$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/acquire.lisp" --end-toplevel-options repeat "$reps" "$@"
done
# Same in-memory admission and marshal functions, with exact stream comparison
# outside each timed iteration. Benchmark package startup not included.
(
 cd "$go_path"
 export T1_BENCH_DIR="$out" T1_BENCH_POLICY_SHA256="$anchor" GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off
 "$go_bin" test -run '^$' -bench '^BenchmarkT1' -benchtime=5x -count="$reps" -benchmem
) > "$out/go-warm.log"
test "$(grep -c '^BenchmarkT1Admission' "$out/go-warm.log")" -eq "$reps"
test "$(grep -c '^BenchmarkT1Serialization' "$out/go-warm.log")" -eq "$reps"
# Standard Go benchmark averages 5 complete validated iterations per row.
awk '/^BenchmarkT1/ {m=($1~/Admission/?"go_admission":"go_serialization");n[m]++;printf "%s\t%d\t%s\tNA\t768\n",m,n[m],$3}' "$out/go-warm.log" >> "$out/warm-samples.tsv"
summarize() {
 printf 'metric\tn\tunits_per_batch\tmedian_ms\tp95_ms\tunits_per_second_at_median\tmax_peak_rss_kib\n'
 tail -n+2 "$1" | sort -t "$(printf '\t')" -k1,1 -k3,3n | awk -F '\t' '
 function emit(   m,p){if(n==0)return;m=(n%2?times[(n+1)/2]:(times[n/2]+times[n/2+1])/2);p=times[int((95*n+99)/100)];
 printf "%s\t%d\t%d\t%.6f\t%.6f\t%.3f\t%s\n",name,n,units,m/1e6,p/1e6,units*1e9/m,rss;delete times;n=0;rss=0}
 $1!=name{emit();name=$1;units=$5}
 {times[++n]=$3;if($4=="NA")rss="NA";else if($4>rss)rss=$4}
 END{emit()}'
}
summarize "$out/cold-samples.tsv" > "$out/cold-summary.tsv"
summarize "$out/warm-samples.tsv" > "$out/warm-summary.tsv"
