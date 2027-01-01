#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-SnapKitty-Opaque-1.0
set -eu
[ "$#" = 2 ] || { echo 'usage: check.sh ORIGINAL_TRACKED_TREE NEW_OUTPUT_DIR' >&2; exit 2; }
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
original=$(CDPATH='' cd -- "$1" && pwd)
out=$(realpath -m "$2")
mkdir "$out"
(cd "$original" && sha256sum -c "$here/original.sha256") >"$out/original-hash-check.log"
: "${BQN:?pinned CBQN required}" "${KG:?pinned native Klong required}" "${KLONGPATH:?Klong lib/image path required}"
ghc=${GHC:-ghc}
"$BQN" --version >"$out/bqn-version.log"
"$ghc" --version >"$out/ghc-version.log"
mkdir "$out/bqn" "$out/normalized"
# Check historical source acceptance without Makefile's unconditional success.
printf 'file\texit\n' >"$out/original-bqn-status.tsv"
for file in "$original"/bqn/*.bqn; do
 name=${file##*/}; name=${name%.bqn}; rc=0
 "$BQN" "$file" >"$out/bqn/$name.log" 2>&1 || rc=$?
 printf '%s\t%s\n' "$name" "$rc" >>"$out/original-bqn-status.tsv"
 case "$name" in entropy_kl_mutual_info|f2_cohomology_telemetry|functor_loss_swarm|obstruction_extraction) test "$rc" = 0;; *) test "$rc" = 1;; esac
done
rc=0
timeout 1 "$KG" -l "$original/klong/quadratic_extension.kg" </dev/null >"$out/klong.log" 2>&1 || rc=$?
printf '%s\n' "$rc" >"$out/klong.exit"
test "$rc" = 124
grep -F 'expected monad, got: :::' "$out/klong.log" >/dev/null
rc=0
"$ghc" -fno-code -odir "$out/normalized" -hidir "$out/normalized" "$original/haskell/AlgebraicTokenProjection.hs" >"$out/haskell.log" 2>&1 || rc=$?
printf '%s\n' "$rc" >"$out/haskell.exit"
test "$rc" = 1
test "$(grep -c 'Variable not in scope: e' "$out/haskell.log")" = 2
# Generated copy only; two name-binding repairs, no formal credit.
sed 's/bd = b \* e /bd = b * d /;s/ad = a \* e /ad = a * d /' "$original/haskell/AlgebraicTokenProjection.hs" >"$out/normalized/AlgebraicTokenProjection.hs"
diff -u "$original/haskell/AlgebraicTokenProjection.hs" "$out/normalized/AlgebraicTokenProjection.hs" >"$out/haskell-normalization.diff" || [ "$?" = 1 ]
"$ghc" -O2 -Wall -Werror -hide-all-packages -package base -i"$here" -i"$out/normalized" -outputdir "$out/normalized/ghc" -o "$out/reference" "$here/Reference.hs" >"$out/reference-build.log" 2>&1
for mode in arithmetic graph joint api; do "$out/reference" "$mode" >"$out/$mode.tsv"; done
for mode in parity info loss; do
 "$out/reference" "$mode-ref" >"$out/$mode-reference.tsv"
 "$out/reference" "$mode-probes" >"$out/$mode-probes.bqn"
done
cat "$original/bqn/f2_cohomology_telemetry.bqn" "$out/parity-probes.bqn" >"$out/parity.bqn"
cat "$original/bqn/entropy_kl_mutual_info.bqn" "$original/bqn/obstruction_extraction.bqn" "$out/info-probes.bqn" >"$out/info.bqn"
cat "$original/bqn/functor_loss_swarm.bqn" "$out/loss-probes.bqn" >"$out/loss.bqn"
for mode in parity info loss; do
 "$BQN" "$out/$mode.bqn" >"$out/$mode-native.log" 2>"$out/$mode-native.err"
 test ! -s "$out/$mode-native.err"
 sed 's/⟨//g;s/⟩//g;s/¯/-/g' "$out/$mode-native.log" | awk 'BEGIN{OFS="\t"}{$1=$1;print}' >"$out/$mode-native.tsv"
