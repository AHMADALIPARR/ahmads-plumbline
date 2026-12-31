#!/bin/sh
# PUEIR-003: build native harness, execute Dex examples, verify N=2 frame in Go.
# GHC and DEX may be supplied via environment; default to executables on PATH.
set -eu
GHC="${GHC:-ghc}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
P1="$ROOT/kernel"
P3="$(cd "$(dirname "$0")" && pwd)"
DEX="${DEX:-dex}"

echo "=== 1. clean replay of PUEIR-001 kernel ==="
cd "$P1" || exit 1
find src -name "*.o" -o -name "*.hi" | xargs rm -f 2>/dev/null
sh build.sh > "$P3/output/pueir-001-replay.log" 2>&1
echo "pueir-001 replay exit: $?"
tail -n 3 "$P3/output/pueir-001-replay.log"

echo "=== 2. build PUEIR-003 harness ==="
cd "$P3" || exit 1
mkdir -p output dex dex-out
"$GHC" -Wall -O2 -isrc -i"$P1/src" -i"$ROOT/common/src" src/Main.hs -o pueir-003 > "output/build.log" 2>&1
cat "output/build.log"
echo "pueir-003 build exit: $?"

echo "=== 3. run harness (writes Dex scripts, N=2 frame) ==="
./pueir-003 > "output/run.log" 2>&1
cat "output/run.log"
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
./pueir-003 --check-dex > "output/check-dex.log" 2>&1
cat "output/check-dex.log"
echo "pueir-003 check-dex exit: $?"
