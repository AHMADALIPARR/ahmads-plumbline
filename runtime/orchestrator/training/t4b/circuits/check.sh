#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
[ "$#" = 1 ] || { echo 'usage: check.sh NEW_OUTPUT_DIR' >&2; exit 2; }
mkdir "$1"
out=$(CDPATH='' cd -- "$1" && pwd)
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH='' cd -- "$here/../../../../.." && pwd)
cd "$root"
: "${DEX:?qualified native Dex executable required}"
: "${DEX_ROOT:?pinned Dex source/lib required}"
: "${DEX_SHA256:?qualified executable digest required}"
printf '%s  %s\n' "$DEX_SHA256" "$DEX" | sha256sum -c -
sha256sum -c array/dex/validation/source.sha256 >&2
export dex_datadir="$DEX_ROOT" DEX_ALLOW_CONTRACTIONS=0 LC_ALL=C.UTF-8
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$out/cache}"
mkdir -p "$XDG_CACHE_HOME"
sha() { sha256sum "$1"|cut -d' ' -f1; }
"${CC:-cc}" -O2 -Wall -Wextra -Werror runtime/orchestrator/frontend/benchmark/measure.c -o "$out/measure"
g="${GHC:-ghc}"
compile() {
 "$g" -O2 -Wall -hide-all-packages -package base -i"$root/runtime/orchestrator/shadow" -i"$root/compiler/pueir/kernel/src" -i"$root/compiler/pueir/native/circuit" -outputdir "$out/ghc-$(basename "$2")" "$1" -o "$2"
}
compile "$here/Qualify.hs" "$out/qualify" >"$out/compile.log" 2>&1
a=$(sha runtime/orchestrator/shadow/Shadow.hs)
b=$(sha compiler/pueir/native/circuit/Semantics.hs)
c=$(sha "$here/Qualify.hs")
d=$(sha "$here/Entanglement.dx")
printf 'shadow-exact\t%s\n' "$a" >"$out/source-provenance.tsv"
printf 'pueir-numeric\t%s\nghz-fixture\t%s\ndex-native\t%s\n' "$b" "$c" "$d" >>"$out/source-provenance.tsv"
"$out/measure" "$out/reference-time.tsv" "$out/qualify" "$out/circuit" "$a" "$b" "$c"
compile "$here/Laws.hs" "$out/laws" >"$out/laws-compile.log" 2>&1
"$out/laws" > "$out/laws.tsv"
test "$(wc -l < "$out/laws.tsv")" = 20
compile "$here/Emission.hs" "$out/emission" >"$out/emission-compile.log" 2>&1
"$out/emission" "$root/compiler/pueir/kernel/output/demonhole-n1.qasm" "$out/emitted.qasm"
native() { "$out/measure" "$1" timeout 300 "$DEX" --backend llvm --lib-path "$DEX_ROOT/lib" --prelude "$DEX_ROOT/lib/prelude.dx" script "$2"; }
native "$out/bell-time.tsv" "$root/compiler/pueir/closure/dex/bell.dx" > "$out/bell.log" 2>"$out/bell.err"
grep -Fx '> [0.7071068, 0., 0., 0.7071068]' "$out/bell.log"
native "$out/native-time.tsv" "$here/Entanglement.dx" >"$out/native.log" 2>"$out/native.err"
if grep -Ei 'parse error|type error|compiler error|not in scope|^error' "$out/native.log" "$out/native.err" "$out/bell.log" "$out/bell.err"; then exit 1; fi
awk -v digest="$d" -v ref="$out/reference.tsv" -v cand="$out/candidate.tsv" -f "$here/dex-records.awk" "$out/circuit.reference.tsv" "$out/native.log"
test "$(wc -l < "$out/reference.tsv")" = 13
test "$(wc -l < "$out/candidate.tsv")" = 13
printf 'DEX_NATIVE_PAIRS=13\n'
sh runtime/orchestrator/shadow/check.sh >"$out/shadow.log" 2>&1
grep '^CHECKS=56/56$' "$out/shadow.log"
sha256sum "$out/reference.tsv" "$out/candidate.tsv" "$out/laws.tsv"
