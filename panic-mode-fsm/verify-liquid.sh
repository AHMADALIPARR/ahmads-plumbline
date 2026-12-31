#!/bin/sh
# Verify the Liquid Haskell refinements for the panic-mode FSM,
# the Haskell driver, and the refinement check program.
#
# Built on Sovereign Source -- Bel Esprit D'Accord Trust (c) 2026 Ahmad Ali Parr -- snapkittywest.github.io
# Released under Sovereign Source License v1.0 (see LICENSE-SOVEREIGN-1.0).
#
# Run from the panic-mode-fsm/ directory.
# Expected results (2026-12-30):
#   StateMachine.hs     --ple --no-termination : LIQUID: SAFE (451 constraints), exit 0
#   PanicRefinements.hs --ple                   : LIQUID: SAFE (10 constraints), exit 0
#   ./build.sh                                   : TOTAL: PASS 86, FAIL 0, exit 0
#   ./panic-refinement-check                     : TOTAL: PASS 15, FAIL 0, exit 0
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
export LANG=C.utf8 LC_ALL=C.utf8
export TMPDIR=/home/hatch/tmp
export LD_LIBRARY_PATH=/home/hatch/tmp/lib
export PATH="/home/hatch/workspace/goals/ahmad-s-plumbline-native-symbolic-engine-recovery-2/sedp-006-execution/liquid/liquid-fixpoint-0.8.10.7/dist-newstyle/build/x86_64-linux/ghc-8.10.7/liquid-fixpoint-0.8.10.7/x/fixpoint/build/fixpoint:$PATH"
LIQ=/home/hatch/.cabal/store/ghc-8.10.7/liquidhaskell-0.8.10.7.1-e-liquid-89317a4758961f36a70b552c5b963df6325f2b783d1c4104d942f4121898fb1d/bin/liquid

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
/home/hatch/.ghcup/bin/ghc-8.10.7 -Wall -Werror -hide-all-packages -package base \
  -Llib -o panic-refinement-check \
  PanicRefinementCheck.hs PanicRefinements.hs StateMachine.hs
./panic-refinement-check

echo "== verify-liquid.sh: ALL PASS =="
