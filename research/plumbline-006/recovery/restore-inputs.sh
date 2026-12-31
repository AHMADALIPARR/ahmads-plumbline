#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
[ "$#" = 2 ] || { printf 'usage: restore-inputs.sh VERIFIED-RETENTION-DIR NEW-DEX-ROOT\n' >&2; exit 2; }
saved=$(CDPATH= cd -- "$1" && pwd)
prefix=/tmp/plumb006-tools
[ "$(uname -m)" = x86_64 ]
[ "$(ldd --version | head -1)" = 'ldd (Debian GLIBC 2.41-12+deb13u6) 2.41' ]
[ ! -e "$prefix" ] && [ ! -L "$prefix" ] || { echo PREFIX_EXISTS >&2; exit 2; }
pin() { printf '%s  %s\n' "$1" "$2" | sha256sum -c -; }
(cd "$saved"
 pin 0ed603e2bfc51c102163962146cfa3cf40220a8e209807b2b85b39593fdbf704 plumbline-006-upstream-archives.sha256
 pin 51a39aad7b5200835e0d4079aad47c56c7fc7324d6f63dc302a6e028c8792e02 plumbline-006-installed-checkpoint.sha256
 sha256sum -c plumbline-006-upstream-archives.sha256
 sha256sum -c plumbline-006-installed-checkpoint.sha256)
mkdir "$2"
out=$(CDPATH= cd -- "$2" && pwd)
for entry in  "plumbline-006-dex-25e2e389.tar.gz dex.tar.gz"  "plumbline-006-stack-3.11.1.tar.gz stack.tar.gz"  "plumbline-006-llvm-12.0.0.tar.xz llvm.tar.xz"; do
 set -- $entry
 cp "$saved/$1" "$out/$2"
done
cp "$saved/plumbline-006-build-native.sh" "$out/build-native.sh"
(cd "$out"; tar -xzf dex.tar.gz; tar -xzf stack.tar.gz; tar -xJf llvm.tar.xz)
src="$out/dex-lang-25e2e389b90403ae2f8d67fb6d52f47d23c439ee"
(cd "$src"; find . -type f -print0 | sort -z | xargs -0 sha256sum) > "$out/upstream-source.sha256"
pin 47e8f20f36bf91cb5e6add36178d9e9080b7e8d8a216b6da6b43fa73051f72fd "$out/upstream-source.sha256"
mkdir "$out/compiler-backing"
zstd -dc "$saved/plumbline-006-ghc-installed.tar.zst" | tar -xf - -C "$out/compiler-backing"
(cd "$out/compiler-backing/ghc"
 sha256sum -c "$saved/plumbline-006-ghc-installed.sha256" > "$out/ghc-restore.log"
 find . -type l -printf '%p\t%l\n' | sort > "$out/ghc-restored-links.tsv")
cmp "$saved/plumbline-006-ghc-symlinks.tsv" "$out/ghc-restored-links.tsv"
[ "$(grep -c ': OK$' "$out/ghc-restore.log")" = 8320 ]
mkdir "$prefix"
ln -s "$out/compiler-backing/ghc" "$prefix/ghc"
for f in plumbline-006-ats2-lang-0.4.2-3.deb plumbline-006-libpng-dev.deb plumbline-006-libtinfo5.deb; do
 dpkg-deb -x "$saved/$f" "$prefix"
done
ln -sf /lib/x86_64-linux-gnu/libpng16.so.16 "$prefix/usr/lib/x86_64-linux-gnu/libpng16.so.16"
ln -sf /lib/x86_64-linux-gnu/libtinfo.so.6 "$prefix/usr/lib/x86_64-linux-gnu/libtinfo.so"
GHC="$prefix/ghc/bin/ghc"
test "$("$GHC" --numeric-version)" = 8.10.7
"$prefix/ghc/bin/ghc-pkg" check
mkdir "$out/smoke"
printf 'main :: IO ()\nmain = print (1 + 2 :: Integer)\n' > "$out/smoke/Main.hs"
"$GHC" -hide-all-packages -package base -outputdir "$out/smoke" -o "$out/smoke/smoke" "$out/smoke/Main.hs"
test "$("$out/smoke/smoke")" = 3
export LD_LIBRARY_PATH="$prefix/lib/x86_64-linux-gnu:$prefix/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
test "$("$out/clang+llvm-12.0.0-x86_64-linux-gnu-ubuntu-20.04/bin/llvm-config" --version)" = 12.0.0
"$out/stack-3.11.1-linux-x86_64/stack" --version | grep -F 'Version 3.11.1'
printf 'INPUTS_RESTORED=PASS\nGHC_NATIVE_SMOKE=PASS\n'
