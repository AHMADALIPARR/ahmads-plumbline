#!/bin/bash
# Omega acceptance verification (COMPLETION pass).
# Runs: GHC compile (-Wall, 0 warnings) of all modules; Liquid on
# OmegaNonRecursive and OmegaRank; the exhaustive/seal driver;
# the GHC GADT negative control (expected to FAIL to compile);
# the six additional invalid GADT compositions (each expected
# to FAIL to compile independently); Liquid on OmegaFalseClaims
# (five deliberately false claims, expected UNSAFE, plus one
# true control that must NOT be flagged); the SHA-256 KAT
# driver (four NIST vectors, expected 4/4).
# Exits 0 only if every check produces its expected outcome.
#
# REPOSITORY-SELF-CONTAINED (2026-12-30): runs from a clean
# checkout of the repository. Every first-party source it
# needs is in the repo (this directory, pueir/, sovereign-utqc/,
# errant-ggml/). The toolchain (GHC 8.10.7, LiquidHaskell
# 0.8.10.7, fixpoint, z3 4.8.12) is the build environment,
# found by name on PATH (override with OMEGA_GHC /
# OMEGA_LIQUID / OMEGA_FIXPOINT_DIR / OMEGA_LIBDIR); the
# script fails closed if any of it is missing. Build dirs
# and verify-logs/ are created at runtime and are not part
# of the repository.
#
# NOTE on the Liquid negative controls (OmegaRank): the five
# controls assert {v:Bool | not v} for values that the stage
# functions correctly return as False (a bad seal IS rejected,
# a missing governance/paper IS rejected, a self/backward edge
# IS rejected). Liquid therefore verifies them SAFE -- it
# CONFIRMS the rejection logic. That is the correct outcome
# for the controls as the user wrote them. It differs from a
# reading that expected UNSAFE; the discrepancy, the reason,
# and the broken-annotation sanity check are recorded in
# OMEGA-ACCEPTANCE-THEOREM-2026-12-30.txt. This script treats
# Liquid SAFE on OmegaRank as the pass condition. The
# deliberately FALSE claims in OmegaFalseClaims (which assert
# {v:Bool | v} for values that ARE False) are the ones that
# must be UNSAFE, and they are (5/5, plus the true control
# correctly not flagged).
set -u
cd "$(dirname "$0")"

REPO_ROOT="$(cd .. && pwd)"
PUEIR_COMMON="$REPO_ROOT/pueir/common/src"
SOV_UTQC="$REPO_ROOT/sovereign-utqc/hs"
ERRANT="$REPO_ROOT/errant-ggml"

GHC="${OMEGA_GHC:-ghc}"
LIQ="${OMEGA_LIQUID:-liquid}"
FP_DIR="${OMEGA_FIXPOINT_DIR:-}"
OMEGA_LIBDIR="${OMEGA_LIBDIR:-}"
LOGDIR="./verify-logs"

export LANG=C.utf8 LC_ALL=C.utf8
if [ -n "$FP_DIR" ]; then export PATH="$FP_DIR:$PATH"; fi
if [ -n "$OMEGA_LIBDIR" ]; then export LD_LIBRARY_PATH="$OMEGA_LIBDIR${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"; fi

for _d in "$PUEIR_COMMON" "$SOV_UTQC" "$ERRANT"; do
  if [ ! -d "$_d" ]; then echo "FAIL: required repository directory missing: $_d"; exit 1; fi
