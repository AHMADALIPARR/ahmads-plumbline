#!/bin/sh
# PUEIR-006 consolidated clean replay harness.
# Rebuilds and reruns the PUEIR native work from a fresh checkout of
# this PR (stacked on PR #4). No workspace paths, no $HOME absolute
# paths except the GHC default (overridable with GHC=...). No Python.
# No Dex executable required: the drivers verify against the RECORDED
# Dex outputs staged in pueir/native/dex/ and pueir/native/equivalence/dex/.
# The SEDP-002 engine is not replayed here (it needs the repo's
# dist-newstyle plan and vendor tree, which are repo state, not PR
# content); its 23/23 result is recorded in the evidence files.
#
# Order follows the PUEIR-005 verify.sh: the cross-language checks
# (crosscheck, crosscheck-v2) run against the STAGED decoded files,
# then the Go tests regenerate those files, then crosscheck5 runs
# against the fresh decoded files.
#
# Usage: sh pueir/native/replay.sh [kernel|driver|driver2|driver5|driver6|go|all]
# Default: all. Exit 0 only if every selected suite passes.
set -e
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
NATIVE="$ROOT/pueir/native"
GHC="${GHC:-$HOME/.ghcup/ghc/8.10.7/bin/ghc}"
MODE="${1:-all}"
mkdir -p "$NATIVE/circuit/build/hi" "$NATIVE/circuit/build/o" \
  "$NATIVE/circuit/build/hi2" "$NATIVE/circuit/build/o2" \
  "$NATIVE/closure5/hs/build/hi" "$NATIVE/closure5/hs/build/o" \
  "$NATIVE/equivalence/hs/build/hi" "$NATIVE/equivalence/hs/build/o"

case "$MODE" in
  kernel|all)
    # PUEIR-001 kernel (PR #4): harness 50/50.
    echo "=== replay: kernel ==="
    (cd "$ROOT/pueir/kernel" && sh build.sh > "$NATIVE/replay-kernel.log" 2>&1)
    tail -2 "$NATIVE/replay-kernel.log"
    ;;
esac

case "$MODE" in
  driver|all)
    # Phase 14 driver: turing 41/41, sexpr 7/7, demonhole 19/19,
    # crosscheck-v1 4/4 (against the staged cross-decoded.sexp).
    echo "=== replay: driver ==="
    "$GHC" -Wall -hide-all-packages -package base \
      -i"$NATIVE/circuit" -i"$ROOT/pueir/kernel/src" -i"$ROOT/src" \
      -hidir "$NATIVE/circuit/build/hi" -odir "$NATIVE/circuit/build/o" \
      -o "$NATIVE/circuit/build/driver" "$NATIVE/circuit/driver/Main.hs" \
      > "$NATIVE/replay-driver-compile.log" 2>&1
    (cd "$NATIVE/circuit" && ./build/driver turing > "$NATIVE/replay-driver-turing.log" 2>&1)
    (cd "$NATIVE/circuit" && ./build/driver sexpr > "$NATIVE/replay-driver-sexpr.log" 2>&1)
    (cd "$NATIVE/circuit" && ./build/driver demonhole > "$NATIVE/replay-driver-demonhole.log" 2>&1)
    (cd "$NATIVE/circuit" && ./build/driver crosscheck ../../kernel/go/cross-decoded.sexp > "$NATIVE/replay-driver-crosscheck.log" 2>&1)
    for m in turing sexpr demonhole crosscheck; do tail -1 "$NATIVE/replay-driver-$m.log"; done
    ;;
esac

