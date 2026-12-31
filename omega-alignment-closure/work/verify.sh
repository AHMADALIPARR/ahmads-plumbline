#!/bin/bash
# Omega native compiler integration verification (closure
# version, 2026-12-30): GHC build (-Wall, 0 warnings) of
# NativeCompiler + driver + adapter, Liquid on the frozen
# acceptance theorems (re-verified) + the modified S12
# module + the integration module + the adapter + the
# rewritten S3 module + the fixed S4 module, the
# integration driver (12-stage pipeline, seals, evidence
# chain, failure injection, determinism), the S12 stage
# driver (regression after the OmegaPaper chain extension),
# the S3/S4 stage drivers, the adapter driver, and the
# Quipper consumer demo (regression).
# Exits 0 only if every step produces its expected outcome.
#
# REPOSITORY-SELF-CONTAINED (2026-12-30): this copy runs
# from a clean checkout of the repository. Every first-party
# source it needs is in the repo: the stage modules and
# drivers in this directory (omega-alignment-closure/work/),
# the frozen acceptance modules in omega-acceptance/, and
# the already-merged dependencies in pueir/, sovereign-utqc/
# and errant-ggml/. There are no workspace references, no
# /tmp inputs, and no other machine's paths. The toolchain
# (GHC 8.10.7, LiquidHaskell 0.8.10.7, fixpoint, z3 4.8.12)
# is the build environment, found by name on PATH (override
# with OMEGA_GHC / OMEGA_LIQUID / OMEGA_FIXPOINT_DIR /
# OMEGA_LIBDIR); the script fails closed if any of it is
# missing. Build dirs and verify-logs/ are created at
# runtime and are not part of the repository.
#
# Toolchain notes (recorded, not hidden):
# - Z3 4.8.12 is Liquid's SMT solver. `z3 --version` must
#   print 4.8.12 or the Liquid steps fail.
# - libgmp.so (the linker/runtime name) may be absent even
#   when libgmp.so.10 exists. If GHC cannot link, set
#   OMEGA_LIBDIR to a directory containing libgmp.so.
#
# KNOWN-REMAINING LIQUID OUTCOMES (pinned, not passed):
# Steps 5 and 6 expect LIQUID: UNSAFE with an exact
# mismatch count. That is the documented closure state,
# not a pass: the Rational-sort ERROR is resolved (S3)
# and the (!!) index constraints are fixed (S4); what
# remains is one pre-existing bit-bound annotation (S3
# wordClass <96) and the two newtype-projection
# annotations (S4 empty/full mask values), plus the
# out-of-scope Sha256.hs failures recorded in the closure
# evidence. The counts are pinned so any change fails
# loudly here instead of silently.
#
# ACCEPTANCE (2026-12-30, per the maintainer's correction):
# SEMANTIC_EQUIVALENCE=NOT_ESTABLISHED, S3_LIQUID=UNSAFE,
# S4_LIQUID=UNSAFE, UNSAFE_ARTIFACT_CONSTRUCTOR=IN_USE,
# SMALLTALK_RESTORE=58/59, VOTE_UNIQUENESS=FAIL,
# ACCEPTANCE_STATUS=DEADLOCK. A successful execution and a
# valid seal chain do not override the failed mathematical
# obligations. The paper export is a research artifact; its
# verdict reflects the outstanding obligations. The 24-gate
# output is a distinct derived artifact, not a lowering of
# the 148-gate input.
set -u
cd "$(dirname "$0")"

# Repository root, derived from this script's own location
# (omega-alignment-closure/work/ -> repo root). No hardcoded
# checkout path.
REPO_ROOT="$(cd ../.. && pwd)"
WORK="$REPO_ROOT/omega-alignment-closure/work"
ACCEPTANCE="$REPO_ROOT/omega-acceptance"
SOV_UTQC="$REPO_ROOT/sovereign-utqc/hs"
ERRANT="$REPO_ROOT/errant-ggml"
PUEIR_COMMON="$REPO_ROOT/pueir/common/src"
PUEIR_CIRCUIT="$REPO_ROOT/pueir/native/circuit"

