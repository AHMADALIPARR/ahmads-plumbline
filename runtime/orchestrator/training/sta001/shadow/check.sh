#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd)
here="$root/runtime/orchestrator/training/sta001/shadow"
ghc_bin=${GHC:-ghc}
[ "$#" = 1 ] || { echo "usage: $0 NEW_OUTPUT_DIR" >&2; exit 2; }
mkdir "$1"
out=$(CDPATH= cd -- "$1" && pwd)
(cd "$root" && sha256sum -c "$here/original-sources.sha256") > "$out/source-lock.txt"
"$ghc_bin" --version > "$out/compiler.txt"
"$ghc_bin" --make -O2 -Wall -hide-all-packages -package base \
  -i"$root/runtime/orchestrator/shadow" \
  -i"$root/compiler/pueir/kernel/src" \
  -i"$root/compiler/pueir/native/circuit" \
  -outputdir "$out/build" "$here/TemporalShadow.hs" -o "$out/shadow-time" \
  > "$out/build.log" 2>&1
"$out/shadow-time" "$root/quantum/qasm/shadow_operator.qasm" > "$out/records.txt"
cat "$out/records.txt"
