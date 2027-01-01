#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" = 1 ] || exit 2
out=$(CDPATH='' cd "$1" && pwd)
"$out/model" bounded-check >"$out/bounded-check.tsv"
test "$(wc -l <"$out/bounded-check.tsv")" = 9
printf 'ticks\tmethod\ttrial\telapsed_ns\tchecksum\n' >"$out/bounded-warm.tsv"
"$out/model" bounded-warm >>"$out/bounded-warm.tsv"
printf 'ticks\tmethod\ttrial\telapsed_ns\tpeak_rss_kib\tchecksum\n' >"$out/bounded-cold.tsv"
for n in 16 64 256; do
 for mode in direct sequential; do
  for trial in 1 2 3; do
   "$out/measure" "$out/bounded-time" "$out/model" bounded "$mode" "$n" "$trial" >"$out/bounded-result"
   printf '%s\t%s\t%s\t%s\t%s\n' "$n" "$mode" "$trial" "$(cat "$out/bounded-time")" "$(cat "$out/bounded-result")" >>"$out/bounded-cold.tsv"
  done
 done
done
awk -F '\t' 'NR==FNR {if(FNR>1){k=$1 FS $3;if($2=="direct")d[k]=$5;else{if(!(k in d)||d[k]!=$5)exit 1;m++}warm[$1 FS $2 FS $3]=$5}next} FNR>1{if(warm[$1 FS $2 FS $3]!=$6)exit 1;n++} END{if(n!=18||m!=9)exit 1}' "$out/bounded-warm.tsv" "$out/bounded-cold.tsv"
