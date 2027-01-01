#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
cd "$root"
test "$#" -eq 1 || { echo 'usage: check.sh NEW_OUTPUT' >&2; exit 2; }
case "$1" in /*) out=$1;; *) out="$PWD/$1";; esac
test ! -e "$out" || { echo 'output exists' >&2; exit 2; }
umask 077
mkdir "$out"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
here=runtime/orchestrator/training/t1
mem=runtime/orchestrator/memory
go_path=compiler/pueir/kernel/go
ghc_bin=${GHC:-ghc}; sbcl_bin=${SBCL:-sbcl}; go_bin=${OMEGA_GO:-go}
(cd "$mem" && sha256sum -c source.sha256)
"$ghc_bin" -O2 -Wall -Werror -hide-all-packages -package base -i"$mem" -outputdir "$work" -o "$work/acquire" "$here/Acquire.hs"
hs() { "$work/acquire" "$@"; }
lisp() { "$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/acquire.lisp" --end-toplevel-options "$@"; }
sh "$here/plan.sh" "$out"
sort -k2,2 "$out/context-map.tsv" > "$out/context-order.tsv"
hs generate "$out/train-plan.tsv" > "$out/train-reference.tsv"
lisp generate "$out/train-plan.tsv" > "$out/train-candidate.tsv"
cmp "$out/train-reference.tsv" "$out/train-candidate.tsv"
test "$(wc -l < "$out/train-reference.tsv")" -eq 768
sha256sum LICENSE "$mem/EpisodicMemoryEngine.hs" "$mem/episodic-memory-engine.lisp" "$here/Acquire.hs" "$here/acquire.lisp" "$here/plan.sh" "$here/check.sh" "$here/benchmark.sh" runtime/orchestrator/frontend/benchmark/measure.c "$go_path/training_t1_bench_test.go" "$go_path/training.go" "$go_path/verify.go" "$go_path/sexpr.go" "$go_path/format_v2.go" > "$out/sources.sha256"
(cd "$out" && sha256sum context-map.tsv train-plan.tsv query-plan.tsv) >> "$out/sources.sha256"
source=$(sha256sum "$out/sources.sha256" | cut -d ' ' -f1)
ref=$(sha256sum "$out/train-reference.tsv" | cut -d ' ' -f1)
license=OPAQUE_INTERNAL_RESEARCH
printf 'TRAINING_POLICY_V1\t%s\t%s\t%s\n' "$source" "$ref" "$license" > "$out/policy.tsv"
anchor=$(sha256sum "$out/policy.tsv" | cut -d ' ' -f1)
awk -v h="$source" -v l="$license" '{printf "%s\t%s\t%s\tNATIVE_CANDIDATE\n",h,l,$0}' "$out/train-candidate.tsv" > "$out/candidate.tsv"
cp "$out/candidate.tsv" "$out/mixed.tsv"
awk -F '\t' '$4=="00000000"{printf "%s\t%s\t%s\t%s\t%s%s\tSYNTHETIC_CONTROL\n",$1,$2,$3,$4,(substr($5,1,1)=="0"?"1":"0"),substr($5,2)}' "$out/candidate.tsv" >> "$out/mixed.tsv"
(
 cd "$go_path"; export GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off
 "$go_bin" test -count=1 ./...
 "$go_bin" vet ./...
 "$go_bin" build -buildvcs=false -o "$work/go-admit" .
)
admit() { "$work/go-admit" --training-admit "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/train-reference.tsv" "$1" "$2"; }
go_export() { "$work/go-admit" "$1" "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/train-reference.tsv" "$2/positive.bin" "$2/counterexamples.bin"; }
admit "$out/candidate.tsv" "$out/clean"
admit "$out/mixed.tsv" "$out/mixed"
cmp "$out/clean/positive.bin" "$out/mixed/positive.bin"
go_export --training-check "$out/mixed"
go_export --training-export "$out/mixed" > "$out/admitted.tsv"
go_export --training-export-negative "$out/mixed" > "$out/negative.tsv"
test "$(wc -l < "$out/admitted.tsv")" -eq 768
test "$(wc -l < "$out/negative.tsv")" -eq 256
awk -F '\t' '$8!="REFERENCE_MISMATCH"||$9!~/^SYNTHETIC_CONTROL\//{exit 1}' "$out/negative.tsv"
# Only opaque key, initial and observed arrays cross the learner boundary.
# The map, rule field, reference label and encoded truth table are absent.
awk -F '\t' 'NR==FNR{ids[$1]=$2;next}
$8=="REFERENCE_EQUAL"&&$4!="00000000"{if(!($5 in ids))exit 1;printf "%s\t%s\t%s\n",ids[$5],$4,$6}' "$out/context-map.tsv" "$out/admitted.tsv" | sort > "$out/full.tsv"
awk -F '\t' 'NR==FNR{ids[$1]=$2;next}
$8=="REFERENCE_EQUAL"&&$4=="00000000"{printf "%s\t%s\t%s\n",ids[$5],$4,$6}' "$out/context-map.tsv" "$out/admitted.tsv" | sort > "$out/partial.tsv"
awk -F '\t' 'NR==FNR{ids[$1]=$2;next}
$8=="REFERENCE_MISMATCH"{printf "%s\t%s\t%s\n",ids[$5],$4,$6}' "$out/context-map.tsv" "$out/negative.tsv" | sort > "$out/quarantined.tsv"
cat "$out/partial.tsv" "$out/quarantined.tsv" | sort -s -k1,1 > "$out/contradictory.tsv"
test "$(wc -l < "$out/full.tsv")" -eq 512
test "$(wc -l < "$out/partial.tsv")" -eq 256
test "$(wc -l < "$out/contradictory.tsv")" -eq 512
for f in full partial contradictory; do awk -F '\t' 'NF!=3||$1!~/^ctx-[a-f0-9]+$/||length($1)!=68||$2!~/^[01]+$/||$3!~/^[01]+$/||length($2)!=8||length($3)!=8{exit 1}' "$out/$f.tsv"; done
# Learners receive only blind observations and label-free queries.
hs predict "$out/full.tsv" "$out/query-plan.tsv" > "$out/predict-hs.tsv"
lisp predict "$out/full.tsv" "$out/query-plan.tsv" > "$out/predict-cl.tsv"
cmp "$out/predict-hs.tsv" "$out/predict-cl.tsv"
hs local "$out/full.tsv" > "$out/local-hs.tsv"
lisp local "$out/full.tsv" > "$out/local-cl.tsv"
cmp "$out/local-hs.tsv" "$out/local-cl.tsv"
# Induce/recover identities only as evaluation, after prediction.
hs induce "$out/full.tsv" > "$out/induced-hs.tsv"
lisp induce "$out/full.tsv" > "$out/induced-cl.tsv"
cmp "$out/induced-hs.tsv" "$out/induced-cl.tsv"
awk -F '\t' '{printf "A\t%s\t%s\t0\n",$2,$1}' "$out/context-order.tsv" > "$out/induced-expected.tsv"
cmp "$out/induced-hs.tsv" "$out/induced-expected.tsv"
# Reference plans and expected outputs are produced only now, in separate
# generator processes; none is read by the learning process.
awk -F '\t' 'NR==FNR{caseid[++n]=$1;seed[n]=$2;steps[n]=$3;next}{for(i=1;i<=n;i++)printf "%s\t%s\t%s\n",$1,seed[i],steps[i]}' "$out/query-plan.tsv" "$out/context-order.tsv" > "$out/holdout-plan.tsv"
awk -F '\t' 'NR==FNR{caseid[++n]=$1;steps[n]=$3;next}{for(i=1;i<=n;i++)for(t=0;t<steps[i];t++)printf "%s\t%s\t%d\t%s\n",$2,caseid[i],t,$1}' "$out/query-plan.tsv" "$out/context-order.tsv" > "$out/holdout-keys.tsv"
hs generate "$out/holdout-plan.tsv" > "$out/holdout-reference-hs.tsv"
lisp generate "$out/holdout-plan.tsv" > "$out/holdout-reference-cl.tsv"
cmp "$out/holdout-reference-hs.tsv" "$out/holdout-reference-cl.tsv"
paste "$out/holdout-keys.tsv" "$out/holdout-reference-hs.tsv" > "$out/holdout-labeled.tsv"
awk -F '\t' 'NR==FNR{if($4!=$5)exit 1;k=$1 FS $2 FS $3;if(k in x)exit 1;x[k]=$6 FS $7;next}
{key=$2 FS $3 FS $4;if(!(key in x)||x[key]!=$5 FS $6||$7!~/^X+$/||length($7)!=length($6))exit 1;delete x[key];n++;cells+=length($6);if($4==0){single++;scells+=length($6)}else{multi++;mcells+=length($6)}}
END{for(k in x)exit 1;if(n!=6144)exit 1;printf "HELDOUT_STEPS\t%d\nHELDOUT_CELLS\t%d\nSINGLE_STEP\t%d\nSINGLE_CELLS\t%d\nMULTIGENERATION_STEPS\t%d\nMULTIGENERATION_CELLS\t%d\n",n,cells,single,scells,multi,mcells}' "$out/holdout-labeled.tsv" "$out/predict-hs.tsv" > "$out/prediction-counts.tsv"
# Compare the whole observed positive shard (not just training subset)
# against every expected holdout transition input, using true identity.
awk -F '\t' 'NR==FNR{seen[$5 FS $4]=1;next}($5 FS $6 in seen){exit 1}' "$out/admitted.tsv" "$out/holdout-labeled.tsv"
awk -F '\t' '{for(a=0;a<2;a++)for(b=0;b<2;b++)for(c=0;c<2;c++)printf "%s\t%d%d%d\t1\n",$1,a,b,c}' "$out/context-order.tsv" > "$out/local-plan.tsv"
awk -F '\t' '{for(k=0;k<8;k++)printf "%s\t%d\t%s\n",$2,k,$1}' "$out/context-order.tsv" > "$out/local-keys.tsv"
hs generate "$out/local-plan.tsv" > "$out/local-reference-hs.tsv"
lisp generate "$out/local-plan.tsv" > "$out/local-reference-cl.tsv"
cmp "$out/local-reference-hs.tsv" "$out/local-reference-cl.tsv"
paste "$out/local-keys.tsv" "$out/local-reference-hs.tsv" | awk -F '\t' '{if($3!=$4)exit 1;printf "L\t%s\t%s\t%s\tX\n",$1,$2,substr($6,2,1)}' > "$out/local-expected.tsv"
cmp "$out/local-hs.tsv" "$out/local-expected.tsv"
test "$(wc -l < "$out/local-expected.tsv")" -eq 2048
# The partial / contradictory lanes use isolated new engines. Synthetic
# negatives are read only from verified separate negative export.
for label in partial contradictory; do
 hs control "$label" "$out/$label.tsv" > "$out/$label-hs.tsv"
 lisp control "$label" "$out/$label.tsv" > "$out/$label-cl.tsv"
 cmp "$out/$label-hs.tsv" "$out/$label-cl.tsv"
done
awk -F '\t' '
$1=="A"{if($3!="ABSTAIN"||$4!=0)exit 1;abst++;next}
$1=="C"{if($2!="partial")exit 1;n++;
 if($4=="00010111"){p=$6;x=gsub(/\?/,"",p);if(x!=7)exit 1;unsupported+=x}
 else if($6~ /\?/ || $7!~/^X+$/)exit 1}
END{if(abst!=256||n!=768||unsupported!=1792)exit 1;printf "INCOMPLETE_RULE_ABSTENTIONS\t%d\nUNSUPPORTED_LOCAL_ABSTENTIONS\t%d\n",abst,unsupported}' "$out/partial-hs.tsv" > "$out/control-counts.tsv"
awk -F '\t' '
$1=="A"{if($3!="ABSTAIN"||$4!=1)exit 1;abst++;next}
$1=="C"{if($2!="contradictory"||$6!~/^\?+$/)exit 1;n++;blocked+=length($6);p=$7;e+=gsub(/E/,"",p);h+=gsub(/H/,"",p);z+=gsub(/Z/,"",p)}
END{if(abst!=256||n!=768||e!=2048||h!=2560||z!=1792||blocked!=6400)exit 1;printf "CONTRADICTORY_RULE_ABSTENTIONS\t%d\nCONTRADICTORY_CELL_ABSTENTIONS\t%d\nCANDIDATE_EPISODIC_REPLAY_CELLS\t%d\nCANDIDATE_HEBBIAN_CELLS\t%d\nCANDIDATE_PRIOR_ZERO_CELLS\t%d\n",abst,blocked,e,h,z}' "$out/contradictory-hs.tsv" >> "$out/control-counts.tsv"
# Save the actual 256-context SBCL image (addresses/image bytes are not
# canonical); compare a fresh evaluation after restoring without source reload.
lisp save "$out/full.tsv" "$out/learned.core" > "$out/checkpoint-pre.log"
grep -E '^[AP][[:space:]]' "$out/checkpoint-pre.log" > "$out/checkpoint-pre.tsv"
"$sbcl_bin" --core "$out/learned.core" --noinform --non-interactive --eval '(episodic-memory-engine::t1-restored)' > "$out/checkpoint-post.tsv"
cmp "$out/checkpoint-pre.tsv" "$out/checkpoint-post.tsv"
test "$(wc -l < "$out/checkpoint-post.tsv")" -eq 512
# Canonical evidence after restoring full original memory, not image identity.
{
 printf 'RULE_ACQUISITION\t256/256\nLOCAL_BITS\t2048/2048\nTRAIN_NATIVE_ROWS\t768/768\nPOSITIVE_RECORDS\t768\nSYNTHETIC_COUNTEREXAMPLES\t256\nBLIND_FULL_OBSERVATIONS\t512\nTRAIN_HOLDOUT_KEY_OVERLAP\t0\n'
 cat "$out/prediction-counts.tsv" "$out/control-counts.tsv"
 printf 'NATIVE_CHECKPOINT_RESTORE\t512/512\nSBCL_IMAGE_BYTES\t%s\nCANONICAL_TRAIN_BYTES\t%s\nGO_POSITIVE_BYTES\t%s\nGO_NEGATIVE_BYTES\t%s\n' "$(wc -c < "$out/learned.core")" "$(wc -c < "$out/full.tsv")" "$(wc -c < "$out/mixed/positive.bin")" "$(wc -c < "$out/mixed/counterexamples.bin")"
 printf 'GHC\t%s\nSBCL\t%s\nGO\t%s\n' "$("$ghc_bin" --numeric-version)" "$("$sbcl_bin" --version)" "$("$go_bin" version)"
 printf 'PRODUCTION_AUTHORITY\tNONE\nPRIVATE_ESTATE_IMPORTED\t0\n'
} | tee "$out/qualification.tsv"
. "$here/benchmark.sh"
