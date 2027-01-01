#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Inspect disposable copies only; GNU objcopy's implicit output rewrites input.
set -eu
export LC_ALL=C
[ "$#" = 2 ] || { echo 'usage: interoperability.sh NATIVE_REPLAY_OUTPUT NEW_OUTPUT_DIRECTORY' >&2; exit 2; }
run=$(realpath "$1");out=$(realpath -m "$2");mkdir "$out"
printf 'image\tshstr_first\tshstr_last\tshstr_next\tstandard_symbols\tobjcopy_exit\twarning\textracted_equal\n' >"$out/interoperability.tsv"
while read -r id; do
 source="$run/images/$id.elf"
 h=$(sha256sum "$source"|cut -d' ' -f1)
 ref=$(awk -F '\t' -v id="$id" '$1==id{print $5}' "$run/image-evidence.tsv")
 test "$h" = "$ref"
 cp "$source" "$out/$id.inspect.elf"
 f="$out/$id.inspect.elf"
 readelf -SW "$f" >"$out/$id.readelf.log"
 readelf -s "$f" >"$out/$id.symbols.log"
 readelf -x .shstrtab "$f" >"$out/$id.shstrtab.log"
 readelf -x .vanish.sym "$f" >"$out/$id.vanish-sym.log"
 set -- $(awk '$3==".shstrtab"{if($4!="STRTAB")exit 1;print $6,$7;found++}END{if(found!=1)exit 1}' "$out/$id.readelf.log")
 test "$#" = 2
 offset=$((0x$1));size=$((0x$2))
 first=$(od -An -tx1 -j "$offset" -N 1 "$f"|tr -d ' \n')
 last=$(od -An -tx1 -j "$((offset+size-1))" -N 1 "$f"|tr -d ' \n')
 next=$(od -An -tx1 -j "$((offset+size))" -N 1 "$f"|tr -d ' \n')
 test "$first" = 00;test "$last" = 68;test "$next" = 00
 # .vanish.sym is private payload, not ELF symbol table.
 grep -E '\.vanish\.sym +PROGBITS' "$out/$id.readelf.log" >/dev/null
 test ! -s "$out/$id.symbols.log"
 # Explicit output object: do not permit GNU objcopy to overwrite source.
 rc=0
 objcopy --dump-section ".vanish.text=$out/$id.objcopy-text.bin" "$f" "$out/$id.objcopy-output.elf" >"$out/$id.objcopy.log" 2>&1 || rc=$?
 test "$rc" = 0
 grep -F 'string table [1] is corrupt' "$out/$id.objcopy.log" >/dev/null
 cmp "$out/$id.objcopy-text.bin" "$run/images/$id.text.bin"
 test "$(sha256sum "$source"|cut -d' ' -f1)" = "$h"
 cmp "$source" "$f"
 printf '%s\t%s\t%s\t%s\tNONE\t%s\tSHSTRTAB_MISSING_FINAL_NUL\tYES\n' "$id" "$first" "$last" "$next" "$rc" >>"$out/interoperability.tsv"
done <"$run/ids"
test "$(wc -l <"$out/interoperability.tsv")" = 40
