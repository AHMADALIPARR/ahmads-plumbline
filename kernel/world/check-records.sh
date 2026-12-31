#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
out=$(CDPATH= cd -- "${1:?usage: check-records.sh GATE-OUTPUT}" && pwd)
(cd "$here"; sha256sum -c annotation.sha256 >/dev/null)
sh "$here/annotate.sh" "$out"
cmp "$here/evidence/world-records.migrated.tsv" "$out/world-records.tsv"
awk -F '\t' '
FNR==NR {source[substr($0,67)]=substr($0,1,64); next}
FNR==1 {if ($0!="EXPRESSION\tVALUE\tPROVENANCE\tAUTHORITY") exit 1; next}
{
    if (NF!=4 || $4!="UNADMITTED" || $1=="" || $2=="") exit 1
    n=split($3, refs, ";")
    for(i=1;i<=n;i++){
      if(split(refs[i], ref, "@")!=2 || !(ref[1] in source) || ref[2]!=source[ref[1]]) exit 1
    }
    count++
}
END {if(count!=23)exit 1}
' "$out/source.sha256" "$out/world-records.tsv"
printf 'VALUE_PROVENANCE_AUTHORITY_CHECK=23/23\n'
