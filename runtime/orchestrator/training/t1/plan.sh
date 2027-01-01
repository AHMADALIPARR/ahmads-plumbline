#!/bin/sh
# Independent experiment design. Only the trusted runner knows the mapping.
set -eu
out=$1
(
 i=0; while [ "$i" -lt 256 ]; do
   order=$(printf 'T1-order-v1:%s' "$i" | sha256sum | cut -d' ' -f1)
   label=$(printf 'T1-label-v1:%s' "$i" | sha256sum | cut -d' ' -f1)
   printf '%s\tctx-%s\n' "$order" "$label"
   i=$((i+1))
 done
) | sort | awk -F '\t' '{printf "%d\t%s\n",NR-1,$2}' > "$out/context-map.tsv"
awk 'BEGIN {for(r=0;r<256;r++) {printf "%d\t00010111\t1\n",r;printf "%d\t11101000\t1\n",r;printf "%d\t00000000\t1\n",r}}' > "$out/train-plan.tsv"
printf 'w05a\t00100\t4\nw05b\t01011\t4\nw09a\t000010000\t4\nw09b\t010110101\t4\nw17a\t00000000100000000\t4\nw17b\t01011000101101001\t4\n' > "$out/query-plan.tsv"
