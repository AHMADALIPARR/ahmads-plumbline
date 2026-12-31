#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
cd "$root"
r=runtime/orchestrator/resonance; ghc_bin=${GHC:-ghc}
command -v "$ghc_bin" >/dev/null
[ "$#" -eq 1 ] || { echo "usage: $0 NEW_OUTPUT_DIR"; exit 2; }
mkdir "$1"; out=$(CDPATH= cd -- "$1" && pwd)
"$ghc_bin" --version
"$ghc_bin" --make -O2 -Wall -hide-all-packages -package base \
    -iarray/dex/validation/coverage -icompiler/pueir/kernel/src -icompiler/pueir/native/circuit \
    -iverify/refinement -iruntime/orchestrator/shadow -outputdir "$out/hs-build" \
    -main-is GenerationReference -o "$out/reference" "$r/generation/GenerationReference.hs" array/dex/validation/coverage/Coverage.hs
make -C "$r" BUILD="$out/native" generation-check test
"$out/reference" cooling > "$out/cooling-hs.tsv"
"$out/native/generation-check" cooling > "$out/cooling-c.tsv"
cmp "$out/cooling-hs.tsv" "$out/cooling-c.tsv"
echo "COOLING_EXACT_ROWS=$(wc -l < "$out/cooling-c.tsv")"
"$out/reference" frustration > "$out/frustration-hs.tsv"
"$out/native/generation-check" frustration > "$out/frustration-c.tsv"
cmp "$out/frustration-hs.tsv" "$out/frustration-c.tsv"
echo "FRUSTRATION_ROWS=$(wc -l < "$out/frustration-c.tsv")"
sh runtime/orchestrator/shadow/check.sh > "$out/shadow-check.log"
grep -x 'CHECKS=56/56' "$out/shadow-check.log"
"$out/reference" shadow quantum/qasm/shadow_operator.qasm > "$out/shadow-receipt.txt"
"$out/reference" cases > "$out/cases.tsv"
"$out/native/generation-check" "$out/cases.tsv" "$out/shadow-receipt.txt" "$(sha256sum "$out/shadow-receipt.txt" | cut -d' ' -f1)"
# The existing pinned native Dex gate is the independent runtime;
# no replacement rule kernel is built here.
: "${DEX:?verified native Dex required}" "${DEX_ROOT:?pinned Dex source required}" "${DEX_SHA256:?verified Dex hash required}"
: "${XDG_CACHE_HOME:=$out/dex-cache}"
export XDG_CACHE_HOME
mkdir -p "$XDG_CACHE_HOME"
printf "%s  %s\n" 2aad34b8f9989a9a70822b533b955fa687ede099cf85783a7583bd8d9796822d "$DEX_ROOT/src/lib/dexrt.bc" | sha256sum -c -
sh array/dex/validation/dex-native/check.sh "$out/dex"
"$out/reference" verify-dex "$out/dex"
sed '/^bitList 30/,$d' compiler/pueir/native/dex/CAReconcile.dx > "$out/AllRules.dx"
printf "%s\n" 'for r:(Fin 256). bitList (ordinal r)' >> "$out/AllRules.dx"
LC_ALL=C.UTF-8 DEX_ALLOW_CONTRACTIONS=0 dex_datadir="$DEX_ROOT" timeout 180 "$DEX" --backend llvm --lib-path "$DEX_ROOT/lib" --prelude "$DEX_ROOT/lib/prelude.dx" script "$out/AllRules.dx" > "$out/AllRules.out"
grep "^> " "$out/AllRules.out" | grep -oE "True|False" | sed "s/True/1/;s/False/0/" | tr -d "\n" > "$out/AllRules.bits"
awk -F "\t" '$1~/^local-rule-/{printf "%s",$6}' "$out/cases.tsv" > "$out/AllRules.haskell.bits"
cmp "$out/AllRules.bits" "$out/AllRules.haskell.bits"
[ "$(wc -c < "$out/AllRules.bits")" -eq 2048 ]
echo "DEX_ALL_ECA_LOCAL_BITS=2048/2048"
echo 'GENERATION_RESEARCH_GATE=PASS'
echo 'PRODUCTION_G7=UNSEALED'
