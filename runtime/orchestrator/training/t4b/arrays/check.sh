#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" = 1 ] || { echo 'usage: check.sh NEW_OUTPUT_DIR' >&2; exit 2; }
mkdir "$1"
out=$(CDPATH='' cd -- "$1" && pwd)
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH='' cd -- "$here/../../../../.." && pwd)
cd "$root"
: "${DEX:?qualified native Dex executable required}"
: "${DEX_ROOT:?pinned Dex source lib/prelude directory required}"
: "${DEX_SHA256:?qualified executable SHA256 required}"
printf '%s  %s\n' "$DEX_SHA256" "$DEX" | sha256sum -c -
sha256sum -c array/dex/validation/source.sha256 >&2
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$out/cache}"
export dex_datadir="$DEX_ROOT" DEX_ALLOW_CONTRACTIONS=0 LC_ALL=C.UTF-8
"${CC:-cc}" -O2 -Wall -Wextra -Werror runtime/orchestrator/frontend/benchmark/measure.c -o "$out/measure"
"${GHC:-ghc}" -O1 -Wall -outputdir "$out/ghc" -icompiler/pueir/kernel/src "$here/Reference.hs" -o "$out/qualify" >"$out/ghc.log" 2>&1
ref_sha=$(sha256sum "$here/Reference.hs" | cut -d ' ' -f 1)
dex_sha=$(sha256sum "$here/APL.dx" | cut -d ' ' -f 1)
printf 'haskell-exact\t%s\ndex-llvm\t%s\n' "$ref_sha" "$dex_sha" >"$out/source-provenance.tsv"
"$out/measure" "$out/reference-time.tsv" "$out/qualify" --expected "$out/reference.tsv" "$ref_sha"
"$out/measure" "$out/native-time.tsv" timeout "${DEX_TIMEOUT:-600}" "$DEX" --backend llvm --lib-path "$DEX_ROOT/lib" --prelude "$DEX_ROOT/lib/prelude.dx" script "$here/APL.dx" >"$out/native.log" 2>"$out/native.err"
if grep -Ei 'parse error|type error|compiler error|not in scope|^error' "$out/native.log" "$out/native.err"; then exit 1; fi
"$out/measure" "$out/match-time.tsv" "$out/qualify" "$out/native.log" "$out/reference.tsv" "$out/candidate.tsv" "$ref_sha" "$dex_sha"
sha256sum "$out/reference.tsv" "$out/candidate.tsv" "$out/native.log"
# Native shape-negative uses exactly the checked fixture definitions.
sed '/^outerSubtract(xs(),ys())/,$d' "$here/APL.dx" >"$out/shape-reject.dx"
printf '%s\n' 'compose23(a23(),b32())' 'compose23(a23(),a23())' >>"$out/shape-reject.dx"
rc=0
"$out/measure" "$out/shape-time.tsv" timeout "${DEX_TIMEOUT:-600}" "$DEX" --backend llvm --lib-path "$DEX_ROOT/lib" --prelude "$DEX_ROOT/lib/prelude.dx" script "$out/shape-reject.dx" >"$out/shape-reject.log" 2>"$out/shape-reject.err" || rc=$?
printf '%s\n' "$rc" >"$out/shape-reject.exit"
[ "$rc" = 0 ] || [ "$rc" = 1 ]
test ! -s "$out/shape-reject.err"
test "$(grep -c '^> ' "$out/shape-reject.log")" = 4
grep -Fx '> [[22., 28.], [49., 64.]]' "$out/shape-reject.log"
grep -Eq '^> Type error:' "$out/shape-reject.log"
grep -Fx '> Expected: ((Fin 3) => (Fin 2) => Float32)' "$out/shape-reject.log"
grep -Fx '> Actual: ((Fin 2) => (Fin 3) => Float32)' "$out/shape-reject.log"
printf 'NATIVE_INCOMPATIBLE_SHAPE_REJECTED=1\n'