# Toolchain: by name on PATH, overridable by environment.
GHC="${OMEGA_GHC:-ghc}"
LIQ="${OMEGA_LIQUID:-liquid}"
FP_DIR="${OMEGA_FIXPOINT_DIR:-}"
OMEGA_LIBDIR="${OMEGA_LIBDIR:-}"
LOGDIR="./verify-logs"

export LANG=C.utf8 LC_ALL=C.utf8
if [ -n "$FP_DIR" ]; then export PATH="$FP_DIR:$PATH"; fi
if [ -n "$OMEGA_LIBDIR" ]; then export LD_LIBRARY_PATH="$OMEGA_LIBDIR${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"; fi

# Fail fast: without the repository sources or the toolchain
# there is no verification at all — a partial FAIL here
# would be misleading.
for _d in "$WORK" "$ACCEPTANCE" "$SOV_UTQC" "$ERRANT" "$PUEIR_COMMON" "$PUEIR_CIRCUIT"; do
  if [ ! -d "$_d" ]; then echo "FAIL: required repository directory missing: $_d"; exit 1; fi
done
for _f in "$WORK/OmegaQuantum.hs" "$WORK/OmegaField.hs" "$WORK/OmegaPoly.hs" "$WORK/OmegaBoundary.hs" "$WORK/OmegaPirtm.hs" "$WORK/OmegaPaperDriver.hs" "$WORK/OmegaPrimeMaskDriver.hs" "$WORK/ConsumerDemo.hs" "$WORK/NativeCompiler.hs" "$WORK/OmegaAdapter.hs"; do
  if [ ! -f "$_f" ]; then echo "FAIL: required repository source missing: $_f"; exit 1; fi
