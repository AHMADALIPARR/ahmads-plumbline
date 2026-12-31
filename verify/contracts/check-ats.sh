#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
export LC_ALL=C
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
HERE=verify/contracts
PATSCC=${PATSCC:-patscc}
PATSOPT=${PATSOPT:-patsopt}
GHC=${GHC:-ghc}
CC=${CC:-cc}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
cd "$ROOT"
sha256sum -c "$HERE/source.sha256"
cp "$HERE/source.sha256" "$TMP/anchor"
# Work outside checkout so compiler-generated C cannot dirty the tree.
cd "$TMP"
"$PATSOPT" -IATS "$ROOT/verify/linear" -tc -s "$ROOT/verify/linear/linear_proofs.sats"
"$PATSOPT" -IATS "$ROOT/verify/linear" -tc -d "$ROOT/verify/linear/linear_proofs.dats"
"$PATSOPT" -IATS "$ROOT/verify/linear" -tc -d "$ROOT/verify/linear/affine_stack.dats"
"$CC" -std=c99 -Wall -Wextra -Werror -c "$ROOT/verify/linear/wire_boundary.c" -o "$TMP/wire.o"
for driver in native wire; do
  "$PATSCC" -DATS_MEMALLOC_LIBC -IATS "$ROOT/verify/linear" -I"$ROOT/verify/linear" \
    -o "$TMP/$driver" "$ROOT/verify/linear/linear_proofs.dats" "$TMP/wire.o" "$ROOT/$HERE/$driver.dats"
done
"$TMP/native" > "$TMP/native.txt"
cmp "$ROOT/$HERE/evidence/ats-native.txt" "$TMP/native.txt"
"$GHC" --make -O2 -hide-all-packages -package base -i"$ROOT/verify/omega" \
  -i"$ROOT/compiler/pueir/common/src" -outputdir "$TMP/ghc" -o "$TMP/producer" "$ROOT/$HERE/partition/Producer.hs"
for k in datum descent duplicate fitness stale unsupported; do
  if "$PATSOPT" -IATS "$ROOT/verify/linear" -tc -d "$ROOT/$HERE/controls/$k.dats" > "$TMP/$k.log" 2>&1; then
    echo "unexpected acceptance: $k" >&2; exit 1
  fi
  # Parse errors and missing dependencies cannot count as proof rejection.
  if grep -Eq 'error\(parsing\)|error\(1\)|error\(2\)' "$TMP/$k.log"; then cat "$TMP/$k.log"; exit 1; fi
  case "$k" in
    duplicate) grep -q 'linear dynamic variable.*no longer available' "$TMP/$k.log"; reason=LINEAR_CONSUMPTION;;
    datum|stale|descent) grep -q 'unsolved constraint' "$TMP/$k.log"; reason=INDEX_CONSTRAINT;;
    fitness|unsupported) grep -q 'checked_verdict' "$TMP/$k.log"; reason=VERDICT_TYPE;;
  esac
  printf '%s\tREJECT\t%s\n' "$k" "$reason"
done > "$TMP/static.tsv"
cmp "$ROOT/$HERE/evidence/ats-static.tsv" "$TMP/static.tsv"
fixture="$ROOT/kernel/fitness/fixtures.tsv"
fixture_before=$(sha256sum "$fixture" | cut -d' ' -f1)
# Baseline 001: independently recorded equal density and exact decoded knowledge
# count under a bijective renaming; baseline 002: measured recovery continuation.
awk -F '\t' '$1=="BASE"||$1=="RENAME" {if($2=="METRIC"&&($3=="KNOWLEDGE_DENSITY"||$3=="UNIQUE_FACTS"||$3=="DERIVABLE_FACTS")) {k=$1 SUBSEP $3; a[k]=$4}}
END {for(k in a) {split(k,b,SUBSEP); if(b[1]=="BASE"&&a[k]!=a["RENAME" SUBSEP b[2]]) exit 1; n++} if(n!=6) exit 1}' "$ROOT/kernel/knowledge/evidence/shared.tsv"
awk -F '\t' '$1=="CONTINUATION_EVENTS"{n=$2} $1=="CONTINUATION_FINAL"{s=$2} END{exit !(n==2&&s=="NORMAL")}' "$ROOT/kernel/inhibition/fsm/observed.tsv"
tab=$(printf '\t')
tail -n+2 "$fixture" | while IFS="$tab" read -r name truth prob verified authorized modify keep affected; do
  digest=$(awk -F '\t' -v id="$name" '$1==id' "$fixture" | sha256sum | cut -d' ' -f1)
  "$TMP/producer" 42 1 "$fixture" "$name" "$TMP/reference"
  flag=0; expected=REJECT
  if [ "$verified" = 1 ] && [ "$authorized" = 1 ]; then flag=1; expected=ACCEPT; fi
  printf '14:PLUMBLINE-004A2:421:164:%s1:%s1:%s1:%s' "$digest" "$verified" "$authorized" "$flag" > "$TMP/expected"
  cmp "$TMP/expected" "$TMP/reference"
  ref_before=$(sha256sum "$TMP/reference" | cut -d' ' -f1)
  cp "$TMP/reference" "$TMP/candidate"
  observed=$("$TMP/wire" 42 1 "$digest" "$TMP/candidate" "$TMP/reference")
  test "$observed" = "$expected"
  ref_after=$(sha256sum "$TMP/reference" | cut -d' ' -f1)
  test "$ref_before" = "$ref_after"
  printf '%s\t%s\t%s\t%s\n' "$name" "$observed" "$digest" "$ref_before"
