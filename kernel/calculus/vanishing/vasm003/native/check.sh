#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
set -eu
umask 077
export LC_ALL=C
[ "$#" = 5 ] || { echo 'usage: check.sh VASM002_SOURCE ORIGINAL_VANISH_LISP VASM001_CORPUS VASM001_SCALE NEW_OUTPUT' >&2;exit 2; }
here=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
prior=$(CDPATH='' cd -- "$1" && pwd);u=$(CDPATH='' cd -- "$2" && pwd)
src=$(CDPATH='' cd -- "$3" && pwd);scale=$(CDPATH='' cd -- "$4" && pwd)
out=$(realpath -m "$5");mkdir "$out"
(cd "$src";sha256sum -c replay.sha256) >"$out/corpus-check.log"
(cd "$scale";sha256sum -c replay.sha256) >"$out/scale-check.log"
(cd "$u/..";sha256sum -c ../provenance/source.sha256) >"$out/original-check.log"
"$src/reference" check "$src/requests.sexp" >"$out/pueir.tsv"
cmp "$out/pueir.tsv" "$src/pueir.tsv"
awk -F '\t' '$1=="poly01"&&$5=="IDENTICALLY_ZERO"&&$6=="UNADMITTED"{a++}$1=="poly02"&&$5=="NOT_IDENTICALLY_ZERO"&&$6=="UNADMITTED"{b++}END{if(a!=1||b!=1)exit 1}' "$src/pueir-semantic.tsv"
sh "$here/build.sh" "$prior" "$u" "$out/build"
# Existing exact component input stream. Its instruction records were
# independently decoded in VASM-001; recompute the actual byte encoding
# and compare before using them to derive a local stack contract.
od -An -v -w9 -tx1 "$src/images/poly01.text.bin" | tr -d ' \n' >"$out/component-actual.hex"
awk -F '\t' '{printf "%s",$6}' "$src/images/poly01.instructions.tsv" >"$out/component-expected.hex"
cmp "$out/component-actual.hex" "$out/component-expected.hex"
printf 'pc\topcode\tlocal_depth_before\tlocal_depth_after\tlocal_inputs\n' >"$out/local-stack.tsv"
awk -F '\t' -v OFS='\t' '
BEGIN{d=0;peak=0}
{if($2!=NR-1)exit 1;before=d;op=$4;need=0
 if(op=="PUSH_INT" || op=="PUSH_SYMBOL"){if(op=="PUSH_SYMBOL"&&$5!=0)exit 1;d++}
 else if(op=="ADD"||op=="SUB"||op=="MUL"||op=="POW"){need=2;d--}
 else if(op=="NORMALIZE"||op=="ASSERT_ZERO"||op=="HALT"){need=1}
 else if(op!="VERIFY_PROOF")exit 1
 if(before<need||d<0)exit 1
 if(d>peak)peak=d
 if(op=="ASSERT_ZERO")assertions++
 if(op=="VERIFY_PROOF")verifications++
 if(op=="HALT"&&NR!=21)exit 1
 print $2,op,before,d,need}
END{if(NR!=21||d!=1||peak!=4||assertions!=1||verifications!=1)exit 1}
' "$src/images/poly01.instructions.tsv" >>"$out/local-stack.tsv"
# Stack-locality: all reads have sufficient local inputs, and the body leaves
# exactly one local zero. Read-only image verification is not a stack read.
# Each repeated component acts on its own newly pushed polynomial operands.
head -c 180 "$src/images/poly01.text.bin" >"$out/component.body"
tail -c 9 "$src/images/poly01.text.bin" >"$out/component.halt"
for n in 1 16 64; do
 f="$scale/n$n.elf";readelf -SW "$f" >"$out/n$n.sections"
 set -- $(awk '$3==".vanish.text"{print $6,$7;seen++}END{if(seen!=1)exit 1}' "$out/n$n.sections")
 test "$#" = 2;off=$((0x$1));bytes=$((0x$2));test "$bytes" = $((9*(20*n+1)))
 dd if="$f" of="$out/n$n.actual" bs=1 skip="$off" count="$bytes" status=none
 { i=0;while [ "$i" -lt "$n" ];do cat "$out/component.body";i=$((i+1));done;cat "$out/component.halt"; } >"$out/n$n.expected"
 cmp "$out/n$n.actual" "$out/n$n.expected"
