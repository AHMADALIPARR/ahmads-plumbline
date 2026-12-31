#!/bin/sh
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
cd "$here"
sha256sum -c source.sha256
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
ghc_bin=${GHC:-ghc}
sbcl_bin=${SBCL:-sbcl}
"$ghc_bin" -O2 -Wall -hide-all-packages -package base -i"$here" \
    -outputdir "$work" -o "$work/parity" "$here/Check.hs"
"$work/parity" > "$work/haskell.tsv"
"$sbcl_bin" --noinform --non-interactive \
    --load "$here/episodic-memory-engine.lisp" \
    --load "$here/check.lisp" > "$work/lisp.tsv"
test "$(wc -l < "$work/haskell.tsv")" -eq 2048
test "$(wc -l < "$work/lisp.tsv")" -eq 2048
cmp "$work/haskell.tsv" "$work/lisp.tsv"
echo "PASS 2048 Lisp/Haskell episodic memory records"
