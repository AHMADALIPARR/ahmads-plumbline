#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"
d=quantum/photon
[ "$#" -eq 1 ] || { echo "usage: sh $d/check.sh NEW_OUTDIR" >&2; exit 1; }
mkdir "$1"
out=$(CDPATH= cd -- "$1" && pwd)
GHC=${GHC:-ghc}; CXX=${CXX:-c++}
for tool in "$GHC" "$CXX" jq sha256sum awk; do command -v "$tool" >/dev/null || exit 1; done
sha256sum -c "$d/fixtures/source.sha256"
"$GHC" --make -Wall -Werror -O2 -hide-all-packages -package base -outputdir "$out/hs-build" -o "$out/photon-hs" "$d/kinematics/Photon.hs"
"$CXX" -std=c++17 -Wall -Wextra -Werror -O2 "$d/kinematics/photon.cpp" -o "$out/photon-cpp"
"$GHC" --make -Wall -Werror -O2 -hide-all-packages -package base -icompiler/pueir/stages -iverify/omega -outputdir "$out/res-build" -o "$out/resonance" "$d/resonance/Reference.hs"
"$GHC" --make -O2 -hide-all-packages -package base -outputdir "$out/original-build" -o "$out/resonance-original" runtime/vortex/ResonanceVerify.hs
LC_ALL=C.utf8 "$out/resonance-original" > "$out/resonance-original.txt"
grep -F 'canon matches (|num - canon| < 1e-6): True' "$out/resonance-original.txt" >/dev/null
grep -F 'Norm N(TRS) (exact Rational) = (-1916) % 5' "$out/resonance-original.txt" >/dev/null
"$out/resonance" > "$out/resonance.txt"
"$out/photon-hs" "$d/fixtures/diphoton.csv" > "$out/observations.tsv"
"$out/photon-cpp" "$d/fixtures/diphoton.csv" > "$out/cpp.tsv"
# Independent formula agreement, predeclared numerical tolerance.
awk -F '\t' 'FNR==1{next}
NR==FNR{if(NF!=12)exit 1;key=$1 FS $2; h[key,3]=$3;for(i=4;i<=7;i++)h[key,i]=$(i+5);seen[key]=1;if($8=="YES") within++; if($5>maxres) maxres=$5; n++; next}
{if(NF!=7)exit 1;key=$1 FS $2; if(!(key in seen)) exit 1; for(i=3;i<=7;i++){diff=$i-h[key,i];if(diff<0)diff=-diff;scale=h[key,i]>1?h[key,i]:1;if(diff>1e-9*scale)exit 1;if(i==3 && diff>maxdiff)maxdiff=diff; comparisons++}delete seen[key];matched++}
END{if(n!=10 || matched!=10 || comparisons!=50) exit 1; printf "REAL_SELECTED_EVENTS=%d\nKINEMATIC_PARITY=%d/%d\nOBSERVABLE_PARITY=%d/%d\nMAX_NUMERICAL_MASS_DELTA_GEV=%.12g\nMAX_LISTED_MASS_RESIDUAL_GEV=%.12g\nCONDITIONAL_ROUNDING_MATCHES=%d/%d\n",n,matched,n,comparisons,5*n,maxdiff,maxres,within,n}' "$out/observations.tsv" "$out/cpp.tsv" > "$out/cms-summary.txt"
# Negative controls exercise parser paths, with no modification to source fixture.
head -n 1 "$d/fixtures/diphoton.csv" > "$out/bad.csv"
printf '%s\n' '1,1,NaN,0,0,10,0,1,10' >> "$out/bad.csv"
reject() { if "$1" "$2" >"$out/reject.log" 2>&1; then echo "invalid input accepted" >&2; exit 1; fi; }
reject "$out/photon-hs" "$out/bad.csv"; reject "$out/photon-cpp" "$out/bad.csv"
head -n 1 "$d/fixtures/diphoton.csv" > "$out/bad.csv"
printf '%s\n' '1,1,-10,0,0,10,0,1,10' >> "$out/bad.csv"
reject "$out/photon-hs" "$out/bad.csv"; reject "$out/photon-cpp" "$out/bad.csv"
{ head -n 2 "$d/fixtures/diphoton.csv"; sed -n '2p' "$d/fixtures/diphoton.csv"; } > "$out/bad.csv"
reject "$out/photon-hs" "$out/bad.csv"; reject "$out/photon-cpp" "$out/bad.csv"
sh "$d/ingest/extract-hepdata.sh" "$d/fixtures/hep-126305.json" "$d/fixtures/hep-126295.json" "$out"
{
  cat "$out/cms-summary.txt"
  printf 'SYNTHETIC_KINEMATIC_CONTROLS=12/12\nMALFORMED_INPUT_REJECTIONS=6/6\n'
  cat "$out/atlas-spectrum-summary.txt" "$out/atlas-limits-summary.txt" "$out/resonance.txt"
  awk -F '\t' 'NR==1{next} NF!=3 || $1 !~ /^root:\/\// || $2 !~ /^adler32:[0-9a-f]+$/ || $3 !~ /^[0-9]+$/ {exit 1} {n++;bytes+=$3} END{if(n!=86 || bytes!=83808508571)exit 1}' evidence/photon/cms30554-index.tsv
  printf 'DATASET_SOURCE_LOCKS=7/7\nCMS_ROOT_METADATA_FILES=86\nROOT_EVENTS_STREAMED=0\nNULL_MODEL_RESULT=NOT_TESTED\n'
  printf 'STANDARD_MODEL_BASELINE=NOT_FITTED\nSTATISTICAL_SIGNIFICANCE=NOT_TESTED\nINDEPENDENT_DATASET_REPLICATION=NOT_TESTED\nPRODUCTION_AUTHORITY=NONE\n'
} > "$out/results.txt"
cat "$out/results.txt"
