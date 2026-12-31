#!/bin/sh
# PUEIR-007/008/009 refinement verification, from the PR source tree.
# Compiles and runs the exact algebra, symbolic WorkBudget, discrete
# grid, boundary and cross-backend checks, and (if `liquid` is
# available) the Liquid verification of the corrected modules and
# the positive/negative controls. Only relative paths from the repo
# root, so it works from a clean checkout. No Python.
# Usage: sh pueir/refinement/verify.sh [exact|workbudget|grid|liquid|all]
# Default: all. Exit 0 only if every selected suite passes.
set -e
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
REF="$ROOT/pueir/refinement"
GHC="${GHC:-$HOME/.ghcup/ghc/8.10.7/bin/ghc}"
LIQUID="${LIQUID:-$HOME/.cabal/bin/liquid}"
export TMPDIR="${TMPDIR:-/home/hatch/tmp}"
export LANG=C.utf8 LC_ALL=C.utf8
mkdir -p "$REF/build/hi" "$REF/build/o"
MODE="${1:-all}"
FAIL=0

run_hs() {
  # $1 = name, $2 = main file, $3 = extra -i flags, $4 = expected marker
  # Each driver gets its own build dir: all drivers are `module Main`,
  # so sharing one -hidir/-odir would reuse a stale Main.o.
  name="$1"; main="$2"; extra="$3"; marker="$4"
  echo "=== refinement: $name ==="
  mkdir -p "$REF/build/$name/hi" "$REF/build/$name/o"
  "$GHC" -Wall -O2 -hide-all-packages -package base \
    -i"$REF" -i"$ROOT/pueir/kernel/src" -i"$ROOT/src" $extra \
    -hidir "$REF/build/$name/hi" -odir "$REF/build/$name/o" \
    -o "$REF/build/$name/$name" "$REF/$main" > "$REF/build/$name-compile.log" 2>&1 || {
      echo "$name: COMPILE FAILED"; tail -n 5 "$REF/build/$name-compile.log"; FAIL=1; return; }
  (cd "$REF" && ./build/"$name"/"$name" > "$REF/build/$name.log" 2>&1) || {
      echo "$name: RUN FAILED"; tail -n 5 "$REF/build/$name.log"; FAIL=1; return; }
  if grep -q "$marker" "$REF/build/$name.log"; then
    echo "$name: PASS ($marker)"
  else
    echo "$name: FAIL (marker not found: $marker)"; tail -n 5 "$REF/build/$name.log"; FAIL=1
  fi
}

case "$MODE" in
  exact|all)
    run_hs exact-algebra ExactAlgebraDriver.hs "" "EXACT_GATE_IDENTITIES_VERIFIED=True"
    run_hs exact-int ExactAlgebraIntDriver.hs "" "agree (both == 1) : True"
    ;;
esac

case "$MODE" in
  workbudget|all)
    run_hs symbolic-workbudget SymbolicWorkBudgetDriver.hs "" "SYMBOLIC_IDENTITY_VERIFIED = True"
    run_hs workbudget-audit WorkBudgetDomainAudit.hs "" "SYMBOLIC_WORK_BUDGET_VERIFIED = True"
    ;;
esac

case "$MODE" in
  grid|all)
    run_hs discrete-grid DiscreteGridDriver.hs "" "INTEGER_SQRT_VERIFIED"
    run_hs boundary BoundaryTest.hs "" "runGenerationsN preserves length"
    run_hs crosscheck CrossBackendCheck.hs "" "glider after 4 gens == shifted (1,1) : True"
    ;;
esac

case "$MODE" in
  liquid|all)
    if [ ! -x "$LIQUID" ] && ! command -v liquid >/dev/null 2>&1; then
      echo "=== refinement: liquid SKIPPED (liquid not installed) ==="
      echo "Install Liquid Haskell 0.8.10.7.1 to run the formal checks."
    else
      LIQ="${LIQUID:-liquid}"
      echo "=== refinement: liquid GameOfLifeBinder (expect SAFE) ==="
      "$LIQ" "$ROOT/src/Liquid/GameOfLifeBinder.hs" > "$REF/build/liquid-gol.log" 2>&1
      if grep -q "LIQUID: SAFE" "$REF/build/liquid-gol.log"; then
        echo "liquid GameOfLifeBinder: SAFE"
      else echo "liquid GameOfLifeBinder: NOT SAFE"; FAIL=1; fi
      echo "=== refinement: liquid WorkBudget (expect SAFE) ==="
      "$LIQ" "$ROOT/src/Liquid/WorkBudget.hs" > "$REF/build/liquid-wb.log" 2>&1
      if grep -q "LIQUID: SAFE" "$REF/build/liquid-wb.log"; then
        echo "liquid WorkBudget: SAFE"
      else echo "liquid WorkBudget: NOT SAFE"; FAIL=1; fi
      echo "=== refinement: liquid CNOTTheorem (expect ERROR, preserved) ==="
      "$LIQ" "$ROOT/src/Liquid/CNOTTheorem.hs" > "$REF/build/liquid-cnot.log" 2>&1 || true
      if grep -q "LIQUID: ERROR" "$REF/build/liquid-cnot.log"; then
        echo "liquid CNOTTheorem: ERROR (preserved, as required)"
      else echo "liquid CNOTTheorem: NOT ERROR (unexpected)"; FAIL=1; fi
      echo "=== refinement: liquid negative controls (expect UNSAFE) ==="
      "$LIQ" -i "$ROOT/src" "$REF/NegativeControls.hs" > "$REF/build/liquid-neg.log" 2>&1 || true
      if grep -q "LIQUID: UNSAFE" "$REF/build/liquid-neg.log"; then
        echo "liquid NegativeControls (6): UNSAFE (all rejected)"
      else echo "liquid NegativeControls: NOT UNSAFE"; FAIL=1; fi
      "$LIQ" -i "$ROOT/src" "$REF/NegativeControls009.hs" > "$REF/build/liquid-neg009.log" 2>&1 || true
      if grep -q "LIQUID: UNSAFE" "$REF/build/liquid-neg009.log"; then
        echo "liquid NegativeControls009 (7): UNSAFE (all rejected)"
      else echo "liquid NegativeControls009: NOT UNSAFE"; FAIL=1; fi
      echo "=== refinement: liquid buildN (expect SAFE) ==="
      "$LIQ" "$REF/BuildNTest.hs" > "$REF/build/liquid-buildn.log" 2>&1
      if grep -q "LIQUID: SAFE" "$REF/build/liquid-buildn.log"; then
        echo "liquid BuildNTest: SAFE"
      else echo "liquid BuildNTest: NOT SAFE"; FAIL=1; fi
    fi
    ;;
esac

if [ "$FAIL" = "0" ]; then echo "=== refinement verify: ALL PASS ==="; else echo "=== refinement verify: FAILURES ==="; fi
exit "$FAIL"
