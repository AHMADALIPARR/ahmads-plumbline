#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
base=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
tool=/tmp/plumb006-tools
llvm="$base/clang+llvm-12.0.0-x86_64-linux-gnu-ubuntu-20.04"
stack="$base/stack-3.11.1-linux-x86_64"
src="$base/dex-lang-25e2e389b90403ae2f8d67fb6d52f47d23c439ee"
export PATH="$tool/ghc/bin:$llvm/bin:$stack:$PATH"
export LD_LIBRARY_PATH="$tool/lib/x86_64-linux-gnu:$tool/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export CPATH="$tool/usr/include/libpng16${CPATH:+:$CPATH}"
export LIBRARY_PATH="$tool/usr/lib/x86_64-linux-gnu${LIBRARY_PATH:+:$LIBRARY_PATH}"
export PKG_CONFIG_PATH="$tool/usr/lib/x86_64-linux-gnu/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
export STACK_ROOT="$base/stack-root"
test "$(ghc --numeric-version)" = 8.10.7
test "$(llvm-config --version)" = 12.0.0
stack --version | grep -F 'Version 3.11.1'
cd "$src"
sha256sum -c "$base/upstream-source.sha256" >/dev/null
make dexrt-llvm
printf '%s  %s\n' 2aad34b8f9989a9a70822b533b955fa687ede099cf85783a7583bd8d9796822d src/lib/dexrt.bc | sha256sum -c -
exec stack --system-ghc --no-install-ghc --jobs 4 build --flag llvm-hs:-shared-llvm
