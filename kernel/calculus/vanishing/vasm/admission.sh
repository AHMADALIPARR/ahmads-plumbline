#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Serialize bounded, independently qualified ELF artifact observations.
# No ELF is executed as a host executable. No lease issuance here.
set -eu
umask 077
export LC_ALL=C
[ "$#" -eq 2 ] || { echo "usage: admission.sh QUALIFIED_VASM_RUN NEW_OUTPUT_DIR" >&2; exit 2; }
run=$(realpath "$1"); mkdir "$2"; out=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd);cd "$root"
d=kernel/calculus/vanishing/vasm
go=${OMEGA_GO:-go}
hash(){ sha256sum "$1"|cut -d' ' -f1; }
hex32(){ printf '%s\n' "$1" | grep -Eq '^[0-9a-f]{64}$'; }
bytes32(){
  printf '%s\n' "$1" | awk 'BEGIN{h="0123456789abcdef"}{if(length($0)!=64)exit 1;
    for(i=1;i<=64;i+=2){a=index(h,substr($0,i,1));b=index(h,substr($0,i+1,1));if(!a||!b)exit 1;printf ",%d",(a-1)*16+b-1}}'
}
unsigned(){ printf '%s\n' "$1"|grep -Eq '^(0|[1-9][0-9]*)$'; }
vector(){
  unsigned "$1"; unsigned "$2"; unsigned "$3"; hex32 "$4"; hex32 "$5"; hex32 "$6"
  printf '%s,%s,%s%s%s%s' "$1" "$2" "$3" "$(bytes32 "$4")" "$(bytes32 "$5")" "$(bytes32 "$6")"
}
# The separate native gate generates and checks the evidence before this
# gate runs. Freeze exact canonical reference inputs before reopening images.
(cd "$run";sha256sum image-evidence.tsv instruction-records.tsv pueir-semantic.tsv) > "$out/reference-inputs.sha256"
(cd "$run";sha256sum -c replay.sha256) > "$out/native-replay-identity.log"
test "$(sed -n '1p' "$run/image-evidence.tsv")" = "$(printf 'image\tclassification\tinstructions\telf_bytes\telf_sha256\ttext_sha256\thex_sha256\treplay_exit\tauthority')"
test -s "$run/pueir-semantic.tsv"
test -s "$run/instruction-records.tsv"
ref_digest=$(hash "$out/reference-inputs.sha256")
sha256sum "$d/admission.sh" archive/upstream/vanishing-calculator/provenance/source.sha256 > "$out/candidate-sources.sha256"
cand_digest=$(hash "$out/candidate-sources.sha256")
printf 'VASM_CHECKED_REFERENCE\t%s\nVASM_HEX_REPLAY\t%s\n' "$ref_digest" "$cand_digest" > "$out/sources.tsv"
# Reference claims use the exact artifact identity (size and 3 SHA256
# vectors), instruction count and expected VM exit. Admission of this
# observation is not authorization, proof-term generation or a loader.
row(){
  printf 'SYMBOLIC_TRANSFER\t99\tINT\tVASM_%s\t%s\t%s\tEXACT\t0\t%s-elf-v1\t%s\t%s\n' "$1" "$2" "$3" "$2" "$4" "$5"
}
: > "$out/reference.tsv"; : > "$out/candidates.tsv"
: > "$out/residual-witnesses.tsv"; : > "$out/qualified-images.tsv"
printf 'image\tclassification\telf_sha256\treplay_exit\tauthority\n' > "$out/replay.tsv"
mkdir "$out/inspect"
tab=$(printf '\t')
sed '1d' "$run/image-evidence.tsv" | while IFS="$tab" read -r id classification n size elf text hex rc authority; do
  printf '%s\n' "$id" | grep -Eq '^[a-zA-Z0-9_-]{1,75}$'
  printf '%s\n' "$classification" | grep -Eq '^[a-zA-Z0-9_-]{1,40}$'
  test "$authority" = UNADMITTED
  test "$rc" = 0 || test "$rc" = 1
  unsigned "$n"; unsigned "$size"; test "$n" -gt 0; test "$size" -le 1048576
  # Must be represented in the independently checked PUEIR evidence.
  awk -F '\t' -v id="$id" -v classification="$classification" '$1==id&&$5==classification&&$6=="UNADMITTED"{n++}END{exit n==1?0:1}' "$run/pueir-semantic.tsv"
  case "$classification:$rc" in IDENTICALLY_ZERO:0|NOT_IDENTICALLY_ZERO:1) ;; *) exit 1;; esac
  elf_path="$run/images/$id.elf"; hex_path="$run/images/$id.hex"; decoded="$run/images/$id.roundtrip.elf"
  test -f "$elf_path"; test -f "$hex_path"; test -f "$decoded"
  cmp "$elf_path" "$decoded"
  test "$(hash "$elf_path")" = "$elf"
  : "${OBJCOPY:=objcopy}"
  cp "$elf_path" "$out/inspect/$id.input.elf"
  "$OBJCOPY" --dump-section ".vanish.text=$out/inspect/$id.text" "$out/inspect/$id.input.elf" "$out/inspect/$id.copy.elf" > "$out/inspect/$id.objcopy.log" 2>&1
  test "$(hash "$elf_path")" = "$elf"
  bytes=$(wc -c < "$out/inspect/$id.text" | tr -d ' ')
  test $((bytes % 9)) = 0; actual_n=$((bytes / 9))
  actual_size=$(wc -c < "$decoded" | tr -d ' ')
  actual_rc=0
  "$run/c/vanish-vm" "$decoded" > "$out/inspect/$id.vm.log" 2>&1 || actual_rc=$?
  expected=$(vector "$n" "$size" "$rc" "$elf" "$text" "$hex")
  actual=$(vector "$actual_n" "$actual_size" "$actual_rc" "$(hash "$decoded")" "$(hash "$out/inspect/$id.text")" "$(hash "$hex_path")")
  test "$expected" = "$actual"
  printf '%s\t%s\t%s\t%s\tUNADMITTED\n' "$id" "$classification" "$elf" "$actual_rc" >> "$out/replay.tsv"
  # Correctly verified residuals are never admitted as successful zero
  # programs. Record them separately as diagnostic witnesses.
  if [ "$actual_rc" = 1 ]; then
    printf '%s\t%s\t%s\n' "$id" "$elf" "$actual_rc" >> "$out/residual-witnesses.tsv"
    continue
  fi
  row "$classification" "$id" "$expected" VASM_CHECKED_REFERENCE "$ref_digest" >> "$out/reference.tsv"
  row "$classification" "$id" "$actual" VASM_HEX_REPLAY "$cand_digest" >> "$out/candidates.tsv"
  printf '%s\t%s\n' "$id" "$elf" >> "$out/qualified-images.tsv"
