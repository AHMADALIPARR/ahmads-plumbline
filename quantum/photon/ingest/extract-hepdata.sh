#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
[ "$#" -eq 3 ] || { echo 'usage: extract-hepdata.sh TABLE11.json TABLE1.json OUTDIR' >&2; exit 1; }
spectrum=$1 limits=$2 out=$3
jq -e '
  .doi=="10.17182/hepdata.100161.v2/t11" and .table_license.name=="CC0" and
  .headers[0].name=="Mass [GeV]" and .headers[1].name=="Events / 1 GeV" and
  .qualifiers["SQRT(S)"][0].value=="13000 GeV" and (.values|length)==2251 and
  all(.values[]; (.x|length)==1 and (.y|length)==1 and .y[0].group==0)
' "$spectrum" >/dev/null
jq -e '
  .doi=="10.17182/hepdata.100161.v2/t1" and .table_license.name=="CC0" and
  .headers[1].name=="Cross section upper limit at 95% CL [fb]" and
  .qualifiers.Limit[0].value=="Observed" and .qualifiers.Limit[1].value=="Expected" and
  (.values|length)==143 and
  all(.values[]; (.x|length)==1 and (.y|length)==2 and .y[0].group==0 and .y[1].group==1)
' "$limits" >/dev/null
jq -r '.values[] | [.x[0].low,.x[0].high,.y[0].value]|@tsv' "$spectrum" > "$out/atlas-spectrum.tsv"
jq -r '.values[] | [.x[0].value,.y[0].value,.y[1].value]|@tsv' "$limits" > "$out/atlas-limits.tsv"
# Validate the measured bin geometry and counts; no fit or resonance hypothesis.
awk -F '\t' 'NF!=3 || $1 !~ /^[0-9]+$/ || $2 !~ /^[0-9]+$/ || $3 !~ /^[0-9]+$/ || $2-$1!=1 || (NR>1 && $1!=last) {exit 1}
NR==1 {first=$1} {last=$2; count+=$3}
END {if(NR!=2251 || first!=150 || last!=2401) exit 1; printf "ATLAS_SPECTRUM_BINS=%d\nATLAS_SPECTRUM_EVENTS=%.0f\n",NR,count}' "$out/atlas-spectrum.tsv" > "$out/atlas-spectrum-summary.txt"
awk -F '\t' 'NF!=3 || $1 !~ /^[0-9]+([.][0-9]+)?$/ || $2 !~ /^[0-9]+([.][0-9]+)?([Ee][+-]?[0-9]+)?$/ || $3 !~ /^[0-9]+([.][0-9]+)?([Ee][+-]?[0-9]+)?$/ || $2<=0 || $3<=0 || (NR>1 && $1<=last) {exit 1}
NR==1{first=$1}{last=$1}
END{if(NR!=143 || first!=160 || last!=3000) exit 1; printf "ATLAS_LIMIT_POINTS=%d\n",NR}' "$out/atlas-limits.tsv" > "$out/atlas-limits-summary.txt"
