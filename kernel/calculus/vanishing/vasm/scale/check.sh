#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C
[ "$#" = 2 ] || { echo 'usage: check.sh QUALIFIED_VASM_OUTPUT NEW_OUTPUT_DIR' >&2; exit 2; }
here=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
src=$(CDPATH='' cd -- "$1" && pwd)
out=$(realpath -m "$2")
mkdir "$out"
bin="$src/c"
# Only the previously qualified, independently checked identities are admitted
# to this bounded mathematical comparison; no execution authority is issued.
(cd "$src"; sha256sum -c replay.sha256) >"$out/source-check.log"
awk -F '\t' '
$1=="poly01" && $5=="IDENTICALLY_ZERO" && $6=="UNADMITTED" {a++}
$1=="poly02" && $5=="NOT_IDENTICALLY_ZERO" && $6=="UNADMITTED" {b++}
END {if(a!=1 || b!=1)exit 1}' "$src/pueir-semantic.tsv"
test "$(wc -c <"$src/images/poly01.text.bin")" = 189
head -c 180 "$src/images/poly01.text.bin" >"$out/component.body"
tail -c 9 "$src/images/poly01.text.bin" >"$out/component.halt"
printf 'modules\telf_bytes\tcustom_instructions\tassert_zero_count\tverification_count\tloader_exit\tvm_exit\treplay_loader_exit\treplay_vm_exit\telf_sha256\thex_sha256\tauthority\n' >"$out/scale.tsv"
printf 'modules\tstage\ttrial\telapsed_ns\tpeak_rss_kib\n' >"$out/timing.tsv"
for n in 1 2 4 8 16 32 64 128; do
 f="$out/n$n"
 if [ "$n" = 1 ]; then cp "$src/images/poly01.elf" "$f.elf"
 else
  half=$((n/2))
  "$bin/vanish-link" -o "$f.elf" "$out/n$half.elf" "$out/n$half.elf" >"$f.link.log" 2>&1
 fi
 readelf -h -SW "$f.elf" >"$f.readelf"
 grep -Eq 'Type:.*REL \(Relocatable file\)' "$f.readelf"
 set -- $(awk '$3==".vanish.text"{if($4!="PROGBITS"||$9~/[AX]/)exit 1;print $6,$7;found++}END{if(found!=1)exit 1}' "$f.readelf")
 test "$#" = 2
 offset=$((0x$1)); bytes=$((0x$2))
 count=$((20*n+1)); test "$bytes" = $((9*count))
 dd if="$f.elf" of="$f.text.bin" bs=1 skip="$offset" count="$bytes" status=none
 # Linker stream must be the original component text repeated with one HALT.
 { i=0; while [ "$i" -lt "$n" ]; do cat "$out/component.body"; i=$((i+1)); done; cat "$out/component.halt"; } >"$f.expected.bin"
 cmp "$f.text.bin" "$f.expected.bin"
 "$bin/vanish-load" "$f.elf" >"$f.load.log" 2>&1
 "$bin/vanish-vm" "$f.elf" >"$f.vm.log" 2>&1
 test "$(grep -c 'ASSERT_ZERO OK: top is 0' "$f.vm.log")" = "$n"
 test "$(grep -c 'VERIFY_PROOF OK: digests match' "$f.vm.log")" = "$n"
 test "$(grep -c 'HALT: top is 0' "$f.vm.log")" = 1
 { od -An -v -tx1 "$f.elf" | tr -d ' \n'; printf '\n'; } >"$f.hex"
 awk -f "$here/../native/hex-decode.awk" "$f.hex" >"$f.restored.elf"
 cmp "$f.elf" "$f.restored.elf"
 "$bin/vanish-load" "$f.restored.elf" >"$f.replay-load.log" 2>&1
 "$bin/vanish-vm" "$f.restored.elf" >"$f.replay-vm.log" 2>&1
 sed '1d' "$f.vm.log" >"$f.vm.canon"; sed '1d' "$f.replay-vm.log" >"$f.replay-vm.canon"
 cmp "$f.vm.canon" "$f.replay-vm.canon"
 printf '%s\t%s\t%s\t%s\t%s\t0\t0\t0\t0\t%s\t%s\tUNADMITTED\n' "$n" "$(wc -c <"$f.elf")" "$count" "$n" "$n" "$(sha256sum "$f.elf"|cut -d' ' -f1)" "$(sha256sum "$f.hex"|cut -d' ' -f1)" >>"$out/scale.tsv"
 for trial in 1 2 3 4 5; do
  if [ "$n" != 1 ]; then
   "$bin/measure" "$out/time" "$bin/vanish-link" -o "$out/sample.elf" "$out/n$half.elf" "$out/n$half.elf" >/dev/null 2>&1
   printf '%s\tlink\t%s\t%s\n' "$n" "$trial" "$(cat "$out/time")" >>"$out/timing.tsv"
   cmp "$f.elf" "$out/sample.elf"
  fi
  "$bin/measure" "$out/time" "$bin/vanish-load" "$f.elf" >/dev/null 2>&1
  printf '%s\tload\t%s\t%s\n' "$n" "$trial" "$(cat "$out/time")" >>"$out/timing.tsv"
  "$bin/measure" "$out/time" "$bin/vanish-vm" "$f.elf" >/dev/null 2>&1
  printf '%s\tvm\t%s\t%s\n' "$n" "$trial" "$(cat "$out/time")" >>"$out/timing.tsv"
 done
