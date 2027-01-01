#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
[ "$#" = 4 ] || { echo 'usage: admission.sh VERIFIED_ARCHIVE_ROOT NATIVE_BUILD GO_EXECUTABLE NEW_OUTPUT' >&2;exit 2; }
a=$(realpath "$1");b=$(realpath "$2");go=$(realpath "$3");mkdir "$4";out=$(realpath "$4")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd);cd "$root"
d=research/oneiric/dreamplanet
o="$a/oneiric/oneiric-final2"; v="$a/vasm001/native-fresh"
export DREAMPLANET_FIXTURE_DIR="$b/fixtures"
hash(){ sha256sum "$1"|cut -d' ' -f1; }
# Verify the retained prior Go-admitted positive and mismatch streams with the current executable.
for file in forecast-policy.tsv sources.tsv forecast-reference.tsv;do cp "$o/$file" "$out/prior-$file";done
cp "$o/forecast-admitted/positive.bin" "$out/prior-positive.bin"
cp "$o/forecast-admitted/counterexamples.bin" "$out/prior-negative.bin"
hash "$out/prior-forecast-policy.tsv" > "$out/prior-anchor.txt"
"$go" --tensor-check "$out/prior-forecast-policy.tsv" "$(cat "$out/prior-anchor.txt")" "$out/prior-sources.tsv" "$out/prior-forecast-reference.tsv" "$out/prior-positive.bin" "$out/prior-negative.bin" > "$out/prior-readback.tsv"
cmp "$o/forecast-readback.tsv" "$out/prior-readback.tsv"
# Original Go Omega payload verifier; encode only the nine pinned existing stage payloads.
i=0;for f in input-raw s1-Field s2-Polynomial s3-Resonance s4-PrimeMask s5-Boundary s6-PIRTM s7-BDD s8-Quantum;do printf "%s\t" "$i";printf "%s" "$(cat "evidence/compiler/analysis/payloads/$f.txt")"|od -An -tx1 -v|tr -d " \n";printf "\n";i=$((i+1));done > "$out/omega.tsv"
"$go" --omega-trace "$out/omega.tsv" > "$out/omega-readback.tsv"
[ "$(grep -c "^S[1-8]_TRANSITION_VERIFIED=true$" "$out/omega-readback.tsv")" -eq 8 ]
grep -x "BDD_TARGET_TRUTH_TABLE=false" "$out/omega-readback.tsv";grep -x "INPUT_CIRCUIT_SEMANTIC_EQUIVALENCE=NOT_ESTABLISHED" "$out/omega-readback.tsv"
awk -F "\t" -v OFS="\t" 'NR==5{$2=$2 "21"}{print}' "$out/omega.tsv" > "$out/omega-tampered.tsv"
# Retain computational output from independent PUEIR reference and the original VM evidence.
"$v/reference" check "$v/requests.sexp" > "$out/pueir.tsv";cmp "$v/pueir.tsv" "$out/pueir.tsv"
"$b/dreamplanet-native" gf-table > "$out/gf-native.hex"
awk -F '\t' '$1=="M"{printf "%02x",$4}END{print ""}' "$a/parr/parr-native-final2/static.tsv" > "$out/gf-reference.hex"
cmp "$out/gf-native.hex" "$out/gf-reference.hex"
: > "$out/native-traces.tsv";: > "$out/expected-traces.tsv"
while IFS="$(printf '\t')" read -r id width seed trace;do
 answer=$("$b/dreamplanet-native" ca "$id")
 printf '%s\t%s\t%s\t%s\n' "$id" "$width" "$seed" "$answer" >> "$out/native-traces.tsv"
 expected=$(printf '%s\n' "$trace"|awk -v w="$width" '{for(i=1;i<=length($0);i+=w)printf "%s%s",i==1?"":"|",substr($0,i,w);print ""}')
 printf '%s\t%s\t%s\t%s\n' "$id" "$width" "$seed" "$expected" >> "$out/expected-traces.tsv"
done < "$b/scenarios.tsv"
cmp "$out/native-traces.tsv" "$out/expected-traces.tsv"
: > "$out/vm.tsv"
for id in 0 1;do
 if [ "$id" = 0 ];then img=poly01;else img=poly02;fi
 observed=$("$b/dreamplanet-native" vm "$id")
 printf '%s\t%s\n' "$id" "$observed" >> "$out/vm.tsv"
 printf '%s\n' "$observed" | awk -F '\t' -v rc="$id" -v h="$(hash "$v/images/$img.vm-canonical.log")" '{if($1!=rc||$2!=21||$3!=h||length($4)!=64)exit 1}'