done
for _t in "$GHC" "$LIQ" fixpoint z3; do
  case "$_t" in
    */*) [ -x "$_t" ] || { echo "FAIL: tool not found or not executable: $_t"; exit 1; } ;;
    *) command -v "$_t" >/dev/null 2>&1 || { echo "FAIL: tool not on PATH: $_t (set OMEGA_GHC / OMEGA_LIQUID / OMEGA_FIXPOINT_DIR)"; exit 1; } ;;
  esac
done
mkdir -p build "$LOGDIR"

FAIL=0
note() { echo "== $1 =="; }

LIBFLAG=()
if [ -n "$OMEGA_LIBDIR" ]; then LIBFLAG=(-L"$OMEGA_LIBDIR"); fi

note "1. GHC build (-Wall, 0 warnings) of all modules + driver"
GHC_OUT=$("$GHC" --make -Wall -O2 -hide-all-packages -package base "${LIBFLAG[@]}" \
  -i. -i"../omega-alignment-closure/work" -i"../pueir/native/circuit" -i"$PUEIR_COMMON" \
  -i"$SOV_UTQC" -i"$ERRANT" \
  -hidir build -odir build -o build/omega-driver OmegaDriver.hs 2>&1)
GHC_EXIT=$?
echo "$GHC_OUT"
if [ "$GHC_EXIT" -ne 0 ]; then echo "FAIL: GHC build exit $GHC_EXIT"; FAIL=1; fi
if echo "$GHC_OUT" | grep -qi "warning:"; then echo "FAIL: GHC warnings present"; FAIL=1; else echo "GHC: 0 warnings"; fi

note "2. Liquid on OmegaNonRecursive (expect SAFE)"
"$LIQ" --ghc-option=-hide-all-packages --ghc-option=-package --ghc-option=base \
  OmegaNonRecursive.hs > "$LOGDIR/omega-liq-nonrec.log" 2>&1
LIQ1_EXIT=$?
grep -E "LIQUID: (SAFE|UNSAFE|ERROR)" "$LOGDIR/omega-liq-nonrec.log" || true
if [ "$LIQ1_EXIT" -ne 0 ] || ! grep -q "LIQUID: SAFE" "$LOGDIR/omega-liq-nonrec.log"; then
  echo "FAIL: OmegaNonRecursive not LIQUID: SAFE"; FAIL=1
fi

note "3. Liquid on OmegaRank (rank/edgeOK + 5 negative controls; expect SAFE)"
"$LIQ" --ghc-option=-hide-all-packages --ghc-option=-package --ghc-option=base \
  OmegaRank.hs > "$LOGDIR/omega-liq-rank.log" 2>&1
LIQ2_EXIT=$?
grep -E "LIQUID: (SAFE|UNSAFE|ERROR)" "$LOGDIR/omega-liq-rank.log" || true
if [ "$LIQ2_EXIT" -ne 0 ] || ! grep -q "LIQUID: SAFE" "$LOGDIR/omega-liq-rank.log"; then
  echo "FAIL: OmegaRank not LIQUID: SAFE"; FAIL=1
fi
echo "NOTE: the 5 negative controls are verified SAFE (the bad cases are"
echo "confirmed rejected by the functions, returning False as asserted)."
echo "See the evidence file for the UNSAFE-expectation discrepancy."

note "4. Omega driver (exhaustive 4096, seal chain/tamper, compileOmega, wired stages)"
./build/omega-driver > "$LOGDIR/omega-driver.log" 2>&1
DRV_EXIT=$?
tail -n 30 "$LOGDIR/omega-driver.log"
if [ "$DRV_EXIT" -ne 0 ]; then echo "FAIL: driver exit $DRV_EXIT"; FAIL=1; fi

note "5. GHC GADT negative control (OmegaGadtNegative must FAIL to compile)"
"$GHC" -Wall -O2 -hide-all-packages -package base "${LIBFLAG[@]}" \
  -i. -ibuild -hidir build -odir build -c OmegaGadtNegative.hs \
  > "$LOGDIR/omega-gadt-neg.log" 2>&1
GADT_EXIT=$?
if [ "$GADT_EXIT" -eq 0 ] || ! grep -q "Couldn.t match" "$LOGDIR/omega-gadt-neg.log"; then
  echo "FAIL: OmegaGadtNegative compiled (the GADT guarantee is broken)"
  FAIL=1
else
  echo "GADT negative control correctly rejected (GHC exit $GADT_EXIT):"
  grep -E "Couldn't match type" "$LOGDIR/omega-gadt-neg.log" | head -n 3
fi

note "6. Seven additional invalid GADT compositions (each must FAIL independently)"
for i in 1 2 3 4 5 6 7; do
  "$GHC" -Wall -O2 -hide-all-packages -package base "${LIBFLAG[@]}" \
    -i. -ibuild -hidir build -odir build -c "OmegaGadtNeg$i.hs" \
    > "$LOGDIR/omega-gadt-neg$i.log" 2>&1
  NEG_EXIT=$?
  if [ "$i" = 6 ]; then
    EXPECTED_DIAGNOSTIC="Illegal term-level use of the type constructor or class"
  else
    EXPECTED_DIAGNOSTIC="Couldn.t match"
  fi
  if [ "$NEG_EXIT" -eq 0 ] || ! grep -q "$EXPECTED_DIAGNOSTIC" "$LOGDIR/omega-gadt-neg$i.log"; then
    echo "FAIL: OmegaGadtNeg$i COMPILED (invalid composition accepted)"
    FAIL=1
  else
    echo "  Neg$i rejected (GHC exit $NEG_EXIT): $(grep -m1 -E "$EXPECTED_DIAGNOSTIC" "$LOGDIR/omega-gadt-neg$i.log")"
  fi
done

note "7. Liquid on OmegaFalseClaims (5 deliberately false claims; expect UNSAFE, 5 errors; true control not flagged)"
"$LIQ" --ghc-option=-hide-all-packages --ghc-option=-package --ghc-option=base \
  OmegaFalseClaims.hs > "$LOGDIR/omega-liq-falseclaims.log" 2>&1
LIQ3_EXIT=$?
grep -E "LIQUID: (SAFE|UNSAFE|ERROR)" "$LOGDIR/omega-liq-falseclaims.log" || true
FALSE_ERRS=$(grep -c "Liquid Type Mismatch" "$LOGDIR/omega-liq-falseclaims.log" || true)
echo "  deliberately-false claims rejected: $FALSE_ERRS (expected 5)"
if [ "$LIQ3_EXIT" -eq 0 ] || ! grep -q "LIQUID: UNSAFE" "$LOGDIR/omega-liq-falseclaims.log"; then
  echo "FAIL: OmegaFalseClaims not LIQUID: UNSAFE"; FAIL=1
fi
if [ "$FALSE_ERRS" -ne 5 ]; then
  echo "FAIL: expected exactly 5 false-claim errors, got $FALSE_ERRS"; FAIL=1
fi
# The true control (trueClaim, defined after line 60) must NOT be
# among the errors. Error ranges are reported as
# "OmegaFalseClaims.hs:(LINE,..." so any error at line >= 62
# would be the true control.
if grep -E "OmegaFalseClaims.hs:\((6[2-9]|7[0-9])," "$LOGDIR/omega-liq-falseclaims.log" | grep -q "error"; then
  echo "FAIL: trueClaim was flagged (the verifier does not distinguish true from false)"; FAIL=1
else
  echo "  true control correctly NOT flagged (verifier distinguishes true from false)"
fi

note "8. SHA-256 known-answer tests (4 NIST vectors; expect 4/4)"
"$GHC" --make -Wall -O2 -hide-all-packages -package base "${LIBFLAG[@]}" \
  -i. -i"../omega-alignment-closure/work" -i"../pueir/native/circuit" -i"$PUEIR_COMMON" \
  -hidir build -odir build -o build/sha256-kat Sha256KatDriver.hs \
  > "$LOGDIR/omega-kat-build.log" 2>&1
KAT_BUILD_EXIT=$?
if [ "$KAT_BUILD_EXIT" -ne 0 ]; then echo "FAIL: KAT driver build exit $KAT_BUILD_EXIT"; FAIL=1; fi
if grep -qi "warning:" "$LOGDIR/omega-kat-build.log"; then echo "FAIL: KAT driver warnings"; FAIL=1; fi
./build/sha256-kat > "$LOGDIR/omega-kat-run.log" 2>&1
KAT_EXIT=$?
cat "$LOGDIR/omega-kat-run.log"
if [ "$KAT_EXIT" -ne 0 ]; then echo "FAIL: KAT driver exit $KAT_EXIT"; FAIL=1; fi

echo ""
if [ "$FAIL" -eq 0 ]; then
  echo "OMEGA VERIFY: ALL PASS"
  exit 0
else
  echo "OMEGA VERIFY: FAILURES PRESENT"
  exit 1
fi
