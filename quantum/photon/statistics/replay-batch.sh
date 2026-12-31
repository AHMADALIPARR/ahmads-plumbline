#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
[ "$#" -eq 4 ] || { echo 'usage: replay-batch.sh BATCH_DIR VALIDATION_BIN HASKELL_BIN CPP_BIN' >&2; exit 1; }
batch=$1 validator=$2 hs=$3 cpp=$4
[ -f "$batch/events.tsv" ] && [ -f "$batch/summary.tsv" ]
# Only finalized, complete batches may contribute.
awk -F '\t' 'NR==2 {if($5!=($4<50000?$4:50000))exit 1; n=$9} END{if(NR!=2)exit 1;print n}' "$batch/summary.tsv" > "$batch/selected-count"
selected=$(cat "$batch/selected-count")
[ "$(( $(wc -l < "$batch/events.tsv") - 1 ))" -eq "$selected" ]
if [ "$selected" -eq 0 ]; then echo "NO_SELECTED_EVENTS" > "$batch/validation.tsv"; exit 0; fi
"$validator" "$batch/events.tsv" > "$batch/validation.tsv"
# M in this derived CSV is a ROOT-reconstructed reference, not an independent measurement.
{ printf 'Run,Event,pt1,eta1,phi1,pt2,eta2,phi2,M\n'; awk -F '\t' 'NR>1{OFS=",";print $5,$7,$8,$9,$10,$12,$13,$14,$19}' "$batch/events.tsv"; } > "$batch/root-reference.csv"
"$hs" "$batch/root-reference.csv" > "$batch/haskell.tsv"
"$cpp" "$batch/root-reference.csv" > "$batch/cpp.tsv"
awk -F '\t' 'FNR==1{next} NR==FNR{key=$1 FS $2; h[key,3]=$3;for(i=4;i<=7;i++)h[key,i]=$(i+5);seen[key]=1;n++;next}
{key=$1 FS $2;if(!(key in seen))exit 1;for(i=3;i<=7;i++){d=$i-h[key,i];if(d<0)d=-d;scale=h[key,i]>1?h[key,i]:1;if(d>1e-9*scale)exit 1;c++}delete seen[key];matched++}
END{if(n!=matched||c!=5*n||n==0)exit 1;printf "observable_parity\t%d/%d\n",c,5*n}' "$batch/haskell.tsv" "$batch/cpp.tsv" >> "$batch/validation.tsv"
