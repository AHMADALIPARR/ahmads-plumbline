#!/bin/bash
# Omega native compiler integration verification: GHC build
# (-Wall, 0 warnings) of NativeCompiler + driver, Liquid on
# the frozen acceptance theorems (re-verified) + the modified
# S12 module + the integration module, the integration driver
# (12-stage pipeline, seals, failure injection, determinism),
# the S12 stage driver (regression after the OmegaPaper
# extension), and the Quipper consumer demo (regression).
# Exits 0 only if every step passes.
#
# Toolchain notes (recorded, not hidden):
# - Z3 4.8.12 is Liquid's SMT solver. A VM replacement wiped
#   the apt-installed z3; it was restored from the local apt
#   cache (z3_4.8.12-3.1build1_amd64.deb, dpkg -i, exit 0),
#   the same version previously authorized and installed.
#   `z3 --version` must print 4.8.12 or the Liquid steps fail.
# - libgmp.so (the linker/runtime name) is absent; only
#   libgmp.so.10 exists. /home/hatch/tmp/lib/libgmp.so is a
#   symlink to it (created 2026-12-30). GHC links with
#   -L/home/hatch/tmp/lib; liquid runs with
#   LD_LIBRARY_PATH=/home/hatch/tmp/lib.
set -u
cd "$(dirname "$0")"

GOAL=~/workspace/goals/ahmad-s-plumbline-native-symbolic-engine-recovery-2
GHC=/home/hatch/.ghcup/bin/ghc-8.10.7
LIQ=/home/hatch/.cabal/store/ghc-8.10.7/liquidhaskell-0.8.10.7.1-e-liquid-89317a4758961f36a70b552c5b963df6325f2b783d1c4104d942f4121898fb1d/bin/liquid
FP="$GOAL/sedp-006-execution/liquid/liquid-fixpoint-0.8.10.7/dist-newstyle/build/x86_64-linux/ghc-8.10.7/liquid-fixpoint-0.8.10.7/x/fixpoint/build/fixpoint"

export LANG=C.utf8 LC_ALL=C.utf8 TMPDIR=/home/hatch/tmp LD_LIBRARY_PATH=/home/hatch/tmp/lib
export PATH="$FP:$PATH"
mkdir -p build-int build-s12 build

FAIL=0
note() { echo "== $1 =="; }

GHC_FLAGS=(--make -Wall -O2 -hide-all-packages -package base -L/home/hatch/tmp/lib
  -i. -i"$GOAL/sedp-006-execution/omega-acceptance"
  -i"$GOAL/sovereign-utqc/hs" -i"$GOAL/sedp-006-execution/errant-ggml"
  -i/home/hatch/tmp/pr5/pueir/common/src
  -i/home/hatch/tmp/pr5/pueir/native/circuit)
LIQ_FLAGS=(--ghc-option=-hide-all-packages --ghc-option=-package --ghc-option=base
  --ghc-option=-i. --ghc-option=-i"$GOAL/sedp-006-execution/omega-acceptance"
  --ghc-option=-i"$GOAL/sovereign-utqc/hs" --ghc-option=-i"$GOAL/sedp-006-execution/errant-ggml"
  --ghc-option=-i/home/hatch/tmp/pr5/pueir/common/src
  --ghc-option=-i/home/hatch/tmp/pr5/pueir/native/circuit
  --ghc-option=-ibuild-int)

note "0. Toolchain: z3 present"
Z3V=$(z3 --version 2>&1 || true)
echo "z3: $Z3V"
case "$Z3V" in
  "Z3 version 4.8.12"*) echo "z3 4.8.12 OK" ;;
  *) echo "FAIL: z3 4.8.12 not available"; FAIL=1 ;;
esac

note "1. GHC build (-Wall, 0 warnings): NativeCompiler + driver"
GHC_OUT=$("$GHC" "${GHC_FLAGS[@]}" -hidir build-int -odir build-int -o build-int/native-compiler-driver NativeCompilerDriver.hs 2>&1)
GHC_EXIT=$?
echo "$GHC_OUT" | tail -3
if [ "$GHC_EXIT" -ne 0 ]; then echo "FAIL: GHC build exit $GHC_EXIT"; FAIL=1; fi
if echo "$GHC_OUT" | grep -qi "warning:"; then echo "FAIL: GHC warnings present"; FAIL=1; else echo "GHC: 0 warnings"; fi

