#!/bin/sh
# Build the base-only panic-mode FSM port and run the check driver.
# Exits 0 only on a full pass. -Werror enforces the 0-warnings rule.
set -e
cd "$(dirname "$0")"
GHC=/home/hatch/.ghcup/bin/ghc-8.10.7
# The host lost libgmp.so (the linker name); only the runtime
# libgmp.so.10 is installed. lib/ holds a symlink to that same
# installed runtime library so GHC can link (same precedent as
# PUEIR-003/lib); no new library is introduced, nothing installed.
"$GHC" -Wall -Werror -hide-all-packages -package base -Llib \
  -o panic-driver PanicDriver.hs StateMachine.hs
./panic-driver
