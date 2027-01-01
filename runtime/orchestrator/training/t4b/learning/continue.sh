#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 3 ] || { echo "usage: continue.sh FROZEN_PREDICTIONS GO_QUALIFIED.tsv NEW_OUTPUT" >&2; exit 2; }
pred=$(realpath "$1"); qualified=$(realpath "$2")
mkdir "$3"; out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd)
cd "$root"
ghc=${GHC:-ghc};sbcl=${SBCL:-sbcl}
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
(cd "$pred" && sha256sum -c frozen.sha256)
printf '%s  %s\n' "$(cat "$pred/core.sha256")" "$pred/transfer.core" | sha256sum -c -
# Continue from matching pretrained hypotheses only. No mismatch can enter as an observation.
awk -F '\t' -v OFS='\t' '
NR==FNR {if ($1=="pretrained" && $3 ~ /^HYPOTHESIS_/) hypotheses[$2]=($3=="HYPOTHESIS_TRUE"?1:0);next}
$1=="SYMBOLIC_TRANSFER" && $9=="pretrained-v1" && ($4 in hypotheses) {
 if (NF!=12 || $6!=hypotheses[$4] || length($12)!=64 || $12~/[^0-9a-f]/ || seen[$4]++) exit 1
 print $4,$6,$12
}' "$pred/predictions.tsv" "$qualified" > "$tmp/observations.tsv"
sort "$tmp/observations.tsv" > "$out/admitted-observations.tsv"
test -s "$out/admitted-observations.tsv"
awk -F '\t' -v OFS='\t' '
{
 sign=($2=="1"?"T":"F")
 print "SEED","OBS_" $1 "_" sign
 print "RULE","SYMMETRY_" $1,"REVERSE_" $1 "_" sign,"OBS_" $1 "_" sign
}
END {print "CHECKPOINT","CONTINUED"}
' "$out/admitted-observations.tsv" > "$out/continuation.tsv"
cat "$pred/pretrained-fixture.tsv" "$out/continuation.tsv" > "$out/complete-fixture.tsv"
"$sbcl" --core "$pred/transfer.core" "$out/continuation.tsv" "$out/continued.tsv" "$out/continued-events.txt" "$out/continued-spec.tsv" "$out/after-state.txt" "$out/t1-after.tsv" > "$out/restore.log" 2>&1 || { tail -60 "$out/restore.log"; exit 1; }
cmp "$pred/before-state.txt" "$out/after-state.txt"
cmp "$pred/t1-before.tsv" "$out/t1-after.tsv"
"$ghc" -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$tmp" -o "$tmp/ref" kernel/inhibition/Reference.hs > "$tmp/build.log" 2>&1
"$tmp/ref" "$out/complete-fixture.tsv" "$out/continued-hs.tsv" "$out/continued-hs-events.txt" "$out/continued-hs-spec.tsv"
cmp "$out/continued.tsv" "$out/continued-hs.tsv"
cmp "$out/continued-events.txt" "$out/continued-hs-events.txt"
cmp "$out/continued-spec.tsv" "$out/continued-hs-spec.tsv"
awk -F '\t' '
NR==FNR {expected["REVERSE_" $1 "_" ($2=="1"?"T":"F")]=1;next}
$3=="ACTIVE" && $4~/^REVERSE_/ {
 if ($2!="CONTINUED" || !($4 in expected)) exit 1
 observed[$4]=1
}
END { for(k in expected) if(!observed[k]) exit 1 }
' "$out/admitted-observations.tsv" "$out/continued.tsv"
printf 'T1_RESTORED_RECORDS\t%s\nTRANSFER_STATE_DRIFT\t0\nCONTINUED_OBSERVATIONS\t%s\nCONTINUED_FRESH_REVERSE_QUERIES\t%s\nCONTINUATION_REFERENCE_PARITY\t3/3\n' "$(wc -l < "$out/t1-after.tsv")" "$(wc -l < "$out/admitted-observations.tsv")" "$(grep -Ec 'CONTINUED.*ACTIVE.*REVERSE_' "$out/continued.tsv")" > "$out/qualification.tsv"
cat "$out/qualification.tsv"
