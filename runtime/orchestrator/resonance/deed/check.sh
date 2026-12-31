#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
cd "$root"
d=runtime/orchestrator/resonance/deed
[ "$#" -eq 1 ] || { echo "usage: $0 NEW_OUTPUT_DIR" >&2; exit 2; }
mkdir "$1"; out=$(CDPATH= cd -- "$1" && pwd)
cc_bin=${CC:-cc}
ghc_bin=${GHC:-ghc}
"$cc_bin" --version | head -n1
"$ghc_bin" --version
sha256sum -c "$d/policy.sha256"
anchor=$(cut -d' ' -f1 "$d/policy.sha256")
"$cc_bin" -std=c99 -pedantic -Wall -Wextra -Werror -O2 \
    "$d/deed.c" "$d/../crypto/sha256.c" "$d/check_deed.c" -o "$out/native"
"$ghc_bin" --make -O2 -Wall -Werror -hide-all-packages -package base \
    -i"$d" -icompiler/pueir/common/src -outputdir "$out/hs-build" \
    -o "$out/reference" "$d/DeedReference.hs"
"$out/native" "$d/deed-spec.lisp" "$d/fixtures.tsv" "$anchor" > "$out/c.tsv"
"$out/reference" "$d/deed-spec.lisp" "$d/fixtures.tsv" "$anchor" > "$out/hs.tsv"
cmp "$out/c.tsv" "$out/hs.tsv"
test "$(wc -l < "$out/c.tsv")" -eq "$(wc -l < "$d/fixtures.tsv")"
printf 'DEED_RECORDS=%s\n' "$(wc -l < "$out/c.tsv")"

check_bad() {
    name=$1; policy=$2; pin=$3
    c=0; h=0
    "$out/native" "$policy" "$d/fixtures.tsv" "$pin" > "$out/bad-c.tsv" || c=$?
    "$out/reference" "$policy" "$d/fixtures.tsv" "$pin" > "$out/bad-hs.tsv" || h=$?
    test "$c" -eq 3; test "$h" -eq 3
    test ! -s "$out/bad-c.tsv"; test ! -s "$out/bad-hs.tsv"
    printf '%s\t%s\t%s\n' "$name" "$c" "$h"
}
amend() {
    name=$1; pattern=$2
    sed "$pattern" "$d/deed-spec.lisp" > "$out/$name.lisp"
    pin=$(sha256sum "$out/$name.lisp" | cut -d' ' -f1)
    check_bad "$name" "$out/$name.lisp" "$pin"
}
{
    check_bad wrong-policy-anchor "$d/deed-spec.lisp" "$(printf '%064d' 0)"
    amend missing-covered-field '/^    escalation-authority$/d'
    amend wrong-algorithm 's/seal-algorithm sha256/seal-algorithm fnv/'
    amend disabled-expiry 's/expiry-required  true/expiry-required  false/'
    amend wrong-authority 's/authority-model  role-based/authority-model  name-based/'
    amend zero-trust 's/trust-score-min  0.01/trust-score-min  0/'
    amend inverted-range 's/trust-score-max  1.0/trust-score-max  0.001/'
    amend invalid-issuer 's/authority-min-trust 1.0/authority-min-trust 1.000001/'
    amend wrong-hex-size 's/seal-min-length  64/seal-min-length  63/'
    amend duplicate-action 's/"ignore_previous"/"delete_ledger"/'
    amend unquoted-string 's/"delete_ledger"/delete_ledger/'
    amend quoted-syntax 's/(deed-spec/"("deed-spec/'
    amend trailing-syntax '$s/$/ (extra)/'
    amend missing-close '$s/))$/)/'
} > "$out/negative.tsv"
cat "$out/negative.tsv"
printf 'POLICY_NEGATIVE_CONTROLS=%s\n' "$(wc -l < "$out/negative.tsv")"
# A separately anchored policy amendment must affect execution, not just documentation.
sed 's/trust-score-min  0.01/trust-score-min  0.02/' "$d/deed-spec.lisp" > "$out/amended.lisp"
sed 's/^lowest-trust\(.*\)101$/lowest-trust\1000/' "$d/fixtures.tsv" > "$out/amended.tsv"
amended=$(sha256sum "$out/amended.lisp" | cut -d' ' -f1)
"$out/native" "$out/amended.lisp" "$out/amended.tsv" "$amended" > "$out/amended-c.tsv"
"$out/reference" "$out/amended.lisp" "$out/amended.tsv" "$amended" > "$out/amended-hs.tsv"
cmp "$out/amended-c.tsv" "$out/amended-hs.tsv"
grep '^lowest-trust[[:space:]].*[[:space:]]000$' "$out/amended-c.tsv"
echo 'POLICY_AMENDMENT_PARITY=PASS'
echo 'DEED_CONTRACT_GATE=PASS'
