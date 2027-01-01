#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
set -eu
export LC_ALL=C
[ "$#" = 3 ] || { echo 'usage: repeat.sh BUILT_RESIDENT QUALIFIED_VASM_OUTPUT NEW_OUT' >&2;exit 2; }
resident=$(realpath "$1")
src=$(CDPATH='' cd -- "$2" && pwd)
out=$(realpath -m "$3");mkdir "$out"
(cd "$src";sha256sum -c replay.sha256) >"$out/source-check.log"
printf 'reps\tcompleted_calls\tstage\tbatch\telapsed_ns\tpeak_process_rss_kib\n' >"$out/repeat.tsv"
printf 'reps_per_batch\tbatches\ttimed_successful_calls\timage\tauthority\n' >"$out/status.tsv"
for n in 256 512 1024 4096 16384;do
 taskset -c "${CPU:-4}" "$src/c/measure" "$out/$n.rss" "$resident" bench "$src/images/poly01.elf" "$n" >"$out/$n.timing"
 rss=$(cut -f2 "$out/$n.rss")
 awk -v n="$n" -v rss="$rss" 'BEGIN{OFS="\t"}{print n,$3,$1,$2,$4,rss}' "$out/$n.timing" >>"$out/repeat.tsv"
 awk -v n="$n" '$1=="resident"{if($3!=n)exit 1;count++}END{if(count!=5)exit 1}' "$out/$n.timing"
 printf '%s\t5\t%s\tpoly01\tUNADMITTED\n' "$n" "$((n*5))" >>"$out/status.tsv"
done
(cd "$src";sha256sum -c replay.sha256) >"$out/source-after.log"
taskset -c "${CPU:-4}" sh -c 'grep Cpus_allowed_list /proc/self/status;grep "model name" /proc/cpuinfo|head -1' >"$out/cpu.txt"
(cd "$out";sha256sum status.tsv) >"$out/replay.sha256"