case "$MODE" in
  driver2|all)
    # PUEIR-002 driver2: all 118/118, crosscheck-v2 4/4 (staged).
    echo "=== replay: driver2 ==="
    "$GHC" -Wall -hide-all-packages -package base \
      -i"$NATIVE/circuit" -i"$ROOT/pueir/kernel/src" -i"$ROOT/src" \
      -hidir "$NATIVE/circuit/build/hi2" -odir "$NATIVE/circuit/build/o2" \
      -o "$NATIVE/circuit/build/driver2" "$NATIVE/circuit/driver/Main2.hs" \
      > "$NATIVE/replay-driver2-compile.log" 2>&1
    (cd "$NATIVE/circuit" && ./build/driver2 all > "$NATIVE/replay-driver2-all.log" 2>&1)
    tail -1 "$NATIVE/replay-driver2-all.log"
    (cd "$NATIVE/circuit" && ./build/driver2 crosscheck-v2 ../../kernel/go/cross-decoded-v2.sexp > "$NATIVE/replay-driver2-crosscheck-v2.log" 2>&1)
    tail -1 "$NATIVE/replay-driver2-crosscheck-v2.log"
    ;;
esac

case "$MODE" in
  driver5|all)
    # PUEIR-005 driver5: all 62/62 (semantics5 22, demonhole5 27, fixtures5 13).
    # demonhole5 writes cross-fixture5.sexp / cross-fixture5-lowered.sexp
    # into ../go/ for the Go tests; crosscheck5 runs after them.
    echo "=== replay: driver5 ==="
    "$GHC" -Wall -hide-all-packages -package base \
      -i"$NATIVE/closure5/hs" -i"$NATIVE/circuit" -i"$ROOT/pueir/kernel/src" -i"$ROOT/src" \
      -hidir "$NATIVE/closure5/hs/build/hi" -odir "$NATIVE/closure5/hs/build/o" \
      -o "$NATIVE/closure5/hs/build/driver5" "$NATIVE/closure5/hs/Main5.hs" \
      > "$NATIVE/replay-driver5-compile.log" 2>&1
    (cd "$NATIVE/closure5/hs" && ./build/driver5 all > "$NATIVE/replay-driver5-all.log" 2>&1)
    tail -1 "$NATIVE/replay-driver5-all.log"
    ;;
esac

case "$MODE" in
  go|all)
    # Go v2 tests: 23/23, go vet exit 0. Regenerates the decoded files.
    # The Go package lives in pueir/kernel/go/ (PR #4's Go directory):
    # the v2 files extend the same package-main Turing implementation,
    # so no copy of Turing.go is staged.
    echo "=== replay: go ==="
    (cd "$ROOT/pueir/kernel/go" && go vet ./... > "$NATIVE/replay-go-vet.log" 2>&1)
    (cd "$ROOT/pueir/kernel/go" && go test -v ./... > "$NATIVE/replay-go-test.log" 2>&1)
    grep -E '^(ok|FAIL|--- FAIL)' "$NATIVE/replay-go-test.log" | tail -5
    ;;
esac

case "$MODE" in
  driver5|all)
    # crosscheck5 (8/8) against the fresh Go-decoded files.
    echo "=== replay: driver5 crosscheck5 ==="
    (cd "$NATIVE/closure5/hs" && ./build/driver5 crosscheck5 "$ROOT/pueir/kernel/go/cross-decoded5.sexp" "$ROOT/pueir/kernel/go/cross-decoded5-lowered.sexp" > "$NATIVE/replay-driver5-crosscheck5.log" 2>&1)
    tail -1 "$NATIVE/replay-driver5-crosscheck5.log"
    ;;
esac

case "$MODE" in
  driver6|all)
    # PUEIR-004 driver6: all 37/37 (ca8 19, life512 7, boundary 11).
    echo "=== replay: driver6 ==="
    "$GHC" -Wall -hide-all-packages -package base \
      -i"$NATIVE/equivalence/hs" -i"$NATIVE/circuit" -i"$ROOT/src" \
      -hidir "$NATIVE/equivalence/hs/build/hi" -odir "$NATIVE/equivalence/hs/build/o" \
      -o "$NATIVE/equivalence/hs/build/driver6" "$NATIVE/equivalence/hs/Main6.hs" \
      > "$NATIVE/replay-driver6-compile.log" 2>&1
    (cd "$NATIVE/equivalence/hs" && ./build/driver6 all > "$NATIVE/replay-driver6-all.log" 2>&1)
    tail -1 "$NATIVE/replay-driver6-all.log"
    ;;
esac

echo "replay: $MODE OK"
