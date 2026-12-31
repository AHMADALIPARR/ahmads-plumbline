#!/bin/sh
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
cc_bin=${CC:-cc}
"$cc_bin" -std=c99 -pedantic -Wall -Wextra -Werror -O2 \
    "$here/world_tick.c" "$here/check_tick.c" \
    "$here/../resonance/crypto/sha256.c" -o "$work/check"
"$work/check" "$work/manifest" > "$work/results"
cat "$work/results"
expected=$(sha256sum "$work/manifest" | cut -d ' ' -f 1)
grep -Fx "DIGEST=$expected" "$work/results"
echo "PASS independent SHA-256 manifest comparison"
