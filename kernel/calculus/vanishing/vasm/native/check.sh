#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C
[ "$#" = 2 ] || { echo 'usage: check.sh PR46_TREE NEW_OUTPUT_DIR' >&2; exit 2; }
here=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
repo=$(CDPATH='' cd -- "$1" && pwd)
out=$(realpath -m "$2")
mkdir "$out"; mkdir "$out/c"
u="$repo/archive/upstream/vanishing-calculator/original/vanish-lisp"
(cd "$repo/archive/upstream/vanishing-calculator/original" && sha256sum -c ../provenance/source.sha256) >"$out/original-source-check.log"
cc=${CC:-cc}; ghc=${GHC:-ghc}
"$cc" --version >"$out/cc-version.log"; "$ghc" --version >"$out/ghc-version.log"; readelf --version >"$out/readelf-version.log"
flags='-std=gnu11 -O2 -Wall -Wextra -Werror'
bin="$out/c"
"$cc" -O2 -Wall -Wextra -Werror "$repo/runtime/orchestrator/frontend/benchmark/measure.c" -o "$bin/measure"
printf 'stage\telapsed_ns\tpeak_rss_kib\n' >"$out/native-build-times.tsv"
for stage in writer/vanish-elf loader/vanish-load linker/vanish-link; do
 "$bin/measure" "$out/time" "$cc" $flags -I "$u/elf/abi" -o "$bin/${stage##*/}" "$u/elf/$stage.c" "$u/elf/abi/elfio.c" "$u/elf/abi/sha256.c" "$u/elf/abi/verify.c"
 printf '%s\t%s\n' "${stage##*/}" "$(cat "$out/time")" >>"$out/native-build-times.tsv"
done
"$bin/measure" "$out/time" "$cc" $flags -I "$u/elf/abi" -I "$u/math" -o "$bin/vanish-vm" "$u/vm/vanish-vm.c" "$u/math/poly.c" "$u/elf/abi/elfio.c" "$u/elf/abi/sha256.c" "$u/elf/abi/verify.c"
printf 'vanish-vm\t%s\n' "$(cat "$out/time")" >>"$out/native-build-times.tsv"
# Use the actual existing independent PUEIR arithmetic reference unchanged.
"$ghc" -Wall -O2 -hide-all-packages -package base -i"$repo/compiler/pueir/kernel/src" -outputdir "$out/ghc" -o "$out/reference" "$repo/kernel/calculus/vanishing/Reference.hs"
sh "$here/fixtures.sh" "$u" "$out"
"$out/reference" check "$out/requests.sexp" >"$out/pueir.tsv"
# Correlate fixture row and observed reference result; all retain UNADMITTED.
awk -F '\t' -v OFS='\t' 'FILENAME==ARGV[1]{if($1!=FNR||$3!="UNADMITTED"||$2=="REJECTED")exit 1;r[FNR]=$2;n++ ;next}
 FNR==1{print $0,"result","authority";next}
 {if(!((FNR-1) in r))exit 1;print $0,r[FNR-1],"UNADMITTED"}
 END{if(FNR-1!=n)exit 1}' "$out/pueir.tsv" "$out/fixture-map.tsv" >"$out/pueir-semantic.tsv"
