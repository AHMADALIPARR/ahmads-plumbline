#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
here="$root/runtime/orchestrator/shadow"
ghc_bin=${GHC:-ghc}
command -v "$ghc_bin" >/dev/null 2>&1 || {
    echo "BLOCKED: GHC unavailable; shadow circuit not qualified" >&2
    exit 1
}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
"$ghc_bin" --version
"$ghc_bin" -O2 -Wall -hide-all-packages -package base \
    -i"$here" \
    -i"$root/compiler/pueir/kernel/src" \
    -i"$root/compiler/pueir/native/circuit" \
    -outputdir "$work" \
    "$here/Main.hs" -o "$work/shadow-check"
"$work/shadow-check" "$root/quantum/qasm/shadow_operator.qasm"
