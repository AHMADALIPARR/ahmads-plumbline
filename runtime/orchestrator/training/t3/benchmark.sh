#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Whole-process cold timings are collected by check.sh; warm signatures and
# in-memory Go relationship admission use the identical qualified workload.
case "${T3_BENCH_REPS:-0}" in
0) return 0;;
[1-9]|[1-9][0-9]) reps=$T3_BENCH_REPS;;
*) echo 'T3_BENCH_REPS must be 0..99' >&2;exit 2;;
esac
printf 'metric\tsample\telapsed_ns\tpeak_process_rss_kib\tunits\n' > "$out/warm-timings.tsv"
warm() {
 metric=$1;expected=$2;shift 2
 "$work/measure" "$work/warm-process.tsv" "$@" > "$work/warm-output" 2> "$work/warm-times"
 : > "$work/warm-expected";i=0
 while [ "$i" -lt "$reps" ];do cat "$expected" >> "$work/warm-expected";i=$((i+1));done
 cmp "$work/warm-expected" "$work/warm-output"
 test "$(wc -l < "$work/warm-times")" -eq "$reps"
 rss=$(cut -f2 "$work/warm-process.tsv")
 awk -v m="$metric" -v rss="$rss" '/^[0-9]+$/&&$1>0{printf "%s\t%d\t%s\t%s\t65536\n",m,NR,$1,rss;next}{exit 1}' "$work/warm-times" >> "$out/warm-timings.tsv"
}
warm haskell-signatures "$out/pred-hs.tsv" "$work/signatures" repeat "$reps" predict "$t1/full.tsv" "$out/ids.tsv"
warm sbcl-restored-signatures "$out/pred-cl.tsv" "$sbcl_bin" --core "$t1/learned.core" --noinform --non-interactive --load "$here/signatures.lisp" --end-toplevel-options repeat "$reps" predict "$out/ids.tsv"
d="$out/shards/part-001"
(
 cd "$go_path";export GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off
 export T3_BENCH_DIR="$d" T3_BENCH_ANCHOR="$(sha256sum "$d/policy.tsv"|cut -d' ' -f1)"
 "$go_bin" test -run '^$' -bench '^BenchmarkT3OperatorAdmission' -benchtime=3x -count="$reps" -benchmem
) > "$out/go-warm.log"
test "$(grep -c '^BenchmarkT3OperatorAdmission' "$out/go-warm.log")" -eq "$reps"
awk '/^BenchmarkT3OperatorAdmission/{printf "go-admission\t%d\t%s\tNA\t8192\n",++i,$3}' "$out/go-warm.log" >> "$out/warm-timings.tsv"
{
 printf 'baseline_revision\t';git rev-parse HEAD
 printf 'cpu\t';grep -m1 'model name' /proc/cpuinfo|cut -d: -f2-|sed 's/^ *//'
 printf 'affinity\t';grep '^Cpus_allowed_list:' /proc/self/status|cut -f2
 printf 'kernel\t';uname -srm
 printf 'ghc\t';"$ghc_bin" --numeric-version
 printf 'sbcl\t';"$sbcl_bin" --version
 printf 'go\t';"$go_bin" version
 printf 'repetitions\t%s\n' "$reps"
} > "$out/benchmark-platform.tsv"
