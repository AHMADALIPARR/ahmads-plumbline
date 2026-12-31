#!/bin/sh
# PUEIR-001 build: GHC 8.10.7, base only.
# -i ../common/src uses the SEDP-002 native Sha256 module (base only,
# written for this project, no external package). No cabal, no
# Hackage, no downloads.
set -e
cd "$(dirname "$0")"
GHC="${GHC:-$HOME/.ghcup/ghc/8.10.7/bin/ghc}"
"$GHC" -Wall -O2 -isrc -i../common/src src/Main.hs -o pueir-001
echo "build exit: $?"
./pueir-001
