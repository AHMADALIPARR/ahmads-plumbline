#!/bin/sh
# PUEIR-003 build and execution (repo layout).
# 1. Clean replay of the preserved PUEIR-001 kernel (no cached .o).
# 2. Build the PUEIR-003 harness (base only, reuses the PUEIR-001
#    kernel and the SEDP-002 Sha256 via include paths, no copies).
# 3. Run the harness (writes Dex scripts, N=2 frame, phase1.txt).
# 4. Run the native Dex compiler on the six canonical scripts.
# 5. Run the Go verifier on the N=2 frame.
# 6. Check Dex + Go results and write output/report.txt.
# No Python, no subagents, no cron, no repo edits.
#
# Toolchains: GHC 8.10.7 (GHC env var, default ghcup path),
# Go 1.22 (go on PATH), Dex executable (DEX env var; default is the
# path in the author's isolated workspace — set DEX to your own
# stack-built dex 0.1.0.0 binary).
set -u
GHC="${GHC:-$HOME/.ghcup/ghc/8.10.7/bin/ghc}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
P1="$ROOT/kernel"
P3="$(cd "$(dirname "$0")" && pwd)"
DEX="${DEX:-$HOME/workspace/goals/ahmad-s-plumbline-native-symbolic-engine-recovery-2/sedp-006-execution/dex/dex-lang-main/.stack-work/dist/x86_64-linux/ghc-8.10.7/build/dex/dex}"

echo "=== 1. clean replay of PUEIR-001 kernel ==="
cd "$P1" || exit 1
find src -name "*.o" -o -name "*.hi" | xargs rm -f 2>/dev/null
sh build.sh > "$P3/output/pueir-001-replay.log" 2>&1
echo "pueir-001 replay exit: $?"
tail -n 3 "$P3/output/pueir-001-replay.log"

echo "=== 2. build PUEIR-003 harness ==="
cd "$P3" || exit 1
mkdir -p output dex dex-out
"$GHC" -Wall -O2 -isrc -i"$P1/src" -i"$ROOT/common/src" src/Main.hs -o pueir-003 2>&1 | tee output/build.log
echo "pueir-003 build exit: $?"

echo "=== 3. run harness (writes Dex scripts, N=2 frame) ==="
./pueir-003 2>&1 | tee output/run.log
echo "pueir-003 run exit: $?"

echo "=== 4. native Dex on the six canonical scripts ==="
for name in rule90 rule30 compose kronecker bell life; do
  timeout 180 "$DEX" script "dex/$name.dx" > "dex-out/$name.out" 2> "dex-out/$name.err"
  echo "dex $name exit: $?"
done

echo "=== 5. Go verifier on the N=2 frame ==="
GO111MODULE=off go run go/Turing.go go/verify2.go output/demonhole-n2.bin --gates output/go-n2-gates.txt --wires output/go-n2-wires.txt > output/go-verify-n2.txt 2> output/go-verify-n2.err
echo "go verify2 exit: $?"
cat output/go-verify-n2.txt

echo "=== 6. check Dex + Go, write report ==="
./pueir-003 --check-dex 2>&1 | tee output/check-dex.log
echo "pueir-003 check-dex exit: $?"
