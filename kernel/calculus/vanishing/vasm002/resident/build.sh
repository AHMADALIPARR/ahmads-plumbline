#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
set -eu
export LC_ALL=C
[ "$#" = 2 ] || { echo "usage: build.sh ORIGINAL_VANISH_LISP NEW_BUILD_DIR" >&2; exit 2; }
here=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
u=$(CDPATH='' cd -- "$1" && pwd)
out=$(realpath -m "$2"); mkdir "$out"
(cd "$u"; printf '%s\n' 'edc0b6c3c3428702d6d08f671eb578fffbb282132fe411bbc80203f776d4f9f3  vm/vanish-vm.c' '848a8be7344bf55ec642252d33f3b2560640c69841d7857557a57ea268ca76ad  math/poly.c'|sha256sum -c -) >"$out/dispatch-source.log"
awk -f "$here/extract-dispatch.awk" "$u/vm/vanish-vm.c" >"$out/dispatch.inc"
cat "$u/math/poly.c" >"$out/poly-resident.c"
cat >>"$out/poly-resident.c" <<'PATCH'

/* Resident lifecycle adapter: all polynomials have already been freed. */
void vanish_resident_reset_symbols(void) {
    while (nvars) { --nvars; free(var_names[nvars]); var_names[nvars]=NULL; }
}
size_t vanish_resident_symbol_count(void) { return (size_t)nvars; }
PATCH
cc=${CC:-cc}
"$cc" --version >"$out/cc-version.log"
"$cc" -std=gnu11 -O2 -Wall -Wextra -Werror -I "$here" -I "$out" -I "$u/math" -I "$u/elf/abi" \
 "$here/resident.c" "$here/driver.c" "$out/poly-resident.c" "$u/elf/abi/elfio.c" "$u/elf/abi/verify.c" "$u/elf/abi/sha256.c" -o "$out/resident"
sha256sum "$out/dispatch.inc" "$out/poly-resident.c" >"$out/generated.sha256"