done
# Nonzero residual follows 64 independently-qualified zero components.
# It must be preserved as a failed mathematical assertion, not a passed image.
"$bin/vanish-link" -o "$out/nonzero.elf" "$out/n64.elf" "$src/images/poly02.elf" >"$out/nonzero.link.log" 2>&1
"$bin/vanish-load" "$out/nonzero.elf" >"$out/nonzero.load.log" 2>&1
rc=0; "$bin/vanish-vm" "$out/nonzero.elf" >"$out/nonzero.vm.log" 2>&1 || rc=$?
test "$rc" = 1
test "$(grep -c 'ASSERT_ZERO OK: top is 0' "$out/nonzero.vm.log")" = 64
grep -F 'ASSERT_ZERO FAIL: residual -1' "$out/nonzero.vm.log" >/dev/null
{ od -An -v -tx1 "$out/nonzero.elf"|tr -d ' \n';printf '\n'; } >"$out/nonzero.hex"
awk -f "$here/../native/hex-decode.awk" "$out/nonzero.hex" >"$out/nonzero.restored.elf"
cmp "$out/nonzero.elf" "$out/nonzero.restored.elf"
"$bin/vanish-load" "$out/nonzero.restored.elf" >"$out/nonzero.replay-load.log" 2>&1
rc2=0; "$bin/vanish-vm" "$out/nonzero.restored.elf" >"$out/nonzero.replay-vm.log" 2>&1 || rc2=$?
test "$rc2" = "$rc"
sed '1d' "$out/nonzero.vm.log" >"$out/nonzero.vm.canon"; sed '1d' "$out/nonzero.replay-vm.log" >"$out/nonzero.replay-vm.canon"
cmp "$out/nonzero.vm.canon" "$out/nonzero.replay-vm.canon"
printf 'zero_modules\tnonzero_modules\tprior_assertions\tloader_exit\tvm_exit\treplay_loader_exit\treplay_vm_exit\tresidual\tauthority\n64\t1\t64\t0\t1\t0\t1\t-1\tUNADMITTED\n' >"$out/negative.tsv"
(cd "$src"; sha256sum -c replay.sha256) >"$out/source-after.log"
(cd "$out"; sha256sum scale.tsv negative.tsv n*.elf n*.hex n*.text.bin n*.vm.canon n*.replay-vm.canon) >"$out/replay.sha256"
