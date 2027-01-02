#!/bin/sh
# User-owned bounded computational agent event stream, not a World Tick.
set -eu
umask 077
[ "$#" -eq 2 ] || { echo "usage: run.sh EVENTS_FILE SEED" >&2;exit 2; }
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH= cd -- "$here/../../.." && pwd)
events=$(realpath "$1")
# Validate input before loading an image; no partial dispatch on malformed input.
awk 'BEGIN{ok=1} !/^(SHIFT|REDUCE|NO_ACTION|SYNC|TIMEOUT|ESCALATE_REQ)$/{ok=0} END{exit ! (ok&&NR<=1024)}' "$events"
case "$2" in ""|*[!0-9]*) exit 2;; esac
[ "${#2}" -le 10 ] || exit 2
work=$(mktemp -d);trap 'rm -rf "$work"' EXIT HUP INT TERM
. "$here/stage.sh"
stage_world "$work"
cp "$events" "$work/events.txt"
printf '%s\n' "$2" > "$work/seed.txt"
cp "$here/Dispatch.st" "$work/SessionScenario.st"
run_world "$work" > "$work/output.log" 2>&1
no_diagnostics "$work/output.log"
grep -qx DISPATCH_COMPLETE "$work/output.log"
grep -E '^STEP[[:space:]]|^SEMANTIC[[:space:]]|^DISPATCH_COMPLETE$' "$work/output.log"