done
"$b/dreamplanet-native" authority > "$out/authority.tsv";grep -x 1 "$out/authority.tsv"
sha256sum "$d/native/kernel.cpp" "$d/native/gf.cpp" "$d/native/cli.cpp" "$b/fixtures.inc" > "$out/native-provenance.sha256"
sha256sum "$a/sta001/integrated/rule90/haskell.tsv" "$o/train.tsv" > "$out/reference-provenance.sha256"
# Paths themselves are not provenance identities; hash content columns only.
c=$(awk '{print $1}' "$out/native-provenance.sha256"|sha256sum|cut -d' ' -f1)
r=$(awk '{print $1}' "$out/reference-provenance.sha256"|sha256sum|cut -d' ' -f1)
printf 'DREAMPLANET_NATIVE\t%s\nSTA_REFERENCE\t%s\nDELIBERATE_FALSE_CONTROL\t%s\n' "$c" "$r" "$c" > "$out/sources.tsv"
records(){
 awk -F '\t' -v OFS='\t' -v backend="$2" -v dig="$3" '
 function csv(s, i,x){x=substr(s,1,1);for(i=2;i<=length(s);i++)x=x "," substr(s,i,1);return x}
 {n=split($4,s,"|");if(n!=13)exit 1;for(t=2;t<=n;t++){if(length(s[t])!=$2)exit 1;id=$1 "_" (t-1);print "SYMBOLIC_TRANSFER",$2,"BIT","DREAMPLANET_RULE90","I_" id "_" s[t-1],csv(s[t]),"EXACT","0","Q_" id,backend,dig}}' "$1"
}
records "$out/expected-traces.tsv" STA_REFERENCE "$r" > "$out/reference.tsv"
records "$out/native-traces.tsv" DREAMPLANET_NATIVE "$c" > "$out/candidates.tsv"
# An explicit false candidate exercises the existing mismatch lane.
awk -F '\t' -v OFS='\t' 'NR==1{$5=$5 "_NEG";$9=$9 "_NEG";print}' "$out/reference.tsv" >> "$out/reference-extra.tsv"
cat "$out/reference-extra.tsv" >> "$out/reference.tsv"
awk -F '\t' -v OFS='\t' -v d="$c" 'NR==1{gsub(/0/,"x",$6);gsub(/1/,"0",$6);gsub(/x/,"1",$6);$10="DELIBERATE_FALSE_CONTROL";$11=d;print}' "$out/reference-extra.tsv" >> "$out/candidates.tsv"
printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(hash "$out/sources.tsv")" "$(hash "$out/reference.tsv")" > "$out/policy.tsv"
hash "$out/policy.tsv" > "$out/anchor.txt"
"$go" --tensor-admit "$out/policy.tsv" "$(cat "$out/anchor.txt")" "$out/sources.tsv" "$out/reference.tsv" "$out/candidates.tsv" "$out/admitted" > "$out/admit.log"
"$go" --tensor-check "$out/policy.tsv" "$(cat "$out/anchor.txt")" "$out/sources.tsv" "$out/reference.tsv" "$out/admitted/positive.bin" "$out/admitted/counterexamples.bin" > "$out/readback.tsv"
grep -Fx "$(printf 'POSITIVE\t96')" "$out/admitted/admission.tsv"
grep -Fx "$(printf 'COUNTEREXAMPLES\t1')" "$out/admitted/admission.tsv"
for metric in DUPLICATE MALFORMED UNAUTHORIZED UNQUALIFIED;do grep -Fx "$(printf '%s\t0' "$metric")" "$out/admitted/admission.tsv";done
cp "$out/admitted/positive.bin" "$out/tampered.bin";printf 'tampered' >> "$out/tampered.bin"
# Immutable archived fixtures stay outside the project; only the new disposable stream is changed.
printf 'OMEGA_TRANSPORT_TRANSITIONS\t8/8\nGO_PRIOR_QUALIFIED\t480\nGO_PRIOR_REFUTED\t1\nGO_NEW_QUALIFIED\t96\nGO_NEW_REFUTED\t1\nNATIVE_GENERATIONS\t96\nNATIVE_GF_CASES\t65536\nVM_ZERO_RESIDUAL\t2/2\nAUTHORITY_DENIED\t1\nG7\tUNSEALED\n' > "$out/qualification.tsv"
(cd "$out";sha256sum gf-native.hex native-traces.tsv expected-traces.tsv vm.tsv authority.tsv omega-readback.tsv prior-readback.tsv readback.tsv admitted/positive.bin admitted/counterexamples.bin admitted/qualified.tsv admitted/mismatches.tsv qualification.tsv > replay.sha256)
cat "$out/qualification.tsv"
