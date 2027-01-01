#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
[ "$#" = 1 ] || exit 2
out=$(realpath -m "$1");test ! -e "$out"
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
cd "$root"
sha256sum -c research/oneiric/parrmath/source.sha256 >&2
src=archive/upstream/levy-characterization-lean/original/ParrMath/Native/gf256.c
awk '/^static uint8_t gf_mul\(/{on=1}/^DLLEXPORT int gf256mul\(/{on=0}on' "$src" > "$out"
test "$(grep -c '^static uint8_t' "$out")" = 4