printf 'image\tclassification\tinstructions\telf_bytes\telf_sha256\ttext_sha256\thex_sha256\treplay_exit\tauthority\n' >"$out/image-evidence.tsv"
printf 'image\tpc\topcode\tmnemonic\toperand\tbytes_hex\n' >"$out/instruction-records.tsv"
printf 'image\twriter_exit\tloader_exit\tvm_exit\treplay_loader_exit\treplay_vm_exit\n' >"$out/exit-ledger.tsv"
printf 'image\tsection_offset\tsection_bytes\tflags\n' >"$out/section-ledger.tsv"
# All original assembly is performed by original native binary.
dir="$out/images"
awk -F '\t' 'NR>1{print $1}' "$out/fixture-map.tsv" >"$out/ids"
while read -r id; do
 if [ "$id" = linked ]; then
  "$bin/vanish-link" -o "$dir/$id.elf" "$dir/ex1.elf" "$dir/yzero.elf" >"$dir/$id.writer.log" 2>&1
 else
  "$bin/vanish-elf" -o "$dir/$id.elf" "$dir/$id.prog.xml" "$dir/$id.ast.xml" "$dir/$id.cert.xml" >"$dir/$id.writer.log" 2>&1
 fi
 "$bin/vanish-load" "$dir/$id.elf" --dump >"$dir/$id.loader.log" 2>&1
 rc=0; "$bin/vanish-vm" "$dir/$id.elf" >"$dir/$id.vm.log" 2>&1 || rc=$?
 status=$(awk -F '\t' -v id="$id" '$1==id{print $5}' "$out/pueir-semantic.tsv")
 case "$status" in
 IDENTICALLY_ZERO) test "$rc" = 0; grep -F 'ASSERT_ZERO OK: top is 0' "$dir/$id.vm.log" >/dev/null;;
 NOT_IDENTICALLY_ZERO) test "$rc" = 1;grep -F 'ASSERT_ZERO FAIL: residual ' "$dir/$id.vm.log" >/dev/null;;
 *) exit 1;;
 esac
 # Read actual object header and non-executable custom section with readelf.
 readelf -h -SW "$dir/$id.elf" >"$dir/$id.readelf.log" 2>&1
 grep -Eq 'Type:.*REL \(Relocatable file\)' "$dir/$id.readelf.log"
 grep -Eq 'Machine:.*X86-64' "$dir/$id.readelf.log"
 grep -Eq 'Number of program headers: +0$' "$dir/$id.readelf.log"
 grep -Eq 'Entry point address: +0x0$' "$dir/$id.readelf.log"
 set -- $(awk '$3==".vanish.text"{if($4!="PROGBITS"||$9~/[AX]/)exit 1;print $6,$7;found++}END{if(found!=1)exit 1}' "$dir/$id.readelf.log")
 test "$#" = 2
 offset=$((0x$1)); count=$((0x$2))
 test "$count" -gt 0; test $((count%9)) = 0
 printf '%s\t%s\t%s\tNONE\n' "$id" "$offset" "$count" >>"$out/section-ledger.tsv"
 dd if="$dir/$id.elf" of="$dir/$id.text.bin" bs=1 skip="$offset" count="$count" status=none
 test "$(wc -c <"$dir/$id.text.bin")" = "$count"
 readelf -x .vanish.text "$dir/$id.elf" >"$dir/$id.readelf-hex.log"
 od -An -v -w9 -tx1 "$dir/$id.text.bin" | awk -v image="$id" -f "$here/decode-instructions.awk" >"$dir/$id.instructions.tsv"
 grep -oE '<instruction opcode="[^"]+"(/>|>[^<]*</instruction>)' "$dir/$id.prog.xml" | sed -E 's/<instruction opcode="([^"]+)"\/>/\1/;s/<instruction opcode="([^"]+)">([^<]*)<\/instruction>/\1 \2/' | awk -v image="$id" -f "$here/expected-instructions.awk" >"$dir/$id.expected.tsv"
 cut -f1-5 "$dir/$id.instructions.tsv" >"$dir/$id.actual.tsv"
 cmp "$dir/$id.expected.tsv" "$dir/$id.actual.tsv"
 test "$(wc -l <"$dir/$id.instructions.tsv")" = $((count/9))
 cat "$dir/$id.instructions.tsv" >>"$out/instruction-records.tsv"
 # Canonical lowercase full object hex, exact byte count; never execute hex itself.
 { od -An -v -tx1 "$dir/$id.elf" | tr -d ' \n';printf '\n'; } >"$dir/$id.hex"
 awk -f "$here/hex-decode.awk" "$dir/$id.hex" >"$dir/$id.roundtrip.elf"
 cmp "$dir/$id.elf" "$dir/$id.roundtrip.elf"
 size=$(wc -c <"$dir/$id.elf")
 test "$(wc -c <"$dir/$id.hex")" = $((size*2+1))
 "$bin/vanish-load" "$dir/$id.roundtrip.elf" >"$dir/$id.replay-loader.log" 2>&1
 rc2=0; "$bin/vanish-vm" "$dir/$id.roundtrip.elf" >"$dir/$id.replay-vm.log" 2>&1 || rc2=$?
 test "$rc" = "$rc2"
 sed '1d' "$dir/$id.vm.log" >"$dir/$id.vm-canonical.log"
 sed '1d' "$dir/$id.replay-vm.log" >"$dir/$id.replay-canonical.log"
 cmp "$dir/$id.vm-canonical.log" "$dir/$id.replay-canonical.log"
 h=$(sha256sum "$dir/$id.elf"|cut -d' ' -f1); t=$(sha256sum "$dir/$id.text.bin"|cut -d' ' -f1); hx=$(sha256sum "$dir/$id.hex"|cut -d' ' -f1)
 printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\tUNADMITTED\n' "$id" "$status" "$((count/9))" "$size" "$h" "$t" "$hx" "$rc2" >>"$out/image-evidence.tsv"
 printf '%s\t0\t0\t%s\t0\t%s\n' "$id" "$rc" "$rc2" >>"$out/exit-ledger.tsv"
done <"$out/ids"
test "$(wc -l <"$out/ids")" = 39
# Strict hex negative fixtures; partial decode is never passed to loader.
printf '0\n' >"$out/odd.hex";printf 'GG\n' >"$out/nonhex.hex";printf 'AA\n' >"$out/uppercase.hex";printf '00\n11\n' >"$out/multiline.hex"
printf 'fixture\tresult\n' >"$out/negative.tsv"
for bad in odd nonhex uppercase multiline; do
 if awk -f "$here/hex-decode.awk" "$out/$bad.hex" >"$out/rejected.bin"; then exit 1; fi
 printf '%s\tREJECTED\n' "$bad" >>"$out/negative.tsv"
