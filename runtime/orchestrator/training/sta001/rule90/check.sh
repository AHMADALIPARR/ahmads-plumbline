#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" -eq 1 ] || { echo 'usage: check.sh NEW_OUTPUT_DIR' >&2; exit 2; }
mkdir "$1"
out=$(CDPATH='' cd "$1" && pwd)
here=$(CDPATH='' cd "$(dirname "$0")" && pwd)
root=$(CDPATH='' cd "$here/../../../../../" && pwd)
cd "$root"
mem=runtime/orchestrator/memory
(cd "$mem" && sha256sum -c source.sha256)
"${GHC:-ghc}" -O2 -Wall -Werror -hide-all-packages -package base -i"$mem" -outputdir "$out/ghc" -o "$out/model" "$here/Temporal90.hs"
"${CC:-cc}" -O2 -Wall -Wextra -Werror runtime/orchestrator/frontend/benchmark/measure.c -o "$out/measure"
"$out/measure" "$out/haskell-time.tsv" "$out/model" >"$out/haskell.tsv"
"$out/measure" "$out/lisp-time.tsv" "${SBCL:-sbcl}" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/temporal90.lisp" >"$out/lisp.tsv"
cmp "$out/haskell.tsv" "$out/lisp.tsv"
awk -F '\t' '{n[$1]++} END{if(n["INDUCED"]!=1||n["ORBIT"]!=510||n["REPLAY"]!=16830||n["COMPOSE"]!=2040||n["JUMP"]!=1530||n["NONINVERTIBLE"]!=8)exit 1;for(k in n)print k "\t" n[k]}' "$out/haskell.tsv" | sort >"$out/counts.tsv"
printf 'method\tticks\tencoded_bits\ttrial\telapsed_ns\tpeak_rss_kib\n' >"$out/benchmark.tsv"
for ticks in 32 128 512; do
 case "$ticks" in 32) bits=6;;128) bits=8;;512) bits=10;;esac
 for trial in 1 2 3; do
  for method in direct sequential; do
   "$out/measure" "$out/time" "$out/model" "bench-$method" "$ticks" >"$out/$method.tsv"
   printf '%s\t%s\t%s\t%s\t%s\n' "$method" "$ticks" "$bits" "$trial" "$(cat "$out/time")" >>"$out/benchmark.tsv"
  done
  cmp "$out/direct.tsv" "$out/sequential.tsv"
 done
done
if "$out/model" bench-direct -1 >"$out/negative.log" 2>&1; then exit 1; else echo 'NEGATIVE_TICK_REJECTED=1'; fi
: "${DEX:?qualified native Dex required}" "${DEX_ROOT:?pinned Dex source required}" "${DEX_SHA256:?qualified executable hash required}"
printf '%s  %s\n' "$DEX_SHA256" "$DEX" | sha256sum -c -
printf "%s  %s\n" 2aad34b8f9989a9a70822b533b955fa687ede099cf85783a7583bd8d9796822d "$DEX_ROOT/src/lib/dexrt.bc" | sha256sum -c -
: "${DEX_UPSTREAM_MANIFEST:?pinned upstream source manifest required}"
(cd "$DEX_ROOT" && sha256sum -c "$DEX_UPSTREAM_MANIFEST") >"$out/dex-source-check.log"
sed '/^bitList 30/,$d' compiler/pueir/native/dex/CAReconcile.dx >"$out/temporal.dx"
printf "%s\n" 'def temporalAt(n: Nat) -> (Fin 11)=>Bool = applyN (\grid. stepCA(90, grid)) n (initUser())' >>"$out/temporal.dx"
for n in 0 1 2 5 16 31; do
 printf 'temporalAt(%s)\n' "$n" >> "$out/temporal.dx"
done
export dex_datadir="$DEX_ROOT" DEX_ALLOW_CONTRACTIONS=0 LC_ALL=C.UTF-8
"$out/measure" "$out/dex-time.tsv" timeout "${DEX_TIMEOUT:-600}" "$DEX" --backend llvm --lib-path "$DEX_ROOT/lib" --prelude "$DEX_ROOT/lib/prelude.dx" script "$out/temporal.dx" >"$out/dex.log" 2>"$out/dex.err"
if grep -Ei 'parse error|type error|compiler error|not in scope|^error' "$out/dex.log" "$out/dex.err"; then exit 1; fi
grep '^> ' "$out/dex.log" | sed 's/True/1/g;s/False/0/g;s/[^01]//g' >"$out/dex.tsv"
"$out/model" dex-reference >"$out/dex-reference.tsv"
cmp "$out/dex.tsv" "$out/dex-reference.tsv"
printf 'DEX_RING_REPLAY\t6\n' >>"$out/counts.tsv"
cat "$out/counts.tsv"
