#!/bin/sh
set -eu

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM

cc_bin=${CC:-cc}
command -v "$cc_bin" >/dev/null 2>&1 || {
    echo "BLOCKED: native C compiler unavailable" >&2
    exit 1
}
"$cc_bin" -std=c99 -pedantic -Wall -Wextra -O2 \
    "$here/orchestrator.c" -o "$work/orchestrator"
LC_ALL=C "$work/orchestrator" > "$work/demo.txt"
cat "$work/demo.txt"
grep -Eq '^[[:space:]]*Completed: 4 / 4$' "$work/demo.txt"
grep -Eq '^Tick count:[[:space:]]+100$' "$work/demo.txt"
grep -Eq '^Iterations:[[:space:]]+100$' "$work/demo.txt"
grep -Eq '^Audit records:[[:space:]]+17$' "$work/demo.txt"
grep -Fq 'Audit chain verified (all 17 records valid)' "$work/demo.txt"
grep -Fq 'Orchestrator shutdown complete' "$work/demo.txt"
if grep -Eq 'ERROR:|WARNING:|FAILED|bound violated|Termination bound reached' "$work/demo.txt"; then
    echo "FAIL: unexpected demo diagnostic" >&2
    exit 1
fi
echo "PASS: native C99 scheduler demo (simulated task completion; linkage only)"
