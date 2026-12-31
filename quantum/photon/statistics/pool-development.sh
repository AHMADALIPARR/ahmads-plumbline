#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
[ "$#" -eq 2 ] || { echo 'usage: pool-development.sh BATCH_PARENT VALIDATION_BIN' >&2; exit 1; }
out=$1; validator=$2
for dataset in CMS30554 CMS34121; do
    pooled="$out/$dataset-development-pooled.tsv"
    first=1
    : > "$pooled"
    for batch in "$out"/"$dataset"-development-*; do
        [ -d "$batch" ] && [ -f "$batch/events.tsv" ] && [ -f "$batch/summary.tsv" ] && [ -f "$batch/validation.tsv" ] || continue
        awk -F '\t' -v dataset="$dataset" 'NR==2{if($1!=dataset||$2!="development")exit 1}END{if(NR!=2)exit 1}' "$batch/summary.tsv"
        if [ "$first" = 1 ]; then head -n 1 "$batch/events.tsv" >> "$pooled"; first=0; fi
        tail -n +2 "$batch/events.tsv" >> "$pooled"
    done
    [ "$first" = 0 ] || { echo "NO_COMPLETE_BATCHES=$dataset"; exit 1; }
    if [ "$(wc -l < "$pooled")" -gt 1 ]; then
        "$validator" --development "$pooled" > "$out/$dataset-development-pooled-analysis.tsv"
    else
        echo "NO_SELECTED_EVENTS" > "$out/$dataset-development-pooled-analysis.tsv"
    fi
done
p=$(awk -F '\t' '$1=="target"{print $2}' "$out/CMS34121-development-pooled-analysis.tsv")
if [ -n "$p" ] && [ "$p" != UNAVAILABLE ] && [ "$p" != 0 ]; then
    "$validator" --power "$p" > "$out/power-planning.tsv"
else
    echo "POWER=UNAVAILABLE" > "$out/power-planning.tsv"
fi
