#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" = 2 ] || exit 2
run=$(realpath "$1"); mkdir "$2"; out=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
cd "$root"
d=runtime/orchestrator/training/sta003
mem=runtime/orchestrator/memory; sta1=runtime/orchestrator/training/sta001/rule90
"${GHC:-ghc}" -O2 -Wall -Werror -hide-all-packages -package base -i"$mem" -i"$sta1" -outputdir "$out/ghc" -i"$d" -main-is ColdFit -o "$out/model" "$d/ColdFit.hs" "$d/TemporalFit.hs" "$sta1/Temporal90.hs"
while read -r id split b form; do
  printf '%s %s %s %s\n' "$id" "$split" "$b" "$form" > "$out/work.tsv"
  modes=$(awk -F '\t' -v id="$id" '$1==id{gsub(","," ",$3);print $3}' "$run/features.tsv")
  for mode in $modes selected; do
    for rep in 1 2 3; do
      if [ "$mode" = selected ]; then
        "$run/measure" "$out/time" "$out/model" cold-selected "$out/work.tsv" "$run/train-labels.tsv" "$rep" > "$out/result"
      else
        "$run/measure" "$out/time" "$out/model" cold-strategy "$out/work.tsv" "$mode" "$rep" > "$out/result"
      fi
      awk -F '\t' -v id="$id" -v rep="$rep" '$1==id && $2=="direct" && $3==rep {print $5}' "$run/holdout-timing.tsv" | cmp - "$out/result"
      printf '%s\t%s\t%s\t%s\n' "$id" "$mode" "$rep" "$(cat "$out/time")" >> "$out/measurements.tsv"
    done
  done
done < "$run/holdout.tsv"
test "$(wc -l < "$out/measurements.tsv")" = 96
printf 'invalid holdout 4096 dense\n' > "$out/invalid-strategy.tsv"
rc=0
"$out/model" cold-strategy "$out/invalid-strategy.tsv" sequential 1 > "$out/invalid-strategy.log" 2>&1 || rc=$?
test "$rc" -ne 0
printf '%s\n' "$rc" > "$out/invalid-strategy.exit"
