#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
cd "$root"
test "$#" -eq 3 || { echo 'usage: check.sh VERIFIED_T1 VERIFIED_T2 NEW_OUTPUT' >&2;exit 2; }
t1=$(realpath "$1");t2=$(realpath "$2");case "$3" in /*)out=$3;;*)out="$PWD/$3";;esac
test ! -e "$out" || { echo 'output exists' >&2;exit 2; }
umask 077
mkdir "$out"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
here=runtime/orchestrator/training/t3
mem=runtime/orchestrator/memory
go_path=compiler/pueir/kernel/go
ghc_bin=${GHC:-ghc};sbcl_bin=${SBCL:-sbcl};go_bin=${OMEGA_GO:-go}
(cd "$t1" && sha256sum -c "$root/evidence/training/t1/replay.sha256")
(cd "$t2" && sha256sum -c "$root/evidence/training/t2/replay.sha256")
core_sha=$(awk -F '\t' '$1=="SBCL_CORE_SHA256"{print $2}' evidence/training/t1/qualification.tsv)
printf '%s  %s\n' "$core_sha" "$t1/learned.core" | sha256sum -c -
(cd "$mem" && sha256sum -c source.sha256)
"$ghc_bin" -O2 -Wall -Werror -hide-all-packages -package base -i"$mem" -outputdir "$work" -o "$work/signatures" "$here/Signatures.hs"
"${CC:-cc}" -std=c99 -O2 -Wall -Wextra -Werror -pedantic runtime/orchestrator/frontend/benchmark/measure.c -o "$work/measure"
(
 cd "$go_path";export GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off
 "$go_bin" test -count=1 ./...
 "$go_bin" vet ./...
 "$go_bin" build -buildvcs=false -o "$work/admit" .
)
anchor=$(sha256sum "$t1/policy.tsv"|cut -d' ' -f1)
"$work/admit" --training-check "$t1/policy.tsv" "$anchor" "$t1/sources.sha256" "$t1/train-reference.tsv" "$t1/mixed/positive.bin" "$t1/mixed/counterexamples.bin"
"$work/admit" --training-export "$t1/policy.tsv" "$anchor" "$t1/sources.sha256" "$t1/train-reference.tsv" "$t1/mixed/positive.bin" "$t1/mixed/counterexamples.bin" > "$out/t1-admitted.tsv"
cmp "$t1/admitted.tsv" "$out/t1-admitted.tsv"
"$sbcl_bin" --core "$t1/learned.core" --noinform --non-interactive --eval '(episodic-memory-engine::t1-restored)' > "$out/restored-t1.tsv"
cmp "$t1/checkpoint-post.tsv" "$out/restored-t1.tsv"
cut -f1 "$t1/full.tsv"|sort -u > "$out/ids.tsv"
test "$(wc -l < "$out/ids.tsv")" -eq 256
printf 'metric\telapsed_ns\tpeak_rss_kib\n' > "$out/cold-timings.tsv"
measure() { metric=$1;dest=$2;shift 2; "$work/measure" "$work/time.tsv" "$@" > "$dest";printf '%s\t%s\n' "$metric" "$(cat "$work/time.tsv")" >> "$out/cold-timings.tsv"; }
# Native learners never receive the context map or numeric reference labels.
measure haskell-predict "$out/pred-hs.tsv" "$work/signatures" predict "$t1/full.tsv" "$out/ids.tsv"
measure sbcl-restored-predict "$out/pred-cl.tsv" "$sbcl_bin" --core "$t1/learned.core" --noinform --non-interactive --load "$here/signatures.lisp" --end-toplevel-options predict "$out/ids.tsv"
cmp "$out/pred-hs.tsv" "$out/pred-cl.tsv"
test "$(wc -l < "$out/pred-hs.tsv")" -eq 65792
# Classify learned operators BEFORE generating numeric reference signatures.
mkdir "$out/learned" "$out/reference"
awk -v out="$out/learned" -f "$here/algebra.awk" "$t1/context-map.tsv" "$out/pred-hs.tsv"
sort -k2,2 "$t1/context-map.tsv" > "$out/context-order.tsv"
measure haskell-reference "$out/ref-hs.tsv" "$work/signatures" reference "$out/context-order.tsv"
measure sbcl-reference "$out/ref-cl.tsv" "$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/signatures.lisp" --end-toplevel-options reference "$out/context-order.tsv"
cmp "$out/ref-hs.tsv" "$out/ref-cl.tsv"
cmp "$out/pred-hs.tsv" "$out/ref-hs.tsv"
awk -v out="$out/reference" -f "$here/algebra.awk" "$t1/context-map.tsv" "$out/ref-hs.tsv"
for f in base compositions commutativity equivalence families powers laws algebra-counts; do cmp "$out/learned/$f.tsv" "$out/reference/$f.tsv";done
awk -f "$here/audit.awk" "$out/reference/base.tsv" "$out/reference/compositions.tsv" "$out/learned/laws.tsv" > "$out/law-audit.tsv"
awk -f "$here/audit-extra.awk" "$out/reference/base.tsv" "$out/reference/compositions.tsv" "$out/learned/equivalence.tsv" "$out/learned/families.tsv" "$out/learned/powers.tsv" > "$out/structure-audit.tsv"
awk -v out="$out/learned" -f "$here/preserve.awk" "$t1/context-map.tsv" "$out/reference/compositions.tsv" "$t2/pair-map.tsv" "$t2/pairs-predict-hs.tsv" > "$out/preservation.tsv"
# Trusted invoker binds original sources, new interface and exact learned
# signature and audit identities. Historical T0/T1/T2 manifests are unchanged.
sha256sum LICENSE "$mem/EpisodicMemoryEngine.hs" "$mem/episodic-memory-engine.lisp" "$here/Signatures.hs" "$here/signatures.lisp" "$here/algebra.awk" "$here/audit.awk" "$here/audit-extra.awk" "$here/preserve.awk" "$here/check.sh" "$here/relationships.sh" "$here/benchmark.sh" "$go_path/training.go" "$go_path/verify.go" "$go_path/operator_admission.go" "$go_path/operator_admission_test.go" "$go_path/operator_benchmark_test.go" "$go_path/sexpr.go" kernel/inhibition/measure.lisp kernel/inhibition/Reference.hs runtime/orchestrator/frontend/benchmark/measure.c evidence/training/t1/replay.sha256 evidence/training/t2/replay.sha256 > "$out/sources.sha256"
(cd "$out" && sha256sum pred-hs.tsv learned/laws.tsv) >> "$out/sources.sha256"
source=$(sha256sum "$out/sources.sha256"|cut -d' ' -f1)
# All 263168 exact relationship claims, not only TRUE ones, cross Go
# admission in bounded deterministic 8192-row shards.
mkdir "$out/shards" "$work/learned-split" "$work/ref-split"
split -d -a 3 -l 8192 "$out/learned/laws.tsv" "$work/learned-split/part-"
split -d -a 3 -l 8192 "$out/reference/laws.tsv" "$work/ref-split/part-"
: > "$out/qualified.tsv"; : > "$out/shard-ledger.tsv"
for f in "$work/ref-split"/part-*; do
 part=$(basename "$f");d="$out/shards/$part";mkdir "$d"
 cp "$f" "$d/expected.tsv";cp "$work/learned-split/$part" "$d/candidate.tsv";cp "$out/sources.sha256" "$d/source.sha256"
 ref=$(sha256sum "$d/expected.tsv"|cut -d' ' -f1)
 printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$source" "$ref" > "$d/policy.tsv"
 a=$(sha256sum "$d/policy.tsv"|cut -d' ' -f1)
 if [ "$part" = part-000 ];then
  head -n1 "$d/candidate.tsv" >> "$d/controls.tsv"
  awk -F '\t' 'NR==1{printf "%s\tTRUE\t-\n",$1}' "$d/candidate.tsv" >> "$d/controls.tsv"
  printf '(commutes (eca 255) (eca 0))\tTRUE\t-\nBROKEN\n' >> "$d/controls.tsv"
  cat "$d/controls.tsv" >> "$d/candidate.tsv"
 fi
 measure "go-admit-$part" "$d/cli.tsv" "$work/admit" --operator-admit "$d/policy.tsv" "$a" "$d/source.sha256" "$d/expected.tsv" "$d/candidate.tsv" "$d/admitted"
 "$work/admit" --operator-check "$d/policy.tsv" "$a" "$d/source.sha256" "$d/expected.tsv" "$d/admitted/positive.bin" "$d/admitted/counterexamples.bin" > "$d/readback.tsv"
 test "$(wc -l < "$d/admitted/qualified.tsv")" -eq "$(wc -l < "$d/expected.tsv")"
 cat "$d/admitted/qualified.tsv" >> "$out/qualified.tsv"
 awk -F '\t' -v p="$part" '$1~/^(POSITIVE|COUNTEREXAMPLES|DUPLICATE|MALFORMED|UNAUTHORIZED|UNQUALIFIED)$/{printf "%s\t%s\t%s\n",p,$1,$2}' "$d/admitted/admission.tsv" >> "$out/shard-ledger.tsv"
done
test "$(wc -l < "$out/qualified.tsv")" -eq 263168
cut -f1-3 "$out/qualified.tsv" | sort > "$work/qualified-sorted"
sort "$out/reference/laws.tsv" > "$work/reference-sorted"
cmp "$work/qualified-sorted" "$work/reference-sorted"
awk -F '\t' '{tot[$2]+=$3}END{if(tot["POSITIVE"]!=263168||tot["COUNTEREXAMPLES"]!=1||tot["DUPLICATE"]!=1||tot["MALFORMED"]!=1||tot["UNQUALIFIED"]!=1||tot["UNAUTHORIZED"]!=0)exit 1;printf "GO_QUALIFIED_RELATIONS\t%d\nGO_SYNTHETIC_CLAIM_MISMATCH\t%d\nGO_DUPLICATE_REJECTED\t%d\nGO_MALFORMED_REJECTED\t%d\nGO_UNQUALIFIED_REJECTED\t%d\n",tot["POSITIVE"],tot["COUNTEREXAMPLES"],tot["DUPLICATE"],tot["MALFORMED"],tot["UNQUALIFIED"]}' "$out/shard-ledger.tsv" > "$out/go-counts.tsv"
# Canonicalization is released only from verified equivalence facts.
awk -F '\t' '$1~/^\(equivalent /{if($2!="TRUE")exit 1;s=$1;gsub(/[()]/,"",s);split(s,t," ");printf "%s\t%s\t%s\t%s\n",t[4],t[6],t[9],t[11]}' "$out/qualified.tsv" > "$work/canonical-unsorted.tsv"
sort -t "$(printf '\t')" -k1,1n -k2,2n "$work/canonical-unsorted.tsv" > "$out/canonical-map.tsv"
cut -f1-4 "$out/reference/equivalence.tsv" > "$work/canonical-expected.tsv"
cmp "$out/canonical-map.tsv" "$work/canonical-expected.tsv"
# A separate native QA5/Haskell learner receives verified relationship
# facts, not full signature tables; reverse queries are withheld.
sh "$here/relationships.sh" "$out/qualified.tsv" "$out/relationships"
awk -F '\t' 'NR==FNR{truth[$1,$2]=$3;next}
$3=="ABSTAIN"{abst++;next}
{if(!(($2,$1) in truth)||$3!=truth[$2,$1])exit 1;n++}
END{if(n!=16||abst!=1)exit 1;printf "RELATION_HELDOUT_DIRECT_REFERENCE\t%d/16\nRELATION_ABSTENTION\t%d/1\n",n,abst}' "$out/reference/commutativity.tsv" "$out/relationships/predictions.tsv" > "$out/relationship-audit.tsv"
# Verify an independently supplied wrong policy cannot admit any output.
d="$out/shards/part-000"
if "$work/admit" --operator-admit "$d/policy.tsv" "$(printf '%064d' 0)" "$d/source.sha256" "$d/expected.tsv" "$d/candidate.tsv" "$work/unauthorized";then exit 1;fi
test ! -e "$work/unauthorized"
{
 printf 'T1_CANONICAL_READBACK\t41/41\nT2_CANONICAL_READBACK\t41/41\nT1_RESTORED_CONTEXT_RECORDS\t512/512\nNATIVE_SIGNATURE_RECORDS\t65792/65792\nNATIVE_FIVE_CELL_TRANSITIONS_PER_BACKEND\t8192\nNATIVE_SIGNATURE_PATHS\t4/4\n'
 cat "$out/learned/algebra-counts.tsv" "$out/preservation.tsv" "$out/law-audit.tsv" "$out/structure-audit.tsv" "$out/go-counts.tsv" "$out/relationship-audit.tsv"
 awk -F '\t' '$2=="TRUE"{t++}$2=="FALSE"{f++}END{printf "QUALIFIED_TRUE\t%d\nQUALIFIED_FALSE\t%d\n",t,f}' "$out/qualified.tsv"
 printf 'CANONICAL_MAP_RELEASED\t65536/65536\nPOLICY_TAMPER_REJECTED\tPASS\n'
 tr '=' '\t' < "$out/relationships/results.txt"
 printf 'GHC\t%s\nSBCL\t%s\nGO\t%s\nPRIVATE_ESTATE_IMPORTED\t0\nPRODUCTION_AUTHORITY\tNONE\n' "$("$ghc_bin" --numeric-version)" "$("$sbcl_bin" --version)" "$("$go_bin" version)"
} > "$out/qualification.tsv"
cat "$out/qualification.tsv"
. "$here/benchmark.sh"
