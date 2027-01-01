#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd)
here="$root/runtime/orchestrator/training/sta002/shadow"
old="$root/runtime/orchestrator/training/sta001/shadow"
[ "$#" = 1 ] || { echo "usage: $0 NEW_OUTPUT_DIR" >&2; exit 2; }
mkdir "$1"
out=$(CDPATH= cd -- "$1" && pwd)
ghc_bin=${GHC:-ghc}
(cd "$root" && sha256sum -c "$old/original-sources.sha256" && sha256sum -c "$here/sta001-source.sha256") > "$out/source-lock.txt"
"$ghc_bin" --version > "$out/compiler.txt"
"$ghc_bin" --make -O2 -Wall -hide-all-packages -package base \
 -i"$root/runtime/orchestrator/shadow" -i"$root/compiler/pueir/kernel/src" \
 -i"$root/compiler/pueir/native/circuit" -outputdir "$out/build" \
 -main-is ShadowScale.main "$here/ShadowScale.hs" "$old/TemporalShadow.hs" \
 -o "$out/shadow-scale" > "$out/build.log" 2>&1
"$out/shadow-scale" verify "$root/quantum/qasm/shadow_operator.qasm" > "$out/records.tsv"
cat "$out/records.tsv"