done
(cd "$run";sha256sum -c "$out/reference-inputs.sha256";sha256sum -c replay.sha256) > "$out/reference-readback.log"
test -s "$out/reference.tsv"
# Actual changed hex bytes are hashed (never decoded/executed) to produce
# an explicit digest-mismatch negative for a previously checked zero image.
first_id=$(awk 'NR==1{print $1}' "$out/qualified-images.tsv")
cp "$run/images/$first_id.hex" "$out/inspect/tampered.hex"
printf '00' >> "$out/inspect/tampered.hex"
new_hex=$(hash "$out/inspect/tampered.hex")
awk -F '\t' -v OFS='\t' -v id="$first_id" -v new_hex="$new_hex" '
  BEGIN{h="0123456789abcdef"}
  $5==id{
    n=split($6,v,","); if(n!=99)exit 1;
    for(j=1;j<=64;j+=2){a=index(h,substr(new_hex,j,1));b=index(h,substr(new_hex,j+1,1));v[67+(j+1)/2]=(a-1)*16+b-1}
    $6=v[1]; for(k=2;k<=99;k++)$6=$6 "," v[k];
    print; exit
  }' "$out/candidates.tsv" > "$out/tampered.tsv"
test -s "$out/tampered.tsv"
cat "$out/tampered.tsv" >> "$out/candidates.tsv"
printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(hash "$out/sources.tsv")" "$(hash "$out/reference.tsv")" > "$out/policy.tsv"
anchor=$(hash "$out/policy.tsv")
(cd compiler/pueir/kernel/go;GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOCACHE="${GOCACHE:-$out/go-cache}" "$go" build -buildvcs=false -o "$out/admit" .)
"$out/admit" --tensor-admit "$out/policy.tsv" "$anchor" "$out/sources.tsv" "$out/reference.tsv" "$out/candidates.tsv" "$out/admitted" > "$out/admit.log"
"$out/admit" --tensor-check "$out/policy.tsv" "$anchor" "$out/sources.tsv" "$out/reference.tsv" "$out/admitted/positive.bin" "$out/admitted/counterexamples.bin" > "$out/readback.tsv"
expected_positive=$(wc -l < "$out/reference.tsv" |tr -d ' ')
grep -Fx "$(printf 'POSITIVE\t%s' "$expected_positive")" "$out/admitted/admission.tsv"
grep -Fx "$(printf 'COUNTEREXAMPLES\t1')" "$out/admitted/admission.tsv"
for control in DUPLICATE MALFORMED UNAUTHORIZED UNQUALIFIED; do grep -Fx "$(printf '%s\t0' "$control")" "$out/admitted/admission.tsv";done
# Serialized bytes are evidence only. A valid digest is not an ATS lease.
printf 'ZERO_ARTIFACT_OBSERVATIONS\t%s\nRESIDUAL_WITNESSES\t%s\nDIGEST_MISMATCH_CONTROLS\t1\nEXECUTION_AUTHORITY\tUNADMITTED\n' "$expected_positive" "$(wc -l < "$out/residual-witnesses.tsv"|tr -d ' ')" > "$out/qualification.tsv"
cat "$out/qualification.tsv"
