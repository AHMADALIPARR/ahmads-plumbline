#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
set -eu
export LC_ALL=C
[ "$#" = 3 ] || { echo "usage: build.sh VASM002_SOURCE ORIGINAL_VANISH_LISP NEW_OUT" >&2;exit 2; }
here=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
prior=$(CDPATH='' cd -- "$1" && pwd); u=$(CDPATH='' cd -- "$2" && pwd)
out=$(realpath -m "$3");mkdir "$out"
(cd "$prior";sha256sum -c sources.sha256)> "$out/prior-source-check.log"
printf '%s  %s\n' 6d265bd74d9ef6322dc0f87181755ed57ead9dd9196ad7be5dcd4ef77a78921a "$prior/resident.c"|sha256sum -c -
sh "$prior/build.sh" "$u" "$out/prior"
awk -f "$here/observe.awk" "$prior/resident.c" >"$out/resident-observed.c"
cc=${CC:-cc};"$cc" --version >"$out/cc-version.log"
"$cc" -std=gnu11 -O2 -Wall -Wextra -Werror -I "$prior" -I "$out/prior" -I "$u/math" -I "$u/elf/abi" "$here/compose.c" "$out/resident-observed.c" "$out/prior/poly-resident.c" "$u/elf/abi/elfio.c" "$u/elf/abi/verify.c" "$u/elf/abi/sha256.c" -o "$out/compose"
