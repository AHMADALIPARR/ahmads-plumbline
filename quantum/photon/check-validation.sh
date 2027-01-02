#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"
d=quantum/photon; e=evidence/photon/validation
[ "$#" -eq 1 ] || { echo "usage: sh $d/check-validation.sh NEW_OUTDIR" >&2; exit 1; }
mkdir "$1"; out=$(CDPATH= cd -- "$1" && pwd)
GHC=${GHC:-ghc}; CXX=${CXX:-c++}; ROOT_CONFIG=${ROOT_CONFIG:-root-config}
for t in "$GHC" "$CXX" "$ROOT_CONFIG" jq timeout sha256sum awk pkg-config; do command -v "$t" >/dev/null || { echo "BLOCKED: tool $t unavailable"; exit 1; }; done
sha256sum -c "$e/sources.sha256"
"$ROOT_CONFIG" --version
# shellcheck disable=SC2046
"$CXX" -Wall -Wextra -Werror -O2 $("$ROOT_CONFIG" --cflags) "$d/ingest/nanoaod.cpp" $("$ROOT_CONFIG" --libs) $(pkg-config --cflags --libs libcurl) -o "$out/nanoaod"
"$GHC" --make -Wall -Werror -O2 -hide-all-packages -package base -icompiler/pueir/stages -iverify/omega -i"$d/kinematics" -outputdir "$out/stats-build" -main-is Validation -o "$out/validation" "$d/statistics/Validation.hs" "$d/kinematics/Photon.hs"
"$out/validation" --self-test > "$out/synthetic-controls.txt"
"$GHC" --make -Wall -Werror -O2 -hide-all-packages -package base -outputdir "$out/hs-build" -o "$out/photon-hs" "$d/kinematics/Photon.hs"
"$CXX" -std=c++17 -Wall -Wextra -Werror -O2 "$d/kinematics/photon.cpp" -o "$out/photon-cpp"
jq -r 'to_entries[]|.key as $run|.value[]|[$run,.[0],.[1]]|@tsv' "$d/fixtures/validation/Cert_271036-284044_13TeV_Legacy2016_Collisions16_JSON.txt" > "$out/cert.tsv"
printf 'dataset\tsplit\ttransport\texit\n' > "$out/transport.tsv"
fail=0
# The preregistered file assignment was fixed before event inspection.
{ awk -F "\t" 'NR>1 && $2=="development"' "$e/batches.tsv"; tail -n +2 "$e/development-extension.tsv"; } > "$out/batches.tsv"
while IFS="$(printf '\t')" read -r dataset split uri checksum size; do
    kind=mc; [ "$dataset" != CMS30554 ] || kind=data
    name=${uri##*/}; batch="$out/$dataset-$split-${name%.root}"; mkdir "$batch"
    actual="$uri"
    if XRD_REQUESTTIMEOUT=20 XRD_CONNECTIONWINDOW=5 XRD_CONNECTIONRETRY=1 timeout 120 "$out/nanoaod" "$kind" "$split" "$actual" "$out/cert.tsv" "$batch/events.partial" "$batch/summary.partial" >"$batch/xrootd.log" 2>&1; then
        printf '%s\t%s\tXROOTD\t0\n' "$dataset" "$split" >> "$out/transport.tsv"
    else
        rc=$?; printf '%s\t%s\tXROOTD\t%s\n' "$dataset" "$split" "$rc" >> "$out/transport.tsv"
        rm -f "$batch/events.partial" "$batch/summary.partial"
        actual="https://opendata.cern.ch/${uri#root://eospublic.cern.ch//}"
        if timeout 120 "$out/nanoaod" "$kind" "$split" "$actual" "$out/cert.tsv" "$batch/events.partial" "$batch/summary.partial" >"$batch/https.log" 2>&1; then
            printf '%s\t%s\tHTTPS_NATIVE_ROOT\t0\n' "$dataset" "$split" >> "$out/transport.tsv"
        else
            rc=$?; printf '%s\t%s\tHTTPS_NATIVE_ROOT\t%s\n' "$dataset" "$split" "$rc" >> "$out/transport.tsv"
            rm -f "$batch/events.partial" "$batch/summary.partial"
            if timeout 360 "$out/nanoaod" "$kind" "$split" "$actual" "$out/cert.tsv" "$batch/events.partial" "$batch/summary.partial" "$size" >"$batch/https-range.log" 2>&1; then
                printf '%s\t%s\tHTTPS_RANGE_ROOT\t0\n' "$dataset" "$split" >> "$out/transport.tsv"
            else
                rc=$?; printf '%s\t%s\tHTTPS_RANGE_ROOT\t%s\n' "$dataset" "$split" "$rc" >> "$out/transport.tsv"
                rm -f "$batch/events.partial" "$batch/summary.partial"
                fail=1; continue
            fi
        fi
    fi
    mv "$batch/events.partial" "$batch/events.tsv"; mv "$batch/summary.partial" "$batch/summary.tsv"
    sh "$d/statistics/replay-batch.sh" "$batch" "$out/validation" "$out/photon-hs" "$out/photon-cpp"
done < "$out/batches.tsv"
cat "$out/transport.tsv"
sh "$d/statistics/pool-development.sh" "$out" "$out/validation"
echo "HOLDOUT_ANALYSIS=WITHHELD"
echo "SIGNIFICANCE=WITHHELD_FULL_BACKGROUND_AND_CALIBRATION"
exit "$fail"
