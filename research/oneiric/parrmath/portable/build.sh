#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
export LC_ALL=C
umask 077
[ "$#" = 1 ] || { echo 'usage: build.sh NEW_OUTPUT (CC/AR/CC_SETUP_FLAGS/LINK_SETUP_FLAGS optional)' >&2;exit 2; }
mkdir "$1";out=$(realpath "$1")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd);cd "$root"
d=research/oneiric/parrmath/portable
cc=${CC:-cc};ar=${AR:-ar}
"$cc" --version > "$out/compiler.txt"
sh "$d/extract.sh" "$out/core.inc" > "$out/extract.log" 2>&1
# Explicit compiler flags support a verified cross-toolchain sysroot.
"$cc" ${CC_SETUP_FLAGS:-} -std=c99 -O3 -Wall -Wextra -Werror -pedantic -fPIC -I"$out" -I"$d" -c "$d/parrmath.c" -o "$out/parrmath.o"
"$ar" rcsD "$out/libparrmath.a" "$out/parrmath.o"
"$cc" ${CC_SETUP_FLAGS:-} ${LINK_SETUP_FLAGS:-} -shared -Wl,-soname,libparrmath.so -o "$out/libparrmath.so" "$out/parrmath.o"
cp "$d/parrmath.h" "$out/parrmath.h"
printf 'STATIC_BYTES\t%s\nSHARED_BYTES\t%s\n' "$(wc -c < "$out/libparrmath.a")" "$(wc -c < "$out/libparrmath.so")" > "$out/sizes.tsv"