done
for _t in "$GHC" "$LIQ" fixpoint z3; do
  case "$_t" in
    */*) [ -x "$_t" ] || { echo "FAIL: tool not found or not executable: $_t"; exit 1; } ;;
    *) command -v "$_t" >/dev/null 2>&1 || { echo "FAIL: tool not on PATH: $_t (set OMEGA_GHC / OMEGA_LIQUID / OMEGA_FIXPOINT_DIR)"; exit 1; } ;;
  esac
done

mkdir -p build-int build-s12 build build-s3 build-s4 build-adapter "$LOGDIR"

FAIL=0
note() { echo "== $1 =="; }

LIBFLAG=()
if [ -n "$OMEGA_LIBDIR" ]; then LIBFLAG=(-L"$OMEGA_LIBDIR"); fi
GHC_FLAGS=(--make -Wall -O2 -hide-all-packages -package base "${LIBFLAG[@]}"
  -i. -i"$ACCEPTANCE"
  -i"$SOV_UTQC" -i"$ERRANT"
  -i"$PUEIR_COMMON"
  -i"$PUEIR_CIRCUIT")
LIQ_FLAGS=(--ghc-option=-hide-all-packages --ghc-option=-package --ghc-option=base
  --ghc-option=-i. --ghc-option=-i"$ACCEPTANCE"
  --ghc-option=-i"$SOV_UTQC" --ghc-option=-i"$ERRANT"
  --ghc-option=-i"$PUEIR_COMMON"
  --ghc-option=-i"$PUEIR_CIRCUIT"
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
( cd "$ACCEPTANCE" && "$LIQ" --ghc-option=-hide-all-packages --ghc-option=-package --ghc-option=base OmegaNonRecursive.hs > "$WORK/$LOGDIR/int-liq-nonrec.log" 2>&1 )
LIQ1_EXIT=$?
grep -E "LIQUID: (SAFE|UNSAFE|ERROR)" "$LOGDIR/int-liq-nonrec.log" || true
if [ "$LIQ1_EXIT" -ne 0 ] || ! grep -q "LIQUID: SAFE" "$LOGDIR/int-liq-nonrec.log"; then echo "FAIL: OmegaNonRecursive not LIQUID: SAFE"; FAIL=1; fi

note "3. Liquid on OmegaPaper (modified, chain-carrying; expect SAFE 134)"
"$LIQ" --no-termination "${LIQ_FLAGS[@]}" OmegaPaper.hs > "$LOGDIR/int-liq-paper.log" 2>&1
LIQ2_EXIT=$?
grep -E "LIQUID: (SAFE|UNSAFE|ERROR)" "$LOGDIR/int-liq-paper.log" || true
if [ "$LIQ2_EXIT" -ne 0 ] || ! grep -q "LIQUID: SAFE" "$LOGDIR/int-liq-paper.log"; then echo "FAIL: OmegaPaper not LIQUID: SAFE"; FAIL=1; fi

note "4. Liquid on NativeCompiler (module-only; expect SAFE 173)"
"$LIQ" --no-termination --no-check-imports "${LIQ_FLAGS[@]}" NativeCompiler.hs > "$LOGDIR/int-liq-native.log" 2>&1
LIQ3_EXIT=$?
grep -E "LIQUID: (SAFE|UNSAFE|ERROR)" "$LOGDIR/int-liq-native.log" || true
if [ "$LIQ3_EXIT" -ne 0 ] || ! grep -q "LIQUID: SAFE" "$LOGDIR/int-liq-native.log"; then echo "FAIL: NativeCompiler not LIQUID: SAFE"; FAIL=1; fi

note "5. Liquid on OmegaResonance (QPair rewrite; PINNED known-remaining: UNSAFE exit 1, exactly 1 mismatch, wordClass <96)"
"$LIQ" --no-termination "${LIQ_FLAGS[@]}" OmegaResonance.hs > "$LOGDIR/int-liq-s3.log" 2>&1
LIQ_S3_EXIT=$?
grep -E "LIQUID: (SAFE|UNSAFE|ERROR)" "$LOGDIR/int-liq-s3.log" || true
S3_ERRS=$(grep -c "Liquid Type Mismatch" "$LOGDIR/int-liq-s3.log" || true)
echo "  mismatches: $S3_ERRS (pinned: 1)"
if [ "$LIQ_S3_EXIT" -ne 1 ] || ! grep -q "LIQUID: UNSAFE" "$LOGDIR/int-liq-s3.log" || [ "$S3_ERRS" -ne 1 ]; then echo "FAIL: OmegaResonance Liquid is not the pinned UNSAFE/1-mismatch state"; FAIL=1; fi

note "6. Liquid on OmegaPrimeMask (PINNED known-remaining: UNSAFE exit 1, exactly 2 mismatches, empty/full mask values)"
"$LIQ" --no-termination "${LIQ_FLAGS[@]}" OmegaPrimeMask.hs > "$LOGDIR/int-liq-s4.log" 2>&1
LIQ_S4_EXIT=$?
grep -E "LIQUID: (SAFE|UNSAFE|ERROR)" "$LOGDIR/int-liq-s4.log" || true
S4_ERRS=$(grep -c "Liquid Type Mismatch" "$LOGDIR/int-liq-s4.log" || true)
echo "  mismatches: $S4_ERRS (pinned: 2)"
if [ "$LIQ_S4_EXIT" -ne 1 ] || ! grep -q "LIQUID: UNSAFE" "$LOGDIR/int-liq-s4.log" || [ "$S4_ERRS" -ne 2 ]; then echo "FAIL: OmegaPrimeMask Liquid is not the pinned UNSAFE/2-mismatch state"; FAIL=1; fi

note "7. Liquid on OmegaAdapter (module-only; expect SAFE)"
"$LIQ" --no-termination --no-check-imports "${LIQ_FLAGS[@]}" OmegaAdapter.hs > "$LOGDIR/int-liq-adapter.log" 2>&1
LIQ4_EXIT=$?
grep -E "LIQUID: (SAFE|UNSAFE|ERROR)" "$LOGDIR/int-liq-adapter.log" || true
if [ "$LIQ4_EXIT" -ne 0 ] || ! grep -q "LIQUID: SAFE" "$LOGDIR/int-liq-adapter.log"; then echo "FAIL: OmegaAdapter not LIQUID: SAFE"; FAIL=1; fi

note "8. Integration driver (12-stage pipeline, seals, evidence chain, failure injection, determinism)"
./build-int/native-compiler-driver > "$LOGDIR/int-driver.log" 2>&1
DRV_EXIT=$?
tail -n 3 "$LOGDIR/int-driver.log"
if [ "$DRV_EXIT" -ne 0 ]; then echo "FAIL: integration driver exit $DRV_EXIT"; FAIL=1; fi

note "9. S12 stage driver regression (expect 31/31)"
"$GHC" "${GHC_FLAGS[@]}" -hidir build-s12 -odir build-s12 -o build-s12/omega-paper-driver OmegaPaperDriver.hs > "$LOGDIR/int-s12-build.log" 2>&1
if [ "$?" -ne 0 ]; then echo "FAIL: S12 driver build"; tail -n 5 "$LOGDIR/int-s12-build.log"; FAIL=1; fi
./build-s12/omega-paper-driver > "$LOGDIR/int-s12-driver.log" 2>&1
S12_EXIT=$?
tail -n 2 "$LOGDIR/int-s12-driver.log"
if [ "$S12_EXIT" -ne 0 ]; then echo "FAIL: S12 driver exit $S12_EXIT"; FAIL=1; fi

note "10. S3 stage driver regression (expect 51/51)"
"$GHC" "${GHC_FLAGS[@]}" -hidir build-s3 -odir build-s3 -o build-s3/omega-resonance-driver OmegaResonanceDriver.hs > "$LOGDIR/int-s3-build.log" 2>&1
if [ "$?" -ne 0 ]; then echo "FAIL: S3 driver build"; tail -n 5 "$LOGDIR/int-s3-build.log"; FAIL=1; fi
./build-s3/omega-resonance-driver > "$LOGDIR/int-s3-driver.log" 2>&1
S3_EXIT=$?
tail -n 2 "$LOGDIR/int-s3-driver.log"
if [ "$S3_EXIT" -ne 0 ]; then echo "FAIL: S3 driver exit $S3_EXIT"; FAIL=1; fi

note "11. S4 stage driver regression (expect 78/78)"
"$GHC" "${GHC_FLAGS[@]}" -hidir build-s4 -odir build-s4 -o build-s4/omega-prime-mask-driver OmegaPrimeMaskDriver.hs > "$LOGDIR/int-s4-build.log" 2>&1
if [ "$?" -ne 0 ]; then echo "FAIL: S4 driver build"; tail -n 5 "$LOGDIR/int-s4-build.log"; FAIL=1; fi
./build-s4/omega-prime-mask-driver > "$LOGDIR/int-s4-driver.log" 2>&1
S4_EXIT=$?
tail -n 2 "$LOGDIR/int-s4-driver.log"
if [ "$S4_EXIT" -ne 0 ]; then echo "FAIL: S4 driver exit $S4_EXIT"; FAIL=1; fi

note "12. Adapter driver (expect 5/5)"
"$GHC" "${GHC_FLAGS[@]}" -hidir build-adapter -odir build-adapter -o build-adapter/omega-adapter-driver OmegaAdapterDriver.hs > "$LOGDIR/int-adapter-build.log" 2>&1
if [ "$?" -ne 0 ]; then echo "FAIL: adapter driver build"; tail -n 5 "$LOGDIR/int-adapter-build.log"; FAIL=1; fi
./build-adapter/omega-adapter-driver > "$LOGDIR/int-adapter-driver.log" 2>&1
ADP_EXIT=$?
tail -n 2 "$LOGDIR/int-adapter-driver.log"
if [ "$ADP_EXIT" -ne 0 ]; then echo "FAIL: adapter driver exit $ADP_EXIT"; FAIL=1; fi

note "13. Quipper consumer demo regression (expect 9/9)"
"$GHC" "${GHC_FLAGS[@]}" -hidir build -odir build -o build/consumer-demo ConsumerDemo.hs > "$LOGDIR/int-consumer-build.log" 2>&1
if [ "$?" -ne 0 ]; then echo "FAIL: consumer demo build"; tail -n 5 "$LOGDIR/int-consumer-build.log"; FAIL=1; fi
./build/consumer-demo > "$LOGDIR/int-consumer.log" 2>&1
CON_EXIT=$?
tail -n 1 "$LOGDIR/int-consumer.log"
if [ "$CON_EXIT" -ne 0 ]; then echo "FAIL: consumer demo exit $CON_EXIT"; FAIL=1; fi

echo ""
if [ "$FAIL" -eq 0 ]; then
  echo "OMEGA NATIVE COMPILER INTEGRATION VERIFY: ALL PASS"
  exit 0
else
  echo "OMEGA NATIVE COMPILER INTEGRATION VERIFY: FAILURES PRESENT"
  exit 1
fi
