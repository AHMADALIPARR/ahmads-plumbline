#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 5 ] || { echo "usage: persist-all-verified.sh VERIFIED_T1.core FROZEN_PREDICTIONS GO_QUALIFIED.tsv VERIFIED_CONTINUATION NEW_OUTPUT" >&2; exit 2; }
t1=$(realpath "$1"); pred=$(realpath "$2"); qualified=$(realpath "$3"); previous=$(realpath "$4")
mkdir "$5"; out=$(realpath "$5")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd)
cd "$root"
d=runtime/orchestrator/training/t4b/learning
ghc=${GHC:-ghc};sbcl=${SBCL:-sbcl}
tmp=$(mktemp -d);trap 'rm -rf "$tmp"' EXIT
(cd "$pred" && sha256sum -c frozen.sha256)
cmp "$d/expanded-tasks.tsv" "$pred/tasks.tsv"
cmp "$previous/continued.tsv" "$previous/continued-hs.tsv"
cmp "$previous/continued-events.txt" "$previous/continued-hs-events.txt"
cmp "$previous/continued-spec.tsv" "$previous/continued-hs-spec.tsv"
# Only matching pretrained claims in the independently read-back Go stream.
# Retain supplied-law confirmations separately from acquired catalog hypotheses.
awk -F '\t' -v OFS='\t' '
NR==FNR {
 if ($1=="pretrained" && $3!="ABSTAIN") {
   sign[$2]=($3~/TRUE$/?1:0); kind[$2]=($3~/^HYPOTHESIS_/? "ACQUIRED_HYPOTHESIS":"SUPPLIED_LAW_CONFIRMATION")
 }
 next
}
$1=="SYMBOLIC_TRANSFER" && $9=="pretrained-v1" && ($4 in sign) {
 if (NF!=12 || $6!=sign[$4] || length($12)!=64 || $12~/[^0-9a-f]/ || seen[$4]++) exit 1
 print $4,kind[$4],$6,$12
}
' "$pred/predictions.tsv" "$qualified" > "$tmp/observations.tsv"
sort "$tmp/observations.tsv" > "$out/observation-classes.tsv"
awk -F '\t' -v OFS='\t' '$2=="ACQUIRED_HYPOTHESIS"{print $1,$3,$4}' "$out/observation-classes.tsv" > "$out/acquired-only.tsv"
cmp "$previous/admitted-observations.tsv" "$out/acquired-only.tsv"
awk -F '\t' '{n[$2]++}END{if(n["ACQUIRED_HYPOTHESIS"]!=4||n["SUPPLIED_LAW_CONFIRMATION"]!=6)exit 1}' "$out/observation-classes.tsv"
cut -f1,3,4 "$out/observation-classes.tsv" > "$out/admitted-observations.tsv"
awk -F '\t' -v OFS='\t' '
{
 sign=($2=="1"?"T":"F")
 print "SEED","OBS_" $1 "_" sign
 print "RULE","SYMMETRY_" $1,"REVERSE_" $1 "_" sign,"OBS_" $1 "_" sign
}
END {print "CHECKPOINT","CONTINUED"}
' "$out/admitted-observations.tsv" > "$out/continuation.tsv"
cat "$pred/pretrained-fixture.tsv" "$out/continuation.tsv" > "$out/complete-fixture.tsv"
"$sbcl" --script kernel/inhibition/measure.lisp "$out/complete-fixture.tsv" "$out/continued.tsv" "$out/continued-events.txt" "$out/continued-spec.tsv" > "$out/qa5.log" 2>&1
"$ghc" -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$tmp" -o "$tmp/ref" kernel/inhibition/Reference.hs > "$tmp/build.log" 2>&1
"$tmp/ref" "$out/complete-fixture.tsv" "$out/continued-hs.tsv" "$out/continued-hs-events.txt" "$out/continued-hs-spec.tsv"
cmp "$out/continued.tsv" "$out/continued-hs.tsv"
cmp "$out/continued-events.txt" "$out/continued-hs-events.txt"
cmp "$out/continued-spec.tsv" "$out/continued-hs-spec.tsv"
cp "$previous/t1-after.tsv" "$out/t1-after.tsv"
sh "$d/persist-admitted.sh" "$t1" "$out" "$out/post-admit"
{
 printf 'ACQUIRED_HYPOTHESES\t%s\nSUPPLIED_LAW_CONFIRMATIONS\t%s\n' "$(grep -c ACQUIRED_HYPOTHESIS "$out/observation-classes.tsv")" "$(grep -c SUPPLIED_LAW_CONFIRMATION "$out/observation-classes.tsv")"
 cat "$out/post-admit/qualification.tsv"
} > "$out/qualification.tsv"
cat "$out/qualification.tsv"
