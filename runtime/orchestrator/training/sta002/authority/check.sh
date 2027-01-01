#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" = 1 ] || exit 2
mkdir "$1"; out=$(realpath "$1")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd)
cd "$root"
d=runtime/orchestrator/training/sta002/authority
ticks=runtime/orchestrator/ticks
"${CC:-cc}" -O2 -std=c99 -pedantic -Wall -Wextra -Werror -I"$ticks" "$d/check-symbolic-boundary.c" "$ticks/world_tick.c" runtime/orchestrator/resonance/crypto/sha256.c -o "$out/boundary"
"$out/boundary" > "$out/boundary.tsv"
cat "$out/boundary.tsv"
make check-world-ticks > "$out/world-ticks.log"
grep -x 'CHECKS=34/34' "$out/world-ticks.log"
# Test original ATS authority separately using its own native execution fixture.
sh runtime/orchestrator/resonance/plasma/check.sh "$out/plasma" > "$out/plasma.log" 2>&1
cat "$out/plasma/results.tsv"
