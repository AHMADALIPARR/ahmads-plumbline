#!/bin/sh
# SOVEREIGN LEVIATHAN NODE LICENSE
# License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
umask 077
cache=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
fp=$cache/ghc-8.10.7.fingerprint.tsv
sums=$cache/ghc-8.10.7.sha256
links=$cache/ghc-8.10.7.symlinks.tsv
back=$cache/ghc-8.10.7
p=/tmp/plumb006-tools/ghc
[ "$#" -eq 2 ] || { echo 'usage: restore-ghc.sh TRUSTED_FINGERPRINT_SHA256 TRUSTED_SYMLINKS_SHA256' >&2; exit 2; }
hash() { sha256sum "$1" | cut -d ' ' -f1; }
[ "$(hash "$fp")" = "$1" ] && [ "$(hash "$links")" = "$2" ] || exit 1
field() { awk -F '\t' -v key="$1" '$1==key {n++; val=$2} END {if(n==1)print val; else exit 1}' "$fp"; }
[ "$(field prefix)" = "$p" ] && [ "$(field version)" = 8.10.7 ] && [ "$(field machine)" = "$(uname -m)" ] && [ "$(field os)" = "$(uname -s)" ] && [ "$(field libc)" = "$(ldd --version | head -n1)" ] || exit 1
[ "$(hash "$sums")" = "$(field manifest_sha256)" ] || exit 1
exec 9>"$cache/.restore-ghc.lock"
flock -w 60 9
w=$(mktemp -d)
created=0
ok=0
cleanup() {
  if [ "$ok" = 0 ] && [ "$created" = 1 ] && [ -L "$p" ] && [ "$(readlink "$p")" = "$back" ]; then rm -f -- "$p"; fi
  rm -rf -- "$w"
}
trap cleanup EXIT; trap 'exit 129' HUP; trap 'exit 130' INT; trap 'exit 143' TERM
(
  cd "$back"
  find . -type f -print | sort > "$w/actual"
  cut -c67- "$sums" | sort > "$w/declared"
  cmp "$w/actual" "$w/declared"
  find . -type l -printf '%p\t%l\n' | sort > "$w/links"
  cmp "$w/links" "$links"
  [ -z "$(find . ! -type d ! -type f ! -type l -print -quit)" ]
  sha256sum -c --strict "$sums" > "$w/hash.log" || { cat "$w/hash.log" >&2; exit 1; }
)
if [ -L "$p" ]; then [ "$(readlink "$p")" = "$back" ] || exit 1
elif [ -e "$p" ]; then echo 'existing prefix left intact' >&2; exit 1
else
  [ ! -L /tmp/plumb006-tools ] || exit 1
  mkdir -p /tmp/plumb006-tools
  ln -sT -- "$back" "$p"
  created=1
fi
[ "$(readlink -f "$p")" = "$back" ] || exit 1
[ "$("$p/bin/ghc" --numeric-version)" = 8.10.7 ] || exit 1
[ "$("$p/bin/ghc" --print-libdir)" = "$p/lib/ghc-8.10.7" ] || exit 1
"$p/bin/ghc" --info > "$w/ghc-info"
"$p/bin/ghc-pkg" list > "$w/ghc-pkg-list"
[ "$(hash "$w/ghc-info")" = "$(field compiler_info_sha256)" ] || exit 1
[ "$(hash "$w/ghc-pkg-list")" = "$(field package_db_sha256)" ] || exit 1
"$p/bin/ghc-pkg" check
printf 'main = print (3 :: Int)\n' > "$w/Main.hs"
"$p/bin/ghc" -hide-all-packages -package base -outputdir "$w" -o "$w/smoke" "$w/Main.hs"
[ "$("$w/smoke")" = 3 ] || exit 1
ok=1
printf '%s\n' 'GHC_RESTORED=1' 'GHC_PKG_CHECK_EXIT=0' 'NATIVE_SMOKE=3'
