#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" = 1 ] || { echo 'usage: check.sh NEW_OUTPUT_DIR' >&2; exit 2; }
mkdir "$1"; out=$(CDPATH='' cd "$1" && pwd)
here=$(CDPATH='' cd "$(dirname "$0")" && pwd)
root=$(CDPATH='' cd "$here/../../../../.." && pwd)
cd "$root"
mem=runtime/orchestrator/memory; prior=runtime/orchestrator/training/sta001/rule90
(cd "$mem" && sha256sum -c source.sha256)
"${GHC:-ghc}" -O2 -Wall -Werror -hide-all-packages -package base -i"$mem" -i"$prior" -outputdir "$out/ghc" -main-is Scaling90 -o "$out/model" "$here/Scaling90.hs" "$prior/Temporal90.hs"
"${CC:-cc}" -O2 -Wall -Wextra -Werror runtime/orchestrator/frontend/benchmark/measure.c -o "$out/measure"
"$out/model" >"$out/haskell.tsv"
"${SBCL:-sbcl}" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$prior/temporal90.lisp" --load "$here/scaling90.lisp" >"$out/lisp-full.tsv"
# Preserve original STA001 replay; only select new scaling records, not timing.
test "$(wc -l <"$out/lisp-full.tsv")" = 20973
tail -54 "$out/lisp-full.tsv" >"$out/lisp.tsv"
cmp "$out/haskell.tsv" "$out/lisp.tsv"
test "$(wc -l <"$out/haskell.tsv")" = 54
: "${DEX:?qualified native Dex required}" "${DEX_ROOT:?pinned Dex source required}" "${DEX_SHA256:?qualified binary hash required}" "${DEX_UPSTREAM_MANIFEST:?pinned source manifest required}" "${DEX_CACHE_SEED:?pinned prelude cache required}"
printf '%s  %s\n' "$DEX_SHA256" "$DEX" | sha256sum -c -
printf '%s  %s\n' 2aad34b8f9989a9a70822b533b955fa687ede099cf85783a7583bd8d9796822d "$DEX_ROOT/src/lib/dexrt.bc" | sha256sum -c -
(cd "$DEX_ROOT" && sha256sum -c "$DEX_UPSTREAM_MANIFEST") >"$out/dex-source-check.log"
sed '/^bitList 30/,$d' compiler/pueir/native/dex/CAReconcile.dx >"$out/direct.dx"
cat "$here/dex-direct.dx" >>"$out/direct.dx"
for b in 0 1 8 16 51 128 512 2048 4096; do
 for form in sparse dense; do printf 'directTicks(%s(%s))\n' "$form" "$b" >>"$out/direct.dx"; done
done
export dex_datadir="$DEX_ROOT" DEX_ALLOW_CONTRACTIONS=0 LC_ALL=C.UTF-8
# A fresh cache copy isolates compiler writes and preserves qualified prelude.
mkdir "$out/cache"; cp -R "$DEX_CACHE_SEED/dex" "$out/cache/"
export XDG_CACHE_HOME="$out/cache"
for trial in 1 2; do
 "$out/measure" "$out/dex-time-$trial.tsv" timeout "${DEX_TIMEOUT:-600}" "$DEX" --backend llvm --lib-path "$DEX_ROOT/lib" --prelude "$DEX_ROOT/lib/prelude.dx" script "$out/direct.dx" >"$out/dex-$trial.log" 2>"$out/dex-$trial.err"
 if grep -Ei 'parse error|type error|compiler error|name error|not in scope|^error' "$out/dex-$trial.log" "$out/dex-$trial.err"; then exit 1; fi
 grep '^> ' "$out/dex-$trial.log" | sed 's/True/1/g;s/False/0/g;s/[^01]//g' >"$out/dex-$trial.tsv"
done
awk -F '\t' '$1==11{print $7}' "$out/haskell.tsv" >"$out/dex-reference.tsv"
test "$(wc -l <"$out/dex-reference.tsv")" = 18
cmp "$out/dex-1.tsv" "$out/dex-reference.tsv"
cmp "$out/dex-2.tsv" "$out/dex-reference.tsv"
printf 'width\tbits\tform\ttrial\telapsed_ns\tchecksum\n' >"$out/warm.tsv"
"$out/model" warm >>"$out/warm.tsv"
printf 'width\tbits\tform\ttrial\telapsed_ns\tpeak_rss_kib\tchecksum\n' >"$out/cold.tsv"
for w in 257 1021; do
 for b in 51 128 512 2048 4096; do
  for form in sparse dense; do
   for trial in 1 2 3; do
    "$out/measure" "$out/cold-time" "$out/model" cold "$w" "$b" "$form" "$trial" >"$out/cold-result"
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$w" "$b" "$form" "$trial" "$(cat "$out/cold-time")" "$(cat "$out/cold-result")" >>"$out/cold.tsv"
   done
  done
 done
done
awk -F '\t' 'NR==FNR{if(FNR>1)warm[$1 FS $2 FS $3 FS $4]=$6;next}FNR>1{if(warm[$1 FS $2 FS $3 FS $4]!=$7)exit 1;n++}END{if(n!=60)exit 1}' "$out/warm.tsv" "$out/cold.tsv"
sh "$here/bounded.sh" "$out"
printf 'HAS_LISP_POLYNOMIAL_PARITY\t54\nEXACT_ORBIT_PARITY\t18\nBOUNDED_SEQUENTIAL_PARITY\t18\nDEX_DIRECT_PARITY\t18\nDEX_NATIVE_REPLAY\t2\nWARM_SAMPLES\t100\nCOLD_SAMPLES\t60\nBOUNDED_EXACT_PAIRS\t9\nBOUNDED_WARM_SAMPLES\t18\nBOUNDED_COLD_SAMPLES\t18\n' >"$out/counts.tsv"
# Deterministic evidence is independent from timing.
(cd "$root" && sha256sum "$prior/Temporal90.hs" "$prior/temporal90.lisp" "$mem/EpisodicMemoryEngine.hs" "$mem/episodic-memory-engine.lisp" compiler/pueir/native/dex/CAReconcile.dx) >"$out/inherited-sources.sha256"
cat "$out/counts.tsv"
