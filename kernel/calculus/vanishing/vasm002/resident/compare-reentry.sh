#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
set -eu
export LC_ALL=C
[ "$#" = 5 ] || { echo 'usage: compare-reentry.sh ORIGINAL_VANISH_LISP V2_BUILD QUALIFIED_VASM_OUTPUT QUALIFIED_SCALE_OUTPUT NEW_OUT' >&2;exit 2; }
here=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
u=$(CDPATH='' cd -- "$1" && pwd);b=$(CDPATH='' cd -- "$2" && pwd)
src=$(CDPATH='' cd -- "$3" && pwd);scale=$(CDPATH='' cd -- "$4" && pwd)
out=$(realpath -m "$5");mkdir "$out"
cc=${CC:-cc}
"$cc" -std=gnu11 -O2 -Wall -Wextra -Werror -Dmain=vasm_original_main -I "$u/math" -I "$u/elf/abi" -c "$u/vm/vanish-vm.c" -o "$out/original.o"
"$cc" -std=gnu11 -O2 -Wall -Wextra -Werror -I "$u/math" -I "$u/elf/abi" "$here/reentry.c" "$out/original.o" "$b/poly-resident.c" "$u/elf/abi/elfio.c" "$u/elf/abi/verify.c" "$u/elf/abi/sha256.c" -o "$out/reentry"
printf 'modules\tstage\ttrial\trepetitions\telapsed_ns\tpeak_rss_kib\n' >"$out/paired.tsv"
for n in 1 16 64 128;do
 reps=10;[ "$n" != 128 ] || reps=3
 # Both modes pinned to same CPU with same image, sink and repetitions.
 taskset -c "${CPU:-4}" "$src/c/measure" "$out/resident-$n.rss" "$b/resident" bench "$scale/n$n.elf" "$reps" >"$out/resident-$n.timing"
 taskset -c "${CPU:-4}" "$src/c/measure" "$out/reentry-$n.rss" "$out/reentry" "$scale/n$n.elf" "$reps" >/dev/null 2>"$out/reentry-$n.timing"
 for mode in resident reentry;do
  rss=$(cut -f2 "$out/$mode-$n.rss")
  awk -v n="$n" -v mode="$mode" -v rss="$rss" 'BEGIN{OFS="\t"}$1==mode{print n,$0,rss;count++}END{if(count!=5)exit 1}' "$out/$mode-$n.timing" >>"$out/paired.tsv"
 done
done
taskset -c "${CPU:-4}" sh -c 'grep Cpus_allowed_list /proc/self/status;grep "model name" /proc/cpuinfo|head -1' >"$out/cpu.txt"
