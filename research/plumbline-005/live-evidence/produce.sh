#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
[ "$#" = 6 ] || { echo 'usage: produce.sh DATUM EPOCH CLAIM OP REWARD NEW_OUTPUT_DIR' >&2; exit 2; }
datum=$1 epoch=$2 claim=$3 op=$4 reward=$5
case "$datum:$epoch:$reward" in *[!0-9:]*|::*|*::*) exit 2;; esac
case "$claim" in ''|*[!A-Z0-9_]*) exit 2;; esac
case "$op" in ''|*[!A-Za-z0-9_]*) exit 2;; esac
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
mkdir "$6"
out=$(CDPATH= cd -- "$6" && pwd)
cd "$root"
d=research/plumbline-005/live-evidence
sha256sum -c "$d/source.sha256" > /dev/null
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT HUP INT TERM
sbcl=${SBCL:-sbcl}; gst=${GST:-gst}; ghc=${GHC:-ghc}
"$sbcl" --script "$d/LiveQA5.lisp" "$claim" "$tmp/qa5.txt" > "$out/qa5.log" 2>&1
cp errant-ggml/snakltalk.st errant-ggml/snakltalk-vortex.st errant-ggml/snakltalk-gst-loader.st "$tmp/"
cp "$d/LiveVortex.st" "$tmp/snakltalk-test.st"
printf '%s\n%s\n' "$epoch" "$op" > "$tmp/request.txt"
(cd "$tmp" && LANG=C.utf8 LC_ALL=C.utf8 flock /tmp/plumbline-snakltalk.lock timeout 120 "$gst" snakltalk-gst-loader.st </dev/null) > "$out/vortex.log" 2>&1
"$ghc" --make -Wall -Werror -O2 -hide-all-packages -package base -iomega-acceptance -ipueir/common/src -outputdir "$tmp/build" -o "$tmp/bind" "$d/Bind.hs" > "$out/build.log" 2>&1
"$tmp/bind" "$datum" "$epoch" "$claim" "$op" "$reward" research/plumbline-002/fixtures.tsv "$tmp/qa5.txt" "$tmp/vote.txt" "$out" > "$out/verdict.txt"
cp "$tmp/qa5.txt" "$tmp/vote.txt" "$out/"
test "$(sha256sum "$out/payload" | cut -d' ' -f1)" = "$(cut -d' ' -f1 "$out/verdict.txt")"
sha256sum -c "$d/source.sha256" > /dev/null
cat "$out/verdict.txt"
