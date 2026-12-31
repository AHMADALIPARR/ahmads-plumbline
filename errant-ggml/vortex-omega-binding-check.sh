#!/bin/bash
# VORTEX -> Omega binding checker.
#
# Verifies the binding record (vortex-omega-binding.md) against the
# actual artifacts, without touching any Omega file:
#  1. Every checkpoint image in checkpoint-manifest.md hashes to its
#     recorded SHA-256 (hard failure on mismatch).
#  2. The Vortex evidence files exist (hard failure if missing).
#  3. The cited Omega fields are still present in the Omega
#     acceptance record (DRIFT, exit 2, if the other chat's stage
#     work moved them on — the binding must then be re-issued).
# Exit 0 = binding holds. Exit 1 = Vortex side broken. Exit 2 = Omega drift.
set -u
cd "$(dirname "$0")"
REPO_ROOT="$(cd .. && pwd)"
OMEGA_TXT="$REPO_ROOT/omega-acceptance/OMEGA-ACCEPTANCE-THEOREM-2026-12-30.txt"
CHECKPOINT_DIR="${VORTEX_CHECKPOINT_DIR:-checkpoints}"
FAIL=0
DRIFT=0

echo "== 1. Checkpoint manifest hashes =="
for f in "$CHECKPOINT_DIR"/*.im; do
  if [ ! -f "$f" ]; then echo "FAIL: checkpoint image missing: $f"; FAIL=1; continue; fi
  h=$(sha256sum "$f" | awk '{print $1}')
  if grep -q "$h" checkpoint-manifest.md; then
    echo "  OK $f $h"
  else
    echo "  FAIL $f hash $h not in manifest"; FAIL=1
  fi
done

echo "== 2. Vortex evidence files =="
for f in SNAKLTALK-GST-EXECUTION-2026-12-30.md SNAKLTALK-IMAGE-RESTORATION-2026-12-30.md SNAKLTALK-VORTEX-CONSOLIDATION-2026-12-30.md checkpoint-manifest.md vortex-omega-binding.md snakltalk-restore-check.st snakltalk-restore.sh; do
  if [ -f "$f" ]; then echo "  OK $f"; else echo "  FAIL missing $f"; FAIL=1; fi
done

echo "== 3. Cited Omega fields (read-only) =="
[ -f "$OMEGA_TXT" ] || { echo "  FAIL Omega record missing: $OMEGA_TXT"; exit 1; }
check_field() {
  if grep -qF "$2" "$OMEGA_TXT"; then
    echo "  OK $1"
  else
    echo "  DRIFT $1 (expected '$2' not found — Omega record moved on)"; DRIFT=1
  fi
}
check_field "OMEGA_CORE_STAGES=11" "OMEGA_CORE_STAGES=11"
check_field "EXHAUSTIVE_COMBINATIONS=4096" "EXHAUSTIVE_COMBINATIONS=4096"
check_field "EXHAUSTIVE_ACCEPTED=1" "EXHAUSTIVE_ACCEPTED=1"
check_field "UNIMPLEMENTED=S1,S2,S3,S4,S5,S6,S8,S12" "COMPILE_OMEGA_STAGES_UNIMPLEMENTED=S1,S2,S3,S4,S5,S6,S8,S12"
check_field "ACCEPTANCE_STATUS=DEADLOCK" "ACCEPTANCE_STATUS=DEADLOCK"

echo ""
if [ "$FAIL" -ne 0 ]; then echo "BINDING: FAIL (Vortex side broken)"; exit 1; fi
if [ "$DRIFT" -ne 0 ]; then echo "BINDING: DRIFT (Omega record moved on — re-issue the binding)"; exit 2; fi
echo "BINDING: OK"
exit 0
