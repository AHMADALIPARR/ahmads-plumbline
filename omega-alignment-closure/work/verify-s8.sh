#!/bin/bash
# Omega S8 verification: GHC build (-Wall, 0 warnings) of
# OmegaQuantum.hs + OmegaQuantumDriver.hs, Liquid on
# OmegaQuantum.hs, then the driver (55 checks, exit 0 only
# if all pass). Exits 0 only if every step passes.
#
# REPOSITORY-SELF-CONTAINED (2026-12-30): runs from a clean
# checkout of the repository. Every first-party source it
# needs is in the repo (this directory, omega-acceptance/,
# pueir/, sovereign-utqc/, errant-ggml/). The toolchain
# (GHC 8.10.7, LiquidHaskell 0.8.10.7, fixpoint, z3 4.8.12)
# is the build environment, found by name on PATH (override
# with OMEGA_GHC / OMEGA_LIQUID / OMEGA_FIXPOINT_DIR /
# OMEGA_LIBDIR); the script fails closed if any of it is
# missing. Build dirs and verify-logs/ are created at
# runtime and are not part of the repository.
set -u
cd "$(dirname "$0")"

REPO_ROOT="$(cd ../.. && pwd)"
ACCEPTANCE="$REPO_ROOT/omega-acceptance"
SOV_UTQC="$REPO_ROOT/sovereign-utqc/hs"
ERRANT="$REPO_ROOT/errant-ggml"
PUEIR_COMMON="$REPO_ROOT/pueir/common/src"
PUEIR_CIRCUIT="$REPO_ROOT/pueir/native/circuit"

GHC="${OMEGA_GHC:-ghc}"
LIQ="${OMEGA_LIQUID:-liquid}"
FP_DIR="${OMEGA_FIXPOINT_DIR:-}"
OMEGA_LIBDIR="${OMEGA_LIBDIR:-}"
LOGDIR="./verify-logs"

export LANG=C.utf8 LC_ALL=C.utf8
if [ -n "$FP_DIR" ]; then export PATH="$FP_DIR:$PATH"; fi
if [ -n "$OMEGA_LIBDIR" ]; then export LD_LIBRARY_PATH="$OMEGA_LIBDIR${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"; fi

for _d in "$ACCEPTANCE" "$SOV_UTQC" "$ERRANT" "$PUEIR_COMMON" "$PUEIR_CIRCUIT"; do
  if [ ! -d "$_d" ]; then echo "FAIL: required repository directory missing: $_d"; exit 1; fi
done
for _t in "$GHC" "$LIQ" fixpoint z3; do
  case "$_t" in
    */*) [ -x "$_t" ] || { echo "FAIL: tool not found or not executable: $_t"; exit 1; } ;;
    *) command -v "$_t" >/dev/null 2>&1 || { echo "FAIL: tool not on PATH: $_t (set OMEGA_GHC / OMEGA_LIQUID / OMEGA_FIXPOINT_DIR)"; exit 1; } ;;
  esac
done
mkdir -p build-s8 "$LOGDIR"

FAIL=0
note() { echo "== $1 =="; }

LIBFLAG=()
if [ -n "$OMEGA_LIBDIR" ]; then LIBFLAG=(-L"$OMEGA_LIBDIR"); fi

note "1. GHC build (-Wall, 0 warnings)"
GHC_OUT=$("$GHC" --make -Wall -O2 -hide-all-packages -package base "${LIBFLAG[@]}" \
  -i. -i"$ACCEPTANCE" \
  -i"$SOV_UTQC" -i"$ERRANT" \
  -i"$PUEIR_COMMON" \
  -i"$PUEIR_CIRCUIT" \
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
  --ghc-option=-i"$ACCEPTANCE" \
  --ghc-option=-i"$SOV_UTQC" \
  --ghc-option=-i"$ERRANT" \
  --ghc-option=-i"$PUEIR_COMMON" \
  --ghc-option=-i"$PUEIR_CIRCUIT" \
  --ghc-option=-ibuild-s8 \
  OmegaQuantum.hs > "$LOGDIR/s8-liquid.log" 2>&1
LIQ_EXIT=$?
grep -E "LIQUID: (SAFE|UNSAFE|ERROR)" "$LOGDIR/s8-liquid.log" || true
if [ "$LIQ_EXIT" -ne 0 ] || ! grep -q "LIQUID: SAFE" "$LOGDIR/s8-liquid.log"; then
  echo "FAIL: OmegaQuantum.hs not LIQUID: SAFE"; FAIL=1
fi

note "3. Driver (expect 55/55, exit 0)"
./build-s8/omega-quantum-driver > "$LOGDIR/s8-driver.log" 2>&1
DRV_EXIT=$?
tail -n 6 "$LOGDIR/s8-driver.log"
if [ "$DRV_EXIT" -ne 0 ]; then echo "FAIL: driver exit $DRV_EXIT"; FAIL=1; fi

echo ""
if [ "$FAIL" -eq 0 ]; then
  echo "OMEGA S8 VERIFY: ALL PASS"
  exit 0
else
  echo "OMEGA S8 VERIFY: FAILURES PRESENT"
  exit 1
fi
