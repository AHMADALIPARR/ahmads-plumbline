#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
[ "$#" = 4 ] || { echo 'usage: run-qualification.sh DEX_BUILD_ROOT EXECUTABLE EXPECTED_SHA256 NEW_OUTPUT_DIR' >&2; exit 2; }
base=$(CDPATH= cd -- "$1" && pwd)
DEX=$(realpath "$2")
DEX_SHA256=$3
out=$4
export DEX DEX_SHA256
export DEX_ROOT="$base/dex-lang-25e2e389b90403ae2f8d67fb6d52f47d23c439ee"
export DEX_SOURCE_ARCHIVE="$base/dex.tar.gz" DEX_LLVM_ARCHIVE="$base/llvm.tar.xz" DEX_STACK_ARCHIVE="$base/stack.tar.gz"
export DEX_LLVM_CONFIG="$base/clang+llvm-12.0.0-x86_64-linux-gnu-ubuntu-20.04/bin/llvm-config"
export DEX_STACK="$base/stack-3.11.1-linux-x86_64/stack"
prefix=/tmp/plumb006-tools
export GHC="$prefix/ghc/bin/ghc" PATSHOME="$prefix/usr/lib/ats2-postiats-0.4.2"
export PATSCC="$PATSHOME/bin/patscc"
export PATH="$PATSHOME/bin:$prefix/ghc/bin:${DEX_LLVM_CONFIG%/*}:${DEX_STACK%/*}:$PATH"
export LD_LIBRARY_PATH="$prefix/lib/x86_64-linux-gnu:$prefix/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export XDG_CACHE_HOME="$(mktemp -d "$base/dex-cache.XXXXXX")"
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
cd "$root"
sh array/dex/validation/check-fresh.sh "$out"
