#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" = 3 ] || { echo "usage: $0 T1_CORE VERIFIED_T4B_ALL_OBSERVED NEW_OUTPUT" >&2; exit 2; }
t1=$(realpath "$1"); prior=$(realpath "$2")
mkdir "$3"; out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
cd "$root"
d=runtime/orchestrator/training/sta001
: "${DEX:?pinned Dex required}" "${DEX_ROOT:?pinned Dex source required}" "${DEX_UPSTREAM_MANIFEST:?pinned upstream manifest required}" "${DEX_SHA256:?pinned binary hash required}" "${DEX_CACHE_SEED:?verified writable-cache seed required}"
[ "$DEX_SHA256" = a00c6e98ee5d5cecf8a87f7b3dea1c17cc562d96d47982879ddf123fde6002ab ]
pin() { printf '%s  %s\n' "$1" "$2" | sha256sum -c -; }
pin "$DEX_SHA256" "$DEX"
pin 2aad34b8f9989a9a70822b533b955fa687ede099cf85783a7583bd8d9796822d "$DEX_ROOT/src/lib/dexrt.bc"
pin 47e8f20f36bf91cb5e6add36178d9e9080b7e8d8a216b6da6b43fa73051f72fd "$DEX_UPSTREAM_MANIFEST"
(cd "$DEX_ROOT"; sha256sum -c "$DEX_UPSTREAM_MANIFEST") > "$out/dex-source-readback.log"
test "$(wc -l < "$out/dex-source-readback.log")" = 260
pin 6c7bc1f95ee5d1616f8fd17512c571a9ef32480f134862f91d130d180d077f9d "$DEX_CACHE_SEED/dex/dex.cache"
mkdir "$out/cache"; cp -a "$DEX_CACHE_SEED/." "$out/cache/"
export XDG_CACHE_HOME="$out/cache"
stage() {
 name=$1; shift
 rc=0
 "$@" > "$out/$name.log" 2>&1 || rc=$?
 printf '%s\t%s\n' "$name" "$rc" >> "$out/exits.tsv"
 [ "$rc" = 0 ] || { tail -60 "$out/$name.log" >&2; exit "$rc"; }
}
stage symbolic sh "$d/symbolic/check.sh" "$out/symbolic"
stage rule90 sh "$d/rule90/check.sh" "$out/rule90"
stage shadow sh "$d/shadow/check.sh" "$out/shadow"
stage learning sh "$d/learning/check.sh" "$t1" "$prior" "$out/learning"
# Separate operational gate; symbolic output is not supplied as an authority token.
stage world-ticks make check-world-ticks
stage plasma sh runtime/orchestrator/resonance/plasma/check.sh "$out/plasma"
stage shadow-c99 sh runtime/orchestrator/shadow/check-orchestrator.sh "$out/shadow-c99"
stage go-regression make check-omega-go
stage episodic make check-episodic-memory
cat "$out/exits.tsv"
