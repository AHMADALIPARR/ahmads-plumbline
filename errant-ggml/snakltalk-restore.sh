#!/bin/bash
# SNAKLTALK — authenticated native image restore driver.
#
# Authenticates the checkpoint image hash EXTERNALLY (sha256sum)
# BEFORE any Smalltalk code loads. If the hash does not match the
# trusted manifest anchor, the driver refuses and gst is never
# invoked — a tampered image cannot reach the interpreter.
#
# Usage:
#   ./snakltalk-restore.sh <image.im> <expected-hash-file> <restore-script.st> [timeout-seconds]
# Defaults: image vortex-agent-2-epoch-1.im, hash expected-image-hash.txt,
# script snakltalk-restore-check.st, timeout 600.
#
# Exit code is gst's exit code on a match (0 = all restore checks pass),
# 1 on any authentication or invocation failure.
set -u
cd "$(dirname "$0")"

IMAGE="${1:-vortex-agent-2-epoch-1.im}"
HASHFILE="${2:-expected-image-hash.txt}"
SCRIPT="${3:-snakltalk-restore-check.st}"
TIMEOUT="${4:-600}"

fail() { echo "RESTORE AUTH: $1" >&2; exit 1; }

[ -f "$IMAGE" ] || fail "image not found: $IMAGE"
[ -f "$HASHFILE" ] || fail "trusted hash file not found: $HASHFILE"
[ -f "$SCRIPT" ] || fail "restore script not found: $SCRIPT"

EXPECTED=$(cat "$HASHFILE")
if [ "${#EXPECTED}" -ne 64 ]; then
  fail "trusted hash is not 64 hex chars: $HASHFILE"
fi
case "$EXPECTED" in
  *[!0-9a-f]*) fail "trusted hash is not hex: $HASHFILE" ;;
esac

ACTUAL=$(sha256sum "$IMAGE" | awk '{print $1}')
echo "RESTORE AUTH: image=$IMAGE"
echo "RESTORE AUTH: expected=$EXPECTED"
echo "RESTORE AUTH: actual  =$ACTUAL"
if [ "$ACTUAL" != "$EXPECTED" ]; then
  fail "HASH MISMATCH — refusing to load $IMAGE (no Smalltalk code ran)"
fi
echo "RESTORE AUTH: match — loading $IMAGE in a fresh process"

export LANG=C.utf8 LC_ALL=C.utf8
timeout "$TIMEOUT" gst -I "$IMAGE" -f "$SCRIPT" < /dev/null
EXIT=$?
if [ "$EXIT" -eq 124 ]; then
  fail "restore timed out after ${TIMEOUT}s (gst killed)"
fi
echo "RESTORE AUTH: gst exit $EXIT"
exit "$EXIT"
