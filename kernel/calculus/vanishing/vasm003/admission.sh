#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Exact observation gate for the bounded independent-component composition.
set -eu
umask 077
export LC_ALL=C
[ "$#" = 3 ] || { echo 'usage: admission.sh VERIFIED_VASM001_ARCHIVE VASM003_RUN NEW_OUTPUT' >&2;exit 2; }
prior=$(realpath "$1");run=$(realpath "$2");mkdir "$3";out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd);cd "$root"
d=kernel/calculus/vanishing/vasm003;g="$prior/admission-fresh";a="$prior/authority/original-regression/plasma"
hash(){ sha256sum "$1"|cut -d' ' -f1; }
(cd "$prior";sha256sum -c archive.sha256) > "$out/previous-archive-identity.log"
(cd "$run";sha256sum -c replay.sha256) > "$out/native-identity.log"
"$prior/native-fresh/reference" check "$prior/native-fresh/requests.sexp" > "$out/independent-pueir.tsv"
cmp "$out/independent-pueir.tsv" "$prior/native-fresh/pueir.tsv"
awk -F '\t' '$1=="poly01"&&$5=="IDENTICALLY_ZERO"&&$6=="UNADMITTED"{a++}$1=="poly02"&&$5=="NOT_IDENTICALLY_ZERO"&&$6=="UNADMITTED"{b++}END{if(a!=1||b!=1)exit 1}' "$prior/native-fresh/pueir-semantic.tsv"
cmp "$run/n1.canonical.tsv" "$run/n16.canonical.tsv"
cmp "$run/n1.canonical.tsv" "$run/n64.canonical.tsv"
# Check actual component-local depth record using the exact prior
# instruction sequence. Never infer global stack equivalence.
awk -F '\t' 'NR>1{if($3<0||$4<0||$5>$3||$3!=prev)exit 1;prev=$4;if($4>peak)peak=$4;n++}END{if(n!=21||prev!=1||peak!=4)exit 1}' "$run/local-stack.tsv"
(cd "$prior/native-fresh";sha256sum pueir-semantic.tsv pueir.tsv images/poly01.text.bin images/poly02.text.bin) > "$out/reference-provenance.sha256"
ref=$(hash "$out/reference-provenance.sha256")
sha256sum "$d/admission.sh" "$d/native/sources.sha256" > "$out/candidate-provenance.sha256"
cand=$(hash "$out/candidate-provenance.sha256")
printf 'VASM003_PUEIR_REFERENCE\t%s\nVASM003_NATIVE_TRACE\t%s\nVASM003_FALSE_CONTROL\t%s\n' "$ref" "$cand" "$cand" > "$out/sources.tsv"
: > "$out/reference.tsv";: > "$out/candidates.tsv"
for n in 1 16 64; do
 id="chunk$n"; count=$((16384/n)); peak=$((n+3))
 # Read observed per-partition counts; cross-check actual result events
 # and canonical per-component results. Timing does not enter truth.
 awk -F '\t' -v n="$n" -v c="$count" -v p="$peak" 'NR>1{if($1!=NR-1||$2!=n||$3!=n||$4!=0||$5!=p||$6!=n||$7!=0||$10!="YES"||$11!="UNADMITTED")exit 1;a+=$3;b+=$4;if($5>high)high=$5;k++}END{if(k!=c||a!=16384||b!=0||high!=p)exit 1;printf "%d,%d,%d,%d,%d,%d",k,k,a,b,0,high}' "$run/n$n.partitions.tsv" > "$out/$id.observed"
 awk -F '\t' 'NR>1{if($1!=NR-1||$6!="OBSERVED_ZERO"||$7!="UNADMITTED")exit 1;k++}END{if(k!=16384)exit 1}' "$run/n$n.events.tsv"
 awk -F '\t' 'NR>1{if($1!=NR-1||$2!="OBSERVED_ZERO"||$3!="UNADMITTED")exit 1;k++}END{if(k!=16384)exit 1}' "$run/n$n.canonical.tsv"
 expected="$count,$count,16384,0,0,$peak"
 printf 'SYMBOLIC_TRANSFER\t6\tINT\tVASM003_COMPONENT_RESULTS\t%s\t%s\tEXACT\t0\t%s-v1\tVASM003_PUEIR_REFERENCE\t%s\n' "$id" "$expected" "$id" "$ref" >> "$out/reference.tsv"
 printf 'SYMBOLIC_TRANSFER\t6\tINT\tVASM003_COMPONENT_RESULTS\t%s\t%s\tEXACT\t0\t%s-v1\tVASM003_NATIVE_TRACE\t%s\n' "$id" "$(cat "$out/$id.observed")" "$id" "$cand" >> "$out/candidates.tsv"
