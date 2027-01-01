#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Extend verified VASM-001 linked zero-polynomial component with original limits.
set -eu
umask 077
export LC_ALL=C
[ "$#" = 3 ] || { echo "usage: check.sh VASM001_NATIVE VASM001_SCALE NEW_OUTPUT" >&2; exit 2; }
native=$(realpath "$1"); prior=$(realpath "$2"); mkdir "$3"; out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd); cd "$root"
v=archive/upstream/vanishing-calculator/original/vanish-lisp
hexawk=kernel/calculus/vanishing/vasm/native/hex-decode.awk
cc=${CC:-cc}
(cd archive/upstream/vanishing-calculator/original; sha256sum -c ../provenance/source.sha256) > "$out/original-source-check.log"
(cd "$native";sha256sum -c replay.sha256) > "$out/native-anchor.log"
(cd "$prior";sha256sum -c replay.sha256) > "$out/scale-anchor.log"
awk -F '\t' '$1=="poly01"&&$5=="IDENTICALLY_ZERO"&&$6=="UNADMITTED"{n++}END{exit n==1?0:1}' "$native/pueir-semantic.tsv"
mkdir "$out/bin" "$out/objects"
bin="$out/bin"; obj="$out/objects"
"$cc" -O2 -Wall -Wextra -Werror runtime/orchestrator/frontend/benchmark/measure.c -o "$bin/measure"
for stage in writer/vanish-elf loader/vanish-load linker/vanish-link; do
 "$cc" -std=gnu11 -O2 -Wall -Wextra -Werror -I "$v/elf/abi" -o "$bin/${stage##*/}" "$v/elf/$stage.c" "$v/elf/abi/elfio.c" "$v/elf/abi/sha256.c" "$v/elf/abi/verify.c"