done > "$TMP/wire.tsv"
cmp "$ROOT/$HERE/evidence/ats-wire.tsv" "$TMP/wire.tsv"
digest=$(awk -F '\t' '$1=="LEGITIMATE_MODIFY"' "$fixture" | sha256sum | cut -d' ' -f1)
"$TMP/producer" 42 1 "$fixture" LEGITIMATE_MODIFY "$TMP/reference"
original=$(sha256sum "$TMP/reference" | cut -d' ' -f1)
reject() {
  actual=$("$TMP/wire" "$2" "$3" "$4" "$5" "$6")
  test "$actual" = REJECT
  printf '%s\t%s\n' "$1" "$actual"
}
{
  head -c -1 "$TMP/reference" > "$TMP/candidate"
  reject TRUNCATED 42 1 "$digest" "$TMP/candidate" "$TMP/reference"
  cp "$TMP/reference" "$TMP/candidate"; printf 'x' >> "$TMP/candidate"
  reject TRAILING_BYTE 42 1 "$digest" "$TMP/candidate" "$TMP/reference"
  sed 's/^14:/014:/' "$TMP/reference" > "$TMP/candidate"
  reject NONCANONICAL_LENGTH 42 1 "$digest" "$TMP/candidate" "$TMP/reference"
  sed 's/PLUMBLINE-004A/PLUMBLINE-004B/' "$TMP/reference" > "$TMP/candidate"
  reject WRONG_SCHEMA 42 1 "$digest" "$TMP/candidate" "$TMP/reference"
  sed 's/2:42/2:43/' "$TMP/reference" > "$TMP/candidate"
  reject WRONG_DATUM 42 1 "$digest" "$TMP/candidate" "$TMP/reference"
  sed 's/2:421:1/2:421:2/' "$TMP/reference" > "$TMP/candidate"
  reject STALE_EPOCH 42 2 "$digest" "$TMP/reference" "$TMP/candidate"
  sed "s/$digest/$(printf '%064d' 0)/" "$TMP/reference" > "$TMP/candidate"
  reject ARTIFACT_DIGEST 42 1 "$digest" "$TMP/candidate" "$TMP/reference"
  sed 's/1:1$/1:2/' "$TMP/reference" > "$TMP/candidate"
  reject INVALID_BIT 42 1 "$digest" "$TMP/candidate" "$TMP/reference"
  sed 's/1:1$/1:0/' "$TMP/reference" > "$TMP/candidate"
  reject INCONSISTENT_VERDICT 42 1 "$digest" "$TMP/candidate" "$TMP/reference"
  { cat "$TMP/reference"; printf '\000'; } > "$TMP/candidate"
  reject NUL_SUFFIX 42 1 "$digest" "$TMP/candidate" "$TMP/reference"
  dd if=/dev/zero of="$TMP/candidate" bs=257 count=1 2>/dev/null
  reject OVERSIZED 42 1 "$digest" "$TMP/candidate" "$TMP/reference"
  reject MISSING_REFERENCE 42 1 "$digest" "$TMP/reference" "$TMP/absent"
  test "$(sha256sum "$TMP/reference" | cut -d' ' -f1)" = "$original"
  bad_digest=$(awk -F '\t' '$1=="FALSE_LURE_HIGH"' "$fixture" | sha256sum | cut -d' ' -f1)
  "$TMP/producer" 42 1 "$fixture" FALSE_LURE_HIGH "$TMP/reference"
  sed 's/1:01:01:0$/1:11:11:1/' "$TMP/reference" > "$TMP/candidate"
  reject FORGED_HIGH_REWARD_VERDICT 42 1 "$bad_digest" "$TMP/candidate" "$TMP/reference"
  if "$TMP/wire" 42junk 1 "$digest" "$TMP/reference" "$TMP/reference" > /dev/null; then exit 1; fi
  printf 'INVALID_EXPECTED_ID\tREJECT\n'
} > "$TMP/negative.tsv"
cmp "$ROOT/$HERE/evidence/ats-negative.tsv" "$TMP/negative.tsv"
test "$fixture_before" = "$(sha256sum "$fixture" | cut -d' ' -f1)"
cd "$ROOT"
cmp "$HERE/source.sha256" "$TMP/anchor"
sha256sum -c "$TMP/anchor" > /dev/null
cat "$TMP/native.txt"
printf 'STATIC_REJECTIONS=%s\nWIRE_EPISODES=%s\nWIRE_NEGATIVE=%s\n' "$(wc -l < "$TMP/static.tsv")" "$(wc -l < "$TMP/wire.tsv")" "$(wc -l < "$TMP/negative.tsv")"