done
# The actual late-residual witness must abort the next partition.
awk -F '\t' 'NR==2{if($1!="negative"||$3!=3||$4!=2||$5!=80||$6!=1||$7!=1||$8!="UNADMITTED")exit 1;n++}END{if(n!=1)exit 1}' "$run/negative.summary.tsv"
awk -F '\t' 'NR==2{if($1!=1||$3!=16||$4!=0||$7!=0)exit 1}NR==3{if($1!=2||$3!=64||$4!=1||$7!=1)exit 1}END{if(NR!=3)exit 1}' "$run/negative.partitions.tsv"
cp "$run/negative.summary.tsv" "$out/observed-negative.tsv"
# Deliberate false all-zero hypothesis, not a native execution claim.
# The independent nonzero poly02 reference refutes it; keep the
# counterexample in the existing Go mismatch stream.
printf 'SYMBOLIC_TRANSFER\t1\tBIT\tVASM003_ALL_ZERO\tlate-nonzero\t0\tEXACT\t0\tlate-nonzero-v1\tVASM003_PUEIR_REFERENCE\t%s\n' "$ref" >> "$out/reference.tsv"
printf 'SYMBOLIC_TRANSFER\t1\tBIT\tVASM003_ALL_ZERO\tlate-nonzero\t1\tEXACT\t0\tlate-nonzero-v1\tVASM003_FALSE_CONTROL\t%s\n' "$cand" >> "$out/candidates.tsv"
printf 'LATE_NONZERO_CANDIDATE\tDELIBERATE_FALSE_HYPOTHESIS_NOT_EXECUTION_CLAIM\n' > "$out/negative-control.tsv"
printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(hash "$out/sources.tsv")" "$(hash "$out/reference.tsv")" > "$out/policy.tsv"
anchor=$(hash "$out/policy.tsv")
"$g/admit" --tensor-admit "$out/policy.tsv" "$anchor" "$out/sources.tsv" "$out/reference.tsv" "$out/candidates.tsv" "$out/admitted" > "$out/admit.log"
"$g/admit" --tensor-check "$out/policy.tsv" "$anchor" "$out/sources.tsv" "$out/reference.tsv" "$out/admitted/positive.bin" "$out/admitted/counterexamples.bin" > "$out/go-readback.tsv"
grep -Fx "$(printf 'POSITIVE\t3')" "$out/admitted/admission.tsv"
grep -Fx "$(printf 'COUNTEREXAMPLES\t1')" "$out/admitted/admission.tsv"
for c in DUPLICATE MALFORMED UNAUTHORIZED UNQUALIFIED;do grep -Fx "$(printf '%s\t0' "$c")" "$out/admitted/admission.tsv";done
# Read-only composition observations are not an execution lease. Verify
# actual artifact evidence denied by original synthetic ATS authority.
namespace=$(printf 'VASM-003-COMPOSITION-SYNTHETIC'|sha256sum|cut -d' ' -f1)
empty=$(printf ''|sha256sum|cut -d' ' -f1);mkdir -m700 "$out/registry"
journal="$out/registry/$namespace/journal"
"$a/authority" "$a/journal" "$out/registry" "$namespace" init 0 1 "$empty" "$empty" - - - > "$out/init.log" 2>&1
before=$(hash "$journal")
for op in issue commit; do
 rc=0
 "$a/authority" "$a/journal" "$out/registry" "$namespace" "$op" 1 1 "$(hash "$run/n1.canonical.tsv")" "$(hash "$out/admitted/positive.bin")" "$run/n1.canonical.tsv" "$out/admitted/positive.bin" "$out/admitted/positive.bin" > "$out/$op.log" 2>&1 || rc=$?
 test "$rc" -ne 0;test "$(hash "$journal")" = "$before"
 printf 'COMPOSITION_ONLY_%s_EXIT\t%s\n' "$op" "$rc" >> "$out/qualification.tsv"
done
"$a/journal" status "$journal" "$namespace" > "$out/state.tsv"
grep -Fx "$(printf 'STATE\t1\t0\t0\t0\t0')" "$out/state.tsv"
printf 'COMPOSITION_RELATIONS\t3/3\nFALSE_ALL_ZERO_HYPOTHESIS\t1/1\nQUALIFIED_AUTHORITY\tUNADMITTED\nJOURNAL_UNCHANGED\t1\nOPERATIONAL_COMMITS\t0\nG7\tUNSEALED\n' >> "$out/qualification.tsv"
cat "$out/qualification.tsv"