done
cmp "$out/parity-reference.tsv" "$out/parity-native.tsv"
test "$(wc -l <"$out/parity-native.tsv")" = 2048
cmp "$out/loss-reference.tsv" "$out/loss-native.tsv"
test "$(wc -l <"$out/loss-native.tsv")" = 25
awk -v keys=2 -v tol=1e-12 -v expected=900 -f "$here/compare.awk" "$out/info-reference.tsv" "$out/info-native.tsv" >"$out/info-parity.tsv"
cat "$original/bqn/entropy_kl_mutual_info.bqn" >"$out/joint.bqn"
cat >>"$out/joint.bqn" <<'BQN'
# Equal marginals; different positive joint distributions.
•Show (0.5‿0.5 MutualInfo 0.5‿0.5)
•Show ((Entropy 0.5‿0.5) + (Entropy 0.5‿0.5)) - Entropy 0.25‿0.25‿0.25‿0.25
•Show ((Entropy 0.5‿0.5) + (Entropy 0.5‿0.5)) - Entropy 0.375‿0.125‿0.125‿0.375
BQN
"$BQN" "$out/joint.bqn" >"$out/joint-native.log"
awk 'NR==1||NR==2{if($1!=0)exit 1}NR==3{if($1<.1887218755408||$1>.188721875541)exit 1}END{if(NR!=3)exit 1}' "$out/joint-native.log"
cat "$original/bqn/entropy_kl_mutual_info.bqn" >"$out/zero.bqn"
printf '%s\n' '•Show Entropy 0‿1' >>"$out/zero.bqn"
"$BQN" "$out/zero.bqn" >"$out/zero-native.log"
grep -Fx NaN "$out/zero-native.log"
# Separate normalized Klong artifact with explicit exit; no raw prompt replay.
"$out/reference" klong-probes >"$out/klong-probes.kg"
"$out/reference" klong-ref >"$out/klong-reference.tsv"
cat "$here/quadratic-normalized.kg" "$out/klong-probes.kg" >"$out/klong-normalized.kg"
diff -u "$original/klong/quadratic_extension.kg" "$here/quadratic-normalized.kg" >"$out/klong-normalization.diff" || [ "$?" = 1 ]
timeout 10 "$KG" -l "$out/klong-normalized.kg" </dev/null >"$out/klong-normalized.log" 2>&1
sed 's/\[//g;s/\]//g' "$out/klong-normalized.log" | awk 'BEGIN{OFS="\t"}{$1=$1;print}' >"$out/klong-normalized.tsv"
cmp "$out/klong-reference.tsv" "$out/klong-normalized.tsv"
test "$(wc -l <"$out/klong-normalized.tsv")" = 512
"$out/reference" precision-ref >"$out/precision-reference.tsv"
"$out/reference" precision-probes >"$out/precision-probes.bqn"
cat "$here/precision.bqn" "$out/precision-probes.bqn" >"$out/precision.bqn"
"$BQN" "$out/precision.bqn" >"$out/precision-native.log"
sed 's/⟨//g;s/⟩//g;s/¯/-/g' "$out/precision-native.log" | awk 'BEGIN{OFS="\t"}{$1=$1;print}' >"$out/precision-native.tsv"
cut -f1,2,4 "$out/precision-native.tsv" >"$out/precision-safe.tsv"
cmp "$out/precision-reference.tsv" "$out/precision-safe.tsv"
test "$(wc -l <"$out/precision-safe.tsv")" = 49
awk -F '\t' '$3!=$4{n++;print}END{if(n==0)exit 1}' "$out/precision-native.tsv" >"$out/precision-witnesses.tsv"
grep -Fx "$(printf '2147483646\t2147483646\t2147483644\t1')" "$out/precision-witnesses.tsv"
# Separate Dex reference on actual typed arrays, not an upstream implementation claim.
: "${DEX:?qualified Dex required}" "${DEX_ROOT:?pinned source required}" "${DEX_SHA256:?qualified binary SHA required}" "${DEX_UPSTREAM_MANIFEST:?pinned upstream manifest required}" "${DEX_CACHE_SEED:?qualified compatible prelude cache required}"
printf '%s  %s\n' "$DEX_SHA256" "$DEX"|sha256sum -c -
printf '%s  %s\n' 2aad34b8f9989a9a70822b533b955fa687ede099cf85783a7583bd8d9796822d "$DEX_ROOT/src/lib/dexrt.bc"|sha256sum -c -
(cd "$DEX_ROOT" && sha256sum -c "$DEX_UPSTREAM_MANIFEST") >"$out/dex-source-check.log"
mkdir "$out/cache"; cp -R "$DEX_CACHE_SEED/dex" "$out/cache/"
export XDG_CACHE_HOME="$out/cache" dex_datadir="$DEX_ROOT" DEX_ALLOW_CONTRACTIONS=0 LC_ALL=C.UTF-8
rc=0
timeout 120 "$DEX" --backend llvm --lib-path "$DEX_ROOT/lib" --prelude "$DEX_ROOT/lib/prelude.dx" script "$here/information.dx" >"$out/dex.log" 2>"$out/dex.err" || rc=$?
echo "$rc" >"$out/dex.exit"
test "$rc" = 0
if grep -Ei 'parse error|type error|compiler error|name error|not in scope|^error|^>.*error' "$out/dex.log" "$out/dex.err"; then exit 1; fi
awk -v joint="$out/dex-joint.tsv" -f "$here/dex-output.awk" "$out/dex.log" >"$out/dex-info.tsv"
cut -f1-4 "$out/info-reference.tsv" >"$out/dex-info-reference.tsv"
awk -v keys=2 -v tol=5e-7 -v expected=450 -f "$here/compare.awk" "$out/dex-info-reference.tsv" "$out/dex-info.tsv" >"$out/dex-parity.tsv"
awk 'NR==1||NR==3{if($1!=0)exit 1}NR==2{if($1<.1887213||$1>.1887224)exit 1}END{if(NR!=3)exit 1}' "$out/dex-joint.tsv"
(cd "$original" && sha256sum -c "$here/original.sha256") >"$out/original-hash-check-after.log"
# Canonical files exclude path-specific diagnostics and variable timeout prompt bytes.
(cd "$out" && find . -maxdepth 1 -type f \( -name '*.tsv' -o -name '*-probes.bqn' -o -name '*-probes.kg' -o -name 'joint-native.log' -o -name 'zero-native.log' \) -print | sort | xargs sha256sum) >"$out/replay.sha256"
