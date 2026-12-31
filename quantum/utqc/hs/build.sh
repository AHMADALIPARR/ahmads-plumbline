#!/bin/sh
# SOVEREIGN-UTQC governance port — build and run.
#
# Compiles the governance driver with GHC (base only) and runs
# it. Uses this repo's own native SHA-256
# (compiler/pueir/common/src/Sha256.hs); no external dependencies, no
# Rust files, no Python.
#
# Usage (from this directory, quantum/utqc/hs/):
#   sh build.sh [mode]
# Mode is one of: covenant governance linear worm hologram bdd
# negative all (default: all). Exit 0 only if every check
# passes.
set -e
cd "$(dirname "$0")"
GHC="${GHC:-$HOME/.ghcup/ghc/8.10.7/bin/ghc}"
mkdir -p build/hi build/o
"$GHC" -Wall -hide-all-packages -package base \
    -i. -i../../../compiler/pueir/common/src \
    -hidir build/hi -odir build/o \
    -o build/driver driver/Main.hs
./build/driver "${1:-all}"