note "2. Liquid on frozen OmegaNonRecursive (core + release theorems; expect SAFE 3)"
( cd "$GOAL/sedp-006-execution/omega-acceptance" && "$LIQ" --ghc-option=-hide-all-packages --ghc-option=-package --ghc-option=base OmegaNonRecursive.hs > /tmp/int-liq-nonrec.log 2>&1 )
LIQ1_EXIT=$?
grep -E "LIQUID: (SAFE|UNSAFE|ERROR)" /tmp/int-liq-nonrec.log || true
if [ "$LIQ1_EXIT" -ne 0 ] || ! grep -q "LIQUID: SAFE" /tmp/int-liq-nonrec.log; then echo "FAIL: OmegaNonRecursive not LIQUID: SAFE"; FAIL=1; fi

note "3. Liquid on OmegaPaper (modified; expect SAFE 114)"
"$LIQ" --no-termination "${LIQ_FLAGS[@]}" OmegaPaper.hs > /tmp/int-liq-paper.log 2>&1
LIQ2_EXIT=$?
grep -E "LIQUID: (SAFE|UNSAFE|ERROR)" /tmp/int-liq-paper.log || true
if [ "$LIQ2_EXIT" -ne 0 ] || ! grep -q "LIQUID: SAFE" /tmp/int-liq-paper.log; then echo "FAIL: OmegaPaper not LIQUID: SAFE"; FAIL=1; fi

note "4. Liquid on NativeCompiler (module-only; expect SAFE)"
"$LIQ" --no-termination --no-check-imports "${LIQ_FLAGS[@]}" NativeCompiler.hs > /tmp/int-liq-native.log 2>&1
LIQ3_EXIT=$?
grep -E "LIQUID: (SAFE|UNSAFE|ERROR)" /tmp/int-liq-native.log || true
if [ "$LIQ3_EXIT" -ne 0 ] || ! grep -q "LIQUID: SAFE" /tmp/int-liq-native.log; then echo "FAIL: NativeCompiler not LIQUID: SAFE"; FAIL=1; fi

note "5. Integration driver (12-stage pipeline, seals, failure injection, determinism)"
./build-int/native-compiler-driver > /tmp/int-driver.log 2>&1
DRV_EXIT=$?
tail -n 3 /tmp/int-driver.log
if [ "$DRV_EXIT" -ne 0 ]; then echo "FAIL: integration driver exit $DRV_EXIT"; FAIL=1; fi

note "6. S12 stage driver regression (expect 31/31)"
"$GHC" "${GHC_FLAGS[@]}" -hidir build-s12 -odir build-s12 -o build-s12/omega-paper-driver OmegaPaperDriver.hs > /tmp/int-s12-build.log 2>&1
if [ "$?" -ne 0 ]; then echo "FAIL: S12 driver build"; tail -n 5 /tmp/int-s12-build.log; FAIL=1; fi
./build-s12/omega-paper-driver > /tmp/int-s12-driver.log 2>&1
S12_EXIT=$?
tail -n 2 /tmp/int-s12-driver.log
if [ "$S12_EXIT" -ne 0 ]; then echo "FAIL: S12 driver exit $S12_EXIT"; FAIL=1; fi

note "7. Quipper consumer demo regression (expect 9/9)"
"$GHC" "${GHC_FLAGS[@]}" -hidir build -odir build -o build/consumer-demo ConsumerDemo.hs > /tmp/int-consumer-build.log 2>&1
if [ "$?" -ne 0 ]; then echo "FAIL: consumer demo build"; tail -n 5 /tmp/int-consumer-build.log; FAIL=1; fi
./build/consumer-demo > /tmp/int-consumer.log 2>&1
CON_EXIT=$?
tail -n 1 /tmp/int-consumer.log
if [ "$CON_EXIT" -ne 0 ]; then echo "FAIL: consumer demo exit $CON_EXIT"; FAIL=1; fi

echo ""
if [ "$FAIL" -eq 0 ]; then
  echo "OMEGA NATIVE COMPILER INTEGRATION VERIFY: ALL PASS"
  exit 0
else
  echo "OMEGA NATIVE COMPILER INTEGRATION VERIFY: FAILURES PRESENT"
  exit 1
fi
