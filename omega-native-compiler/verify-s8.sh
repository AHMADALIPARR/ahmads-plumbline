#!/bin/bash
# Omega S8 verification: GHC build (-Wall, 0 warnings) of
# OmegaQuantum.hs + OmegaQuantumDriver.hs, Liquid on
# OmegaQuantum.hs, then the driver (55 checks, exit 0 only
# if all pass). Exits 0 only if every step passes.
set -u
cd "$(dirname "$0")"

GOAL=~/workspace/goals/ahmad-s-plumbline-native-symbolic-engine-recovery-2
GHC=/home/hatch/.ghcup/bin/ghc-8.10.7
LIQ=/home/hatch/.cabal/store/ghc-8.10.7/liquidhaskell-0.8.10.7.1-e-liquid-89317a4758961f36a70b552c5b963df6325f2b783d1c4104d942f4121898fb1d/bin/liquid
FP="$GOAL/sedp-006-execution/liquid/liquid-fixpoint-0.8.10.7/dist-newstyle/build/x86_64-linux/ghc-8.10.7/liquid-fixpoint-0.8.10.7/x/fixpoint/build/fixpoint"

export LANG=C.utf8 LC_ALL=C.utf8 TMPDIR=/home/hatch/tmp
export PATH="$FP:$PATH"
mkdir -p build-s8

FAIL=0
note() { echo "== $1 =="; }

note "1. GHC build (-Wall, 0 warnings)"
GHC_OUT=$("$GHC" --make -Wall -O2 -hide-all-packages -package base \
  -i. -i"$GOAL/sedp-006-execution/omega-acceptance" \
  -i"$GOAL/sovereign-utqc/hs" -i"$GOAL/sedp-006-execution/errant-ggml" \
  -i/home/hatch/tmp/pr5/pueir/common/src \
  -i/home/hatch/tmp/pr5/pueir/native/circuit \
  -hidir build-s8 -odir build-s8 -o build-s8/omega-quantum-driver OmegaQuantumDriver.hs 2>&1)
GHC_EXIT=$?
echo "$GHC_OUT" | tail -3
if [ "$GHC_EXIT" -ne 0 ]; then echo "FAIL: GHC build exit $GHC_EXIT"; FAIL=1; fi
if echo "$GHC_OUT" | grep -qi "warning:"; then echo "FAIL: GHC warnings present"; FAIL=1; else echo "GHC: 0 warnings"; fi

note "2. Liquid on OmegaQuantum.hs (expect SAFE)"
# --no-termination: Liquid's default termination obligations
# fail on the FROZEN imported SExpr.hs (its tokenize /
# parseList / printSExpr recursion), which this stage may
# not modify. Termination of imported frozen code is out of
# scope; the refinement annotations in OmegaQuantum.hs
# itself are still checked (see the evidence file).
"$LIQ" --no-termination --ghc-option=-hide-all-packages --ghc-option=-package --ghc-option=base \
  --ghc-option=-i. \
  --ghc-option=-i"$GOAL/sedp-006-execution/omega-acceptance" \
  --ghc-option=-i"$GOAL/sovereign-utqc/hs" \
  --ghc-option=-i"$GOAL/sedp-006-execution/errant-ggml" \
  --ghc-option=-i/home/hatch/tmp/pr5/pueir/common/src \
  --ghc-option=-i/home/hatch/tmp/pr5/pueir/native/circuit \
  --ghc-option=-ibuild-s8 \
  OmegaQuantum.hs > /tmp/s8-liquid.log 2>&1
LIQ_EXIT=$?
grep -E "LIQUID: (SAFE|UNSAFE|ERROR)" /tmp/s8-liquid.log || true
if [ "$LIQ_EXIT" -ne 0 ] || ! grep -q "LIQUID: SAFE" /tmp/s8-liquid.log; then
  echo "FAIL: OmegaQuantum.hs not LIQUID: SAFE"; FAIL=1
fi

note "3. Driver (expect 55/55, exit 0)"
./build-s8/omega-quantum-driver > /tmp/s8-driver.log 2>&1
DRV_EXIT=$?
tail -n 6 /tmp/s8-driver.log
if [ "$DRV_EXIT" -ne 0 ]; then echo "FAIL: driver exit $DRV_EXIT"; FAIL=1; fi

echo ""
if [ "$FAIL" -eq 0 ]; then
  echo "OMEGA S8 VERIFY: ALL PASS"
  exit 0
else
  echo "OMEGA S8 VERIFY: FAILURES PRESENT"
  exit 1
fi
