#!/bin/sh
# Replay the existing signed receipt path without requiring the Dex toolchain.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
cd "$root"
[ "$#" -eq 1 ] || { echo "usage: $0 NEW_OUTPUT_DIR" >&2; exit 2; }
ghc_bin=${GHC:-ghc}
command -v "$ghc_bin" >/dev/null 2>&1 || { echo "BLOCKED: GHC unavailable" >&2; exit 1; }
mkdir "$1"
out=$(CDPATH= cd -- "$1" && pwd)
r=runtime/orchestrator/resonance
sh runtime/orchestrator/shadow/check.sh > "$out/shadow-check.log"
grep -Fx 'CHECKS=56/56' "$out/shadow-check.log"
"$ghc_bin" --make -O2 -Wall -hide-all-packages -package base \
    -iarray/dex/validation/coverage -icompiler/pueir/kernel/src -icompiler/pueir/native/circuit \
    -iverify/refinement -iruntime/orchestrator/shadow -outputdir "$out/hs-build" \
    -main-is GenerationReference -o "$out/reference" "$r/generation/GenerationReference.hs" array/dex/validation/coverage/Coverage.hs
make -C "$r" BUILD="$out/native" generation-check
"$out/reference" shadow quantum/qasm/shadow_operator.qasm > "$out/shadow-receipt.txt"
"$out/reference" cases > "$out/cases.tsv"
"$out/native/generation-check" "$out/cases.tsv" "$out/shadow-receipt.txt" "$(sha256sum "$out/shadow-receipt.txt" | cut -d' ' -f1)" > "$out/orchestrator.log"
cat "$out/orchestrator.log"
grep -Fx 'SIGNED_SHADOW_RECEIPTS=2' "$out/orchestrator.log"
echo 'SHADOW_ORCHESTRATOR_REPLAY=PASS'
echo 'PRODUCTION_G7=UNSEALED'
