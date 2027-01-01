#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
[ "$#" -eq 2 ] || { echo "usage: $0 QUALIFIED.tsv NEW_OUTPUT_DIR" >&2; exit 2; }
qualified=$(realpath "$1")
mkdir "$2"
out=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
cd "$root"
d=kernel/inhibition
sbcl=${SBCL:-sbcl}
ghc=${GHC:-ghc}
for tool in "$sbcl" "$ghc"; do command -v "$tool" >/dev/null; done
tmp=$(mktemp -d "${TMPDIR:-/tmp}/plumbline-t3-relations.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM

# Only the independently admitted Commutes records are inputs to this adapter.
# A false relationship is represented as a distinct positive fact REL_a_b_F,
# not as a negation-as-failure or a closed-world inference.
sort "$qualified" > "$tmp/ordered.tsv"
awk -F '\t' -v OFS='\t' -v dir="$out" '
function fail(msg) { print msg > "/dev/stderr"; exit 1 }
function atom(a,b,s) { return "REL_" a "_" b "_" s }
function rules(a,b) {
  print "RULE","SYM_" a "_" b "_T",atom(b,a,"T"),atom(a,b,"T") > fixture
  print "RULE","SYM_" a "_" b "_F",atom(b,a,"F"),atom(a,b,"F") > fixture
}
BEGIN { fixture=dir "/fixture.tsv"; queries=dir "/queries.tsv"; train=dir "/training.tsv" }
$1 ~ /^\(commutes / {
  if (NF!=4 || $1 !~ /^\(commutes \(eca [0-9]+\) \(eca [0-9]+\)\)$/ ||
      ($2!="TRUE" && $2!="FALSE") || ($2=="TRUE" && $3!="-") || ($2=="FALSE" && (length($3)!=5 || $3 ~ /[^01]/)) || length($4)!=64 || $4 ~ /[^0-9a-f]/) fail("invalid relation record")
  s=$1; gsub(/[()]/,"",s); split(s,v," "); a=v[3]+0; b=v[5]+0
  if ($1 != "(commutes (eca " a ") (eca " b "))" || a<0 || b>255 || a>=b || seen[$1]++)
    fail("noncanonical or duplicate relation")
  if (n[$2]>=8) { if (!unused) {u=a; w=b; unused=1}; next }
  n[$2]++
  sign=substr($2,1,1)
  print $0 > train
  print "SEED",atom(a,b,sign) > fixture
  rules(a,b)
  print b,a > queries
  if (!first) { ca=a; cb=b; cs=sign; first=1 }
}
END {
  if (n["TRUE"]!=8 || n["FALSE"]!=8 || !unused) fail("insufficient distinct admitted relations")
  rules(u,w)
  print w,u > queries
  print "CHECKPOINT","BASELINE" > fixture
  wrong=(cs=="T"?"F":"T")
  print "CONFLICT",atom(ca,cb,wrong),atom(ca,cb,cs) > fixture
  print "HYP",atom(u,w,"T") > fixture
  print "CHECKPOINT","QUARANTINED" > fixture
  print atom(ca,cb,wrong),atom(cb,ca,wrong),atom(u,w,"T"),atom(w,u,"T") > (dir "/control-atoms.tsv")
}' "$tmp/ordered.tsv"
"$ghc" -Wall -Werror -O2 -hide-all-packages -package base -outputdir "$tmp" -o "$tmp/reference" "$d/Reference.hs" > "$out/compile.log" 2>&1
"$sbcl" --script "$d/measure.lisp" "$out/fixture.tsv" "$out/lisp.tsv" "$out/lisp-events.txt" "$out/lisp-spec.tsv" > "$out/native.log" 2>&1 || { tail -60 "$out/native.log" >&2; exit 1; }
"$tmp/reference" "$out/fixture.tsv" "$out/hs.tsv" "$out/hs-events.txt" "$out/hs-spec.tsv"
cmp "$out/lisp.tsv" "$out/hs.tsv"
cmp "$out/lisp-events.txt" "$out/hs-events.txt"
cmp "$out/lisp-spec.tsv" "$out/hs-spec.tsv"

# Resolve only authoritative atoms from withheld query keys. No held-out labels
# have been supplied to either native implementation.
awk -F '\t' -v OFS='\t' '
NR==FNR { if ($3=="ACTIVE") active[$2,$4]=1; next }
{
 t="REL_" $1 "_" $2 "_T"; f="REL_" $1 "_" $2 "_F"
 if (active["BASELINE",t]!=active["QUARANTINED",t] ||
     active["BASELINE",f]!=active["QUARANTINED",f] ||
     (active["QUARANTINED",t] && active["QUARANTINED",f])) exit 1
 print $1,$2,(active["QUARANTINED",t]?"TRUE":(active["QUARANTINED",f]?"FALSE":"ABSTAIN"))
}' "$out/lisp.tsv" "$out/queries.tsv" > "$out/predictions.tsv"
# Expected values are materialized after predictions; symmetry is a given law,
# not a learned theorem. Lookup the independent admitted forward truth values.
awk -F '\t' -v OFS='\t' '
NR==FNR { s=$1; gsub(/[()]/,"",s); split(s,v," "); truth[v[5],v[3]]=$2; next }
{ print $1,$2,(($1,$2) in truth?truth[$1,$2]:"ABSTAIN") }
' "$out/training.tsv" "$out/queries.tsv" > "$out/expected.tsv"
cmp "$out/expected.tsv" "$out/predictions.tsv"
awk -F '\t' '
NR==FNR {
 for (i=1;i<=NF;i++) bad[$i]=1
 h[$1]=1; h[$3]=1; reverse[$2]=1; reverse[$4]=1
 next
}
$3=="ACTIVE" { if (bad[$4]) exit 1; active[$2,$4]=1; ids[$4]=1 }
$2=="QUARANTINED" && $3=="HYPOTHESIS" { if ($4 in h) hyp[$4]=1 }
$2=="QUARANTINED" && $3=="METRIC" && ($4=="FALSE_ADMISSIONS" || $4=="VERIFIED_KNOWLEDGE_LOSS") { if ($5!=0) exit 1; metrics++ }
$1=="QUARANTINED" && $2=="HYPOTHESIS_ONLY" { if ($3 in reverse) speculative[$3]=1 }
END {
 for (k in h) if (!hyp[k]) exit 1
 for (k in reverse) if (!speculative[k]) exit 1
 for (k in ids) if (active["BASELINE",k]!=active["QUARANTINED",k]) exit 1
 if (metrics!=2) exit 1
}
' "$out/control-atoms.tsv" "$out/lisp.tsv" "$out/lisp-spec.tsv"
cut -f3 "$out/predictions.tsv" | sort | uniq -c > "$out/counts.txt"
printf 'RELATION_TRAINING=%s\nHELDOUT_REVERSE=%s\nUNSUPPORTED_ABSTENTION=%s\nQUARANTINED_HYPOTHESES=%s\nNATIVE_HASKELL_PARITY=3/3\n' "$(wc -l < "$out/training.tsv")" "$(grep -Ec 'TRUE|FALSE' "$out/predictions.tsv")" "$(grep -c ABSTAIN "$out/predictions.tsv")" "$(grep -c 'QUARANTINED.*HYPOTHESIS' "$out/lisp.tsv")" > "$out/results.txt"
cat "$out/results.txt"