done
rm "$out/rejected.bin"
# Check original loader rejects a single AST byte change, no new seal.
cp "$dir/ex1.roundtrip.elf" "$out/tampered.elf"
offset=$(LC_ALL=C grep -aobF "$(cat "$dir/ex1.ast.xml")" "$dir/ex1.elf"|head -1|cut -d: -f1)
test -n "$offset"
printf '?'|dd of="$out/tampered.elf" bs=1 seek="$offset" conv=notrunc status=none
rc=0; "$bin/vanish-load" "$out/tampered.elf" >"$out/tamper.log" 2>&1 || rc=$?
test "$rc" = 1; grep -F 'hash mismatch for .vanish.ast' "$out/tamper.log" >/dev/null
printf 'tampered_ast\tREJECTED\n' >>"$out/negative.tsv"
# Narrow timing, fixed positive corpus member: first measured process and
# repeated launches. We do not flush FS caches or call them cold-disk tests.
id=poly01
printf 'stage\tphase\ttrial\telapsed_ns\tpeak_rss_kib\n' >"$out/process-times.tsv"
for trial in 1 2 3 4 5; do
 phase=relaunch;[ "$trial" != 1 ] || phase=first-measured-process
 "$bin/measure" "$out/time" "$bin/vanish-elf" -o "$out/sample.elf" "$dir/$id.prog.xml" "$dir/$id.ast.xml" "$dir/$id.cert.xml" >/dev/null
 printf 'assemble\t%s\t%s\t%s\n' "$phase" "$trial" "$(cat "$out/time")" >>"$out/process-times.tsv"
 cmp "$dir/$id.elf" "$out/sample.elf"
 "$bin/measure" "$out/time" "$bin/vanish-load" "$dir/$id.elf" >/dev/null
 printf 'load\t%s\t%s\t%s\n' "$phase" "$trial" "$(cat "$out/time")" >>"$out/process-times.tsv"
 "$bin/measure" "$out/time" "$bin/vanish-vm" "$dir/$id.elf" >/dev/null
 printf 'vm\t%s\t%s\t%s\n' "$phase" "$trial" "$(cat "$out/time")" >>"$out/process-times.tsv"
 "$bin/measure" "$out/time" sh -c '{ od -An -v -tx1 "$1" | tr -d " \n";printf "\n"; }' sh "$dir/$id.elf" >"$out/sample.hex"
 printf 'hex-encode\t%s\t%s\t%s\n' "$phase" "$trial" "$(cat "$out/time")" >>"$out/process-times.tsv"
 cmp "$dir/$id.hex" "$out/sample.hex"
 "$bin/measure" "$out/time" awk -f "$here/hex-decode.awk" "$out/sample.hex" >"$out/sample-restored.elf"
 printf 'hex-restore\t%s\t%s\t%s\n' "$phase" "$trial" "$(cat "$out/time")" >>"$out/process-times.tsv"
 cmp "$dir/$id.elf" "$out/sample-restored.elf"
done
# Warm repeated calls to original loader and VM main; only main's symbol
# renamed at compile time. No new evaluator, no direct machine-code jump.
"$cc" $flags -I "$u/elf/abi" -o "$bin/warm-load" "$here/warm-load.c" "$u/elf/abi/elfio.c" "$u/elf/abi/sha256.c" "$u/elf/abi/verify.c"
"$cc" $flags -I "$u/elf/abi" -I "$u/math" -Dmain=vasm_original_main -c "$u/vm/vanish-vm.c" -o "$bin/original-vm.o"
"$cc" $flags -I "$u/elf/abi" -I "$u/math" -o "$bin/warm-vm" "$here/warm-vm.c" "$bin/original-vm.o" "$u/math/poly.c" "$u/elf/abi/elfio.c" "$u/elf/abi/sha256.c" "$u/elf/abi/verify.c"
 "$bin/measure" "$out/warm-load-process.tsv" "$bin/warm-load" "$dir/$id.elf" >"$out/warm-load.tsv"
 "$bin/measure" "$out/warm-vm-process.tsv" "$bin/warm-vm" "$dir/$id.elf" >/dev/null 2>"$out/warm-vm.tsv"
test "$(wc -l <"$out/warm-load.tsv")" = 5;test "$(wc -l <"$out/warm-vm.tsv")" = 5
(cd "$repo/archive/upstream/vanishing-calculator/original" && sha256sum -c ../provenance/source.sha256) >"$out/original-source-after.log"
(cd "$out"; sha256sum image-evidence.tsv instruction-records.tsv exit-ledger.tsv section-ledger.tsv pueir-semantic.tsv fixture-map.tsv requests.sexp pueir.tsv negative.tsv images/*.elf images/*.hex images/*.text.bin) >"$out/replay.sha256"
