#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
cd "$root"
d=compiler/constraints/typed
archive=archive/upstream/dsss
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT HUP INT TERM
ghc=${GHC_BIN:-ghc}
cc=${CC:-cc}
tab=$(printf '\t')
count=0
while IFS="$tab" read -r mode blob path storage; do
    [ "$mode" = mode ] && continue
    [ "$storage" = original ] || continue
    test "$(git hash-object "$archive/original/$path")" = "$blob"
    count=$((count+1))
done < "$archive/full-source.tsv"
test "$count" -eq 26
sed 's/^module Main (main) where$/module LifeGrammar where/' runtime/orchestrator/training/morphogenesis/ternary-agent/grammar/LifeGrammar.hs > "$out/LifeGrammar.hs"
"$ghc" --numeric-version
"$ghc" -O2 -hide-all-packages -package base -i"$d/src" -i"$out" -iverify/refinement -outputdir "$out" -o "$out/replay" "$d/test/Replay.hs" >&2
"$cc" -std=c99 -Wall -Wextra -Werror -fsanitize=undefined -fno-sanitize-recover=all -o "$out/oracle" "$d/test/oracle.c"
"$out/replay" > "$out/haskell.tsv"
"$out/oracle" > "$out/c.tsv"
cmp "$out/haskell.tsv" "$out/c.tsv"
test "$(wc -l < "$out/c.tsv")" -eq 1760
for file in "$d"/test/reject/*.hs; do
    if "$ghc" -fno-code -hide-all-packages -package base -i"$d/src" -outputdir "$out" "$file" >"$out/reject.log" 2>&1; then
        echo "unexpected type acceptance: $file" >&2; exit 1
    fi
    case "$file" in
      */Zero.hs|*/Index.hs) grep -q 'Circuit width must be non-zero' "$out/reject.log";;
      */Wire.hs) grep -q "Couldn't match type" "$out/reject.log";;
      */OutOfRange.hs) grep -q 'Port index 2 is outside width 2' "$out/reject.log";;
    esac
done
printf 'source_blobs=%s\nparity_rows=1760\ntype_rejections=4\nunsupported_rejections=5\n' "$count"
sha256sum "$out/haskell.tsv" | cut -d' ' -f1
