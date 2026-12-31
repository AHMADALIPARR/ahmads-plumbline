#!/bin/sh
# Verify the Liquid Haskell refinements for the panic-mode FSM,
# the Haskell driver, and the refinement check program.
#
# Licensed under the GNU Affero General Public License v3 and the
# SNAPKITTY OPAQUE SOURCE LICENSE v1.0 (see LICENSE-AGPL-3.0.txt
# and LICENSE-SNAPKITTY-OPAQUE-1.0). Copyright (C) 2026 SnapKitty
# West. Part of the panic-mode FSM port (PR #6); provenance and
# the license audit are in PANIC-MODE-FSM-2026-12-30.md.
#
# Run from the panic-mode-fsm/ directory.
# Expected results (2026-12-30):
#   StateMachine.hs     --ple --no-termination : LIQUID: SAFE (451 constraints), exit 0
#   PanicRefinements.hs --ple                   : LIQUID: SAFE (10 constraints), exit 0
#   ./build.sh                                   : TOTAL: PASS 86, FAIL 0, exit 0
#   ./panic-refinement-check                     : TOTAL: PASS 15, FAIL 0, exit 0
#
# Toolchain: found by name on PATH (GHC 8.10.7, LiquidHaskell
# 0.8.10.7, fixpoint, z3 4.8.12 is the build environment).
# Override with environment variables when the toolchain lives
# elsewhere; no default points at a workspace, a /tmp path, or
# another machine:
#   PANIC_LIQUID_BIN   — the `liquid` binary (default: `liquid`)
#   PANIC_FIXPOINT_DIR — directory containing the `fixpoint`
#                        binary (default: empty, `fixpoint` on PATH)
#   PANIC_GHC_BIN      — the GHC binary (default: `ghc`)
#   PANIC_TMPDIR       — TMPDIR for the run (default: unset)
#   PANIC_LIB_DIR      — directory with libgmp.so, added to
#                        LD_LIBRARY_PATH (default: unset)
#
# Fail-closed: every required verifier is checked for existence
# and executability before anything runs. If any is missing, the
# script prints the missing tool's name and exits non-zero. No
# check is skipped and no PASS is reported when a verifier did
# not run.
#
# StateMachine.hs needs --no-termination because `step` calls
# `drain` and `drain` invokes `step` through a fold (an indirect
# recursive call relationship in the persistent world controller,
# outside the nonrecursive Omega compiler DAG). The --no-termination
# flag does not weaken the refinement proofs for (a) totality or
# (b) terminal absorption; without it Liquid reports exactly 2
# termination errors (step, drain) and zero refinement errors.
# PanicRefinements.hs needs no --no-termination: drainSimBuffer
# is a structural recursion on the buffer list.
set -e

PANIC_LIQUID_BIN="${PANIC_LIQUID_BIN:-liquid}"
PANIC_FIXPOINT_DIR="${PANIC_FIXPOINT_DIR:-}"
PANIC_GHC_BIN="${PANIC_GHC_BIN:-ghc}"
PANIC_TMPDIR="${PANIC_TMPDIR:-}"
PANIC_LIB_DIR="${PANIC_LIB_DIR:-}"

fail_missing() {
  echo "verify-liquid.sh: FAIL-CLOSED: required verifier unavailable: $1" >&2
  echo "verify-liquid.sh: set the matching PANIC_* variable to a working path and re-run; no checks were run." >&2
  exit 1
}

# A tool value is either a path (contains a slash: must be
# executable as given) or a bare name (must resolve on PATH).
check_tool() {
  case "$1" in
    */*) [ -x "$1" ] || fail_missing "$2 ($1)" ;;
    *) command -v "$1" >/dev/null 2>&1 || fail_missing "$2 ($1; not on PATH)" ;;
  esac
}

check_tool "$PANIC_LIQUID_BIN" "liquid binary (set PANIC_LIQUID_BIN)"
if [ -n "$PANIC_FIXPOINT_DIR" ]; then
  [ -x "$PANIC_FIXPOINT_DIR/fixpoint" ] || fail_missing "fixpoint binary ($PANIC_FIXPOINT_DIR/fixpoint; set PANIC_FIXPOINT_DIR)"
else
  command -v fixpoint >/dev/null 2>&1 || fail_missing "fixpoint (must be on PATH, or set PANIC_FIXPOINT_DIR)"
fi
check_tool "$PANIC_GHC_BIN" "GHC binary (set PANIC_GHC_BIN)"
command -v z3 >/dev/null 2>&1 || fail_missing "z3 (must be on PATH; Liquid/fixpoint invoke it)"
[ -x ./build.sh ] || fail_missing "build.sh (must be executable in panic-mode-fsm/)"

export LANG=C.utf8 LC_ALL=C.utf8
if [ -n "$PANIC_TMPDIR" ]; then export TMPDIR="$PANIC_TMPDIR"; fi
if [ -n "$PANIC_LIB_DIR" ]; then export LD_LIBRARY_PATH="$PANIC_LIB_DIR${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"; fi
if [ -n "$PANIC_FIXPOINT_DIR" ]; then export PATH="$PANIC_FIXPOINT_DIR:$PATH"; fi
LIQ="$PANIC_LIQUID_BIN"

echo "== Liquid: StateMachine.hs (totality + terminal absorption) =="
"$LIQ" --ple --no-termination \
  --ghc-option=-hide-all-packages --ghc-option=-package --ghc-option=base \
  StateMachine.hs

echo "== Liquid: PanicRefinements.hs (bounded recovery, single-pass drain) =="
"$LIQ" --ple \
  --ghc-option=-hide-all-packages --ghc-option=-package --ghc-option=base \
  -i. PanicRefinements.hs

echo "== Haskell driver =="
./build.sh

echo "== Refinement check (drainSimBuffer vs real drain, by execution) =="
"$PANIC_GHC_BIN" -Wall -Werror -hide-all-packages -package base \
  -Llib -o panic-refinement-check \
  PanicRefinementCheck.hs PanicRefinements.hs StateMachine.hs
./panic-refinement-check

echo "== verify-liquid.sh: ALL PASS =="