done
# Bound negative stream exactly as 64 instances plus independently refuted
# final polynomial. Original bytes and original canonical trace retained.
readelf -SW "$scale/nonzero.elf" >"$out/negative.sections"
set -- $(awk '$3==".vanish.text"{print $6,$7;seen++}END{if(seen!=1)exit 1}' "$out/negative.sections")
test "$#" = 2;off=$((0x$1));bytes=$((0x$2));test "$bytes" = $((9*(20*65+1)))
dd if="$scale/nonzero.elf" of="$out/negative.actual" bs=1 skip="$off" count="$bytes" status=none
{ head -c $((64*180)) "$out/n64.expected"; cat "$src/images/poly02.text.bin"; } >"$out/negative.expected"
cmp "$out/negative.actual" "$out/negative.expected"
taskset -c "${CPU:-4}" sh -c 'grep Cpus_allowed_list /proc/self/status;grep "model name" /proc/cpuinfo|head -1' >"$out/cpu.txt"
printf 'lane\telapsed_ns\tpeak_rss_kib\n' >"$out/process-times.tsv"
for n in 1 16 64;do
 taskset -c "${CPU:-4}" "$src/c/measure" "$out/time" "$out/build/compose" positive "$scale/n$n.elf" "$scale/n$n.vm.canon" "$n" "$out/n$n.events.tsv" "$out/n$n.partitions.tsv" >"$out/n$n.summary.tsv" 2>"$out/n$n.stages.tsv"
 printf '%s\t%s\n' "$n" "$(cat "$out/time")" >>"$out/process-times.tsv"
 # The emitted list consists only of actual parsed success results,
 # not predicted labels. Verify full event coverage/order across each lane.
 awk -F '\t' 'NR>1 {if($1!=NR-1||$6!="OBSERVED_ZERO"||$7!="UNADMITTED")exit 1}END{if(NR!=16385)exit 1}' "$out/n$n.events.tsv"
 cut -f1,6,7 "$out/n$n.events.tsv">"$out/n$n.canonical.tsv"
 awk -F '\t' -v n="$n" 'NR>1{if($2!=n||$3!=n||$4!=0||$5!=n+3||$6!=n||$7!=0||$8!=20*n+1||$10!="YES"||$11!="UNADMITTED")exit 1}END{if(NR!=16384/n+1)exit 1}' "$out/n$n.partitions.tsv"
done
cmp "$out/n1.canonical.tsv" "$out/n16.canonical.tsv"
cmp "$out/n1.canonical.tsv" "$out/n64.canonical.tsv"
taskset -c "${CPU:-4}" "$src/c/measure" "$out/time" "$out/build/compose" negative "$scale/n16.elf" "$scale/n16.vm.canon" 16 "$out/negative.events.tsv" "$out/negative.partitions.tsv" "$scale/nonzero.elf" "$scale/nonzero.vm.canon" >"$out/negative.summary.tsv" 2>"$out/negative.stages.tsv"
printf 'negative\t%s\n' "$(cat "$out/time")" >>"$out/process-times.tsv"
awk -F '\t' 'NR>1 {if($1!=NR-1||$7!="UNADMITTED")exit 1;if(NR<=81&&$6!="OBSERVED_ZERO")exit 1;if(NR==82&&$6!="REFUTED_MINUS_ONE")exit 1}END{if(NR!=82)exit 1}' "$out/negative.events.tsv"
awk -F '\t' 'NR==2{if($3!=16||$4!=0||$7!=0)exit 1}NR==3{if($3!=64||$4!=1||$7!=1)exit 1}END{if(NR!=3)exit 1}' "$out/negative.partitions.tsv"
(cd "$src";sha256sum -c replay.sha256) >"$out/corpus-after.log"
(cd "$scale";sha256sum -c replay.sha256) >"$out/scale-after.log"
(cd "$u/..";sha256sum -c ../provenance/source.sha256) >"$out/original-after.log"
(cd "$out";sha256sum pueir.tsv local-stack.tsv *.events.tsv *.partitions.tsv *.canonical.tsv *.summary.tsv *.actual *.expected component-actual.hex component-expected.hex) >"$out/replay.sha256"
