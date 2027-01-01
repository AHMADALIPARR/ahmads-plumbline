#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
umask 077
export LC_ALL=C
[ "$#" = 1 ] || exit 2
mkdir "$1";out=$(realpath "$1")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd);cd "$root"
d=archive/upstream/levy-characterization-lean/original/ParrMath
p=research/oneiric/parrmath
sha256sum -c "$p/source.sha256" > "$out/source-lock.log"
cc=${CC:-cc};"$cc" --version > "$out/compiler.txt"
# The unchanged LibraryLink ABI must not be credited with a stub SDK.
rc=0
"$cc" -std=c99 -O2 -fPIC -shared "$d/Native/gf256.c" -o "$out/ParrGF256.so" > "$out/librarylink-compile.log" 2>&1 || rc=$?
printf 'UNMODIFIED_LIBRARYLINK_COMPILE_EXIT\t%s\n' "$rc" > "$out/status.tsv"
if command -v wolframscript >/dev/null 2>&1; then
 printf 'WOLFRAMSCRIPT\tAVAILABLE_NOT_RUN\n' >> "$out/status.tsv"
else printf 'WOLFRAMSCRIPT\tUNAVAILABLE\n' >> "$out/status.tsv";fi
# Only the four pure static routines are extracted verbatim into a disposable
# test translation unit; the native Wolfram wrappers are not emulated.
awk '/^static uint8_t gf_mul\(/{on=1}/^DLLEXPORT int gf256mul\(/{on=0}on' "$d/Native/gf256.c" > "$out/core.inc"
test "$(grep -c '^static uint8_t' "$out/core.inc")" = 4
"$cc" -std=c99 -O2 -Wall -Wextra -Werror -pedantic -I"$out" "$p/check.c" -o "$out/core-check"
"$out/core-check" > "$out/qualification.tsv"
"$cc" -std=c99 -O1 -Wall -Wextra -Werror -pedantic -fsanitize=undefined -fno-sanitize-recover=all -I"$out" "$p/check.c" -o "$out/core-check-ubsan"
"$out/core-check-ubsan" > "$out/ubsan.tsv";cmp "$out/qualification.tsv" "$out/ubsan.tsv"
printf 'EXTRACTED_CORE_EXIT\t0\nUBSAN_EXIT\t0\nWOLFRAM_QUANTIFIER_ELIMINATION\tNOT_EXECUTED\n' >> "$out/status.tsv"
(cd "$out";sha256sum core.inc qualification.tsv ubsan.tsv status.tsv > replay.sha256)
cat "$out/qualification.tsv" "$out/status.tsv"