done
"$cc" -std=gnu11 -O2 -Wall -Wextra -Werror -I "$v/elf/abi" -I "$v/math" -o "$bin/vanish-vm" "$v/vm/vanish-vm.c" "$v/math/poly.c" "$v/elf/abi/elfio.c" "$v/elf/abi/sha256.c" "$v/elf/abi/verify.c"
sha256sum "$bin/"* > "$out/native-binaries.sha256"
# Derive peak temporary slots of the single checked bytecode body without
# evaluating its mathematics. Every repeated component leaves one zero.
peak=$(awk -F '\t' '
$4=="PUSH_SYMBOL"||$4=="PUSH_INT"||$4=="DUP"{d++}
$4=="ADD"||$4=="SUB"||$4=="MUL"||$4=="POW"{d--}
{if(d<0)exit 1;if(d>p)p=d}
END{if(d!=1||p<1)exit 1;print p}' "$native/images/poly01.instructions.tsv")
limit=$(awk '/^#define STACK_MAX /{print $3}' "$v/vm/vanish-vm.c")
test "$limit" = 1024; test "$peak" = 4
last=$((limit-peak+1))
printf 'STACK_SLOTS\t%s\nCOMPONENT_PEAK_SLOTS\t%s\nCOMPONENT_FINAL_SLOTS\t1\nCALCULATED_MAX_LINKED_COMPONENTS\t%s\n' "$limit" "$peak" "$last" > "$out/stack-analysis.tsv"
printf 'modules\tstage\ttrial\telapsed_ns\tpeak_rss_kib\texit\n' > "$out/timing.tsv"
measure(){
 n=$1; stage=$2; trial=$3; shift 3
 rc=0
 "$bin/measure" "$out/time" "$@" || rc=$?
 printf '%s\t%s\t%s\t%s\t%s\n' "$n" "$stage" "$trial" "$(cat "$out/time")" "$rc" >> "$out/timing.tsv"
 return "$rc"
}
# Reassemble original static lowered XML of the independently verified
# component. The source-to-XSLT compiler is not exercised by this gate.
measure 1 writer 1 "$bin/vanish-elf" -o "$obj/n1.elf" "$native/images/poly01.prog.xml" "$native/images/poly01.ast.xml" "$native/images/poly01.cert.xml" > "$out/writer.log" 2>&1
cmp "$obj/n1.elf" "$native/images/poly01.elf"
head -c 180 "$native/images/poly01.text.bin" > "$obj/body1"
tail -c 9 "$native/images/poly01.text.bin" > "$obj/halt"
# Restore prior power-of-two images only from individually verified archive.
for n in 2 4 8 16 32 64 128; do cp "$prior/n$n.elf" "$obj/n$n.elf"; half=$((n/2)); cat "$obj/body$half" "$obj/body$half" > "$obj/body$n"; done
link(){
 n=$1; a=$2; b=$3; test "$n" = $((a+b))
 measure "$n" link 1 "$bin/vanish-link" -o "$obj/n$n.elf" "$obj/n$a.elf" "$obj/n$b.elf" > "$obj/n$n.link.log" 2>&1
 cat "$obj/body$a" "$obj/body$b" > "$obj/body$n"
}
for n in 256 512 1024 2048 4096 8192 16384; do half=$((n/2));link "$n" "$half" "$half";done
# Exact boundary from verified components, using the original linker;
# no new stack instructions or weakened constraints.
a=512
for b in 256 128 64 32 16 8 4 1; do n=$((a+b));link "$n" "$a" "$b";a=$n;done
test "$a" = "$last"
link "$((last+1))" "$last" 1
printf 'modules\telf_bytes\tinstructions\ttext_bytes\thex_bytes\tloader_exit\telf_sha256\ttext_sha256\thex_sha256\tauthority\n' > "$out/artifacts.tsv"
printf 'modules\tvm_exit\tcompleted_assertions\tclassification\tauthority\n' > "$out/execution.tsv"
for n in 128 256 512 "$last" "$((last+1))" 1024 4096 16384; do
 f="$obj/n$n"
 readelf -h -SW "$f.elf" > "$f.readelf"
 grep -Eq 'Type:.*REL \(Relocatable file\)' "$f.readelf"
 set -- $(awk '$3==".vanish.text"{if($4!="PROGBITS"||$9~/[AX]/)exit 1;print $6,$7;found++}END{if(found!=1)exit 1}' "$f.readelf")
 test "$#" = 2; offset=$((0x$1)); bytes=$((0x$2)); count=$((20*n+1));test "$bytes" = $((9*count))
 dd if="$f.elf" of="$f.text.bin" iflag=skip_bytes,count_bytes bs=65536 skip="$offset" count="$bytes" status=none
 cat "$obj/body$n" "$obj/halt" > "$f.expected.bin";cmp "$f.expected.bin" "$f.text.bin"
 # Measure full hex transport separately from original decoder/loader.
 measure "$n" hex-encode 1 sh -c '{ od -An -v -tx1 "$1" | tr -d " \n"; printf "\n"; }' sh "$f.elf" > "$f.hex"
 measure "$n" hex-restore 1 awk -f "$hexawk" "$f.hex" > "$f.restored.elf"
 cmp "$f.elf" "$f.restored.elf"
 size=$(wc -c < "$f.elf"|tr -d ' ');hexsize=$(wc -c < "$f.hex"|tr -d ' ');test "$hexsize" = $((size*2+1))
 measure "$n" load-restored 1 "$bin/vanish-load" "$f.restored.elf" > "$f.loader.log" 2>&1
 printf '%s\t%s\t%s\t%s\t%s\t0\t%s\t%s\t%s\tUNADMITTED\n' "$n" "$size" "$count" "$bytes" "$hexsize" "$(sha256sum "$f.elf"|cut -d' ' -f1)" "$(sha256sum "$f.text.bin"|cut -d' ' -f1)" "$(sha256sum "$f.hex"|cut -d' ' -f1)" >> "$out/artifacts.tsv"
 # Only one timed VM process at the expensive boundary and larger sizes.
 # Large artifacts receive a stated 10-second limit; timeouts are observed
 # incomplete executions, not a successful computation or stack rejection.
 if [ "$n" -le 512 ]; then trials="1 2 3"; cap=60
 elif [ "$n" -le 1024 ]; then trials=1; cap=90
 else trials=1;cap=10;fi
 for trial in $trials; do
  rc=0
  measure "$n" vm-restored "$trial" timeout "$cap" "$bin/vanish-vm" "$f.restored.elf" > "$f.vm-$trial.log" 2>&1 || rc=$?
  assertions=$(grep -c 'ASSERT_ZERO OK: top is 0' "$f.vm-$trial.log" || :)
  if [ "$rc" = 0 ];then test "$assertions" = "$n";grep -q 'HALT: top is 0' "$f.vm-$trial.log"; result=ZERO_COMPLETE
  elif [ "$rc" = 1 ] && grep -q 'stack overflow' "$f.vm-$trial.log";then result=STACK_LIMIT
  elif [ "$rc" = 124 ];then result=TIME_LIMIT_INCOMPLETE
  else result=UNEXPECTED_EXIT;fi
  if [ "$trial" = 1 ];then printf '%s\t%s\t%s\t%s\tUNADMITTED\n' "$n" "$rc" "$assertions" "$result" >> "$out/execution.tsv";fi
  if [ "$n" -le "$last" ]; then test "$result" = ZERO_COMPLETE; else test "$result" = STACK_LIMIT || test "$result" = TIME_LIMIT_INCOMPLETE; fi
 done
done
(cd "$native";sha256sum -c replay.sha256)> "$out/native-anchor-after.log"
(cd "$prior";sha256sum -c replay.sha256)> "$out/scale-anchor-after.log"
# Deterministic object identities, not timing or timeout-dependent prefix length.
(cd "$out";sha256sum artifacts.tsv stack-analysis.tsv objects/n*.elf objects/n*.hex objects/n*.text.bin)> "$out/replay.sha256"
cat "$out/stack-analysis.tsv" "$out/artifacts.tsv" "$out/execution.tsv"
