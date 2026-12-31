#!/bin/sh
# Build the base-only panic-mode FSM port and run the check driver.
# Exits 0 only on a full pass. -Werror enforces the 0-warnings rule.
set -eu
cd "$(dirname "$0")"
GHC="${PANIC_GHC_BIN:-${GHC:-ghc}}"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/plumbline-panic.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
if [ -n "${PANIC_LIB_DIR:-}" ]; then
  set -- "-L$PANIC_LIB_DIR"
fi
"$GHC" -Wall -Werror -hide-all-packages -package base "$@" \
  -hidir "$tmp" -odir "$tmp" -o "$tmp/panic-driver" PanicDriver.hs StateMachine.hs
"$tmp/panic-driver"
