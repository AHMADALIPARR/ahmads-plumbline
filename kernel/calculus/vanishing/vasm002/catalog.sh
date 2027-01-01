#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Read-only resident observation catalog; no new serializer or authority engine.
set -eu
umask 077
export LC_ALL=C
[ "$#" = 3 ] || { echo 'usage: catalog.sh VERIFIED_VASM001_ARCHIVE QUALIFIED_RESIDENT_OUT NEW_OUTPUT' >&2;exit 2; }
prior=$(realpath "$1"); resident=$(realpath "$2"); mkdir "$3"; out=$(realpath "$3")
hash(){ sha256sum "$1"|cut -d' ' -f1; }
(cd "$prior";sha256sum -c archive.sha256)> "$out/previous-archive-identity.log"
g="$prior/admission-fresh";a="$prior/authority/original-regression/plasma"
test -s "$resident/resident.tsv";test -s "$resident/parity.tsv"
# Reuse the already hash-verified native Go serializer binary and its
# original policy and reference stream. No new mathematical admission rule.
anchor=$(hash "$g/policy.tsv")
"$g/admit" --tensor-check "$g/policy.tsv" "$anchor" "$g/sources.tsv" "$g/reference.tsv" "$g/admitted/positive.bin" "$g/admitted/counterexamples.bin" > "$out/go-readback.tsv"
grep -Fx "$(printf 'STREAM_1_VERIFIED\t21')" "$out/go-readback.tsv"
grep -Fx "$(printf 'STREAM_2_VERIFIED\t1')" "$out/go-readback.tsv"
printf 'artifact\telf_sha256\tdecoded_image_digest\tbaseline_authority\tresident_authority\n' > "$out/catalog.tsv"
while IFS="$(printf '\t')" read -r id elf; do
  test "$(hash "$prior/native-fresh/images/$id.elf")" = "$elf"
  img=$(awk -F '\t' -v id="$id" '$1==id&&$3==0&&$4==0&&$7=="YES"&&$8=="UNADMITTED"{if(!n)d=$6;if(d!=$6)exit 1;n++}END{if(n!=2)exit 1;print d}' "$resident/resident.tsv")
  printf '%s\n' "$img"|grep -Eq '^[0-9a-f]{64}$'
  awk -F '\t' -v id="$id" '$1==id&&$2==0&&$3==0&&$4=="YES"&&$5=="YES"{n++}END{exit n==1?0:1}' "$resident/parity.tsv"
  printf '%s\t%s\t%s\tUNADMITTED\tUNADMITTED\n' "$id" "$elf" "$img" >> "$out/catalog.tsv"
done < "$g/qualified-images.tsv"
test "$(wc -l < "$out/catalog.tsv"|tr -d ' ')" = 22
# The catalog binds identities from actual resident trace parity. The old
# Go frames did not include decoded-image digest, so do not award new Go
# mathematical proof credit or treat this as an authorization wire.
namespace=$(printf 'VASM-002-RESIDENT-ARTIFACT-SYNTHETIC'|sha256sum|cut -d' ' -f1)
empty=$(printf ''|sha256sum|cut -d' ' -f1)
mkdir -m700 "$out/registry"
journal="$out/registry/$namespace/journal"
"$a/authority" "$a/journal" "$out/registry" "$namespace" init 0 1 "$empty" "$empty" - - - > "$out/init.log" 2>&1
before=$(hash "$journal")
for op in issue commit; do
  rc=0
  "$a/authority" "$a/journal" "$out/registry" "$namespace" "$op" 1 1 "$(hash "$out/catalog.tsv")" "$(hash "$g/admitted/positive.bin")" "$out/catalog.tsv" "$g/admitted/positive.bin" "$g/admitted/positive.bin" > "$out/$op.log" 2>&1 || rc=$?
  test "$rc" -ne 0;test "$(hash "$journal")" = "$before"
  printf 'RESIDENT_CATALOG_ONLY_%s_EXIT\t%s\n' "$op" "$rc" >> "$out/qualification.tsv"
done
"$a/journal" status "$journal" "$namespace" > "$out/state.tsv"
grep -Fx "$(printf 'STATE\t1\t0\t0\t0\t0')" "$out/state.tsv"
printf 'PREVIOUS_GO_POSITIVE_READBACK\t21/21\nRESIDENT_IDENTITY_CATALOG\t21/21\nJOURNAL_UNCHANGED\t1\nOPERATIONAL_LEASES\t0\nWORLD_COMMITS\t0\nG7\tUNSEALED\n' >> "$out/qualification.tsv"
cat "$out/qualification.tsv"
