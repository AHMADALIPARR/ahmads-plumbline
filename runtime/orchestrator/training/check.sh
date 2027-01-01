#!/bin/sh
set -eu
export LC_ALL=C
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
cd "$root"
test "$#" -ge 1 && test "$#" -le 2 || { echo 'usage: check.sh NEW_OUTPUT_DIR [PLAN.tsv]' >&2; exit 2; }
case "$1" in /*) out=$1;; *) out="$PWD/$1";; esac
test ! -e "$out" || { echo 'output exists' >&2; exit 2; }
here=runtime/orchestrator/training
mem=runtime/orchestrator/memory
go_path=compiler/pueir/kernel/go
ghc_bin=${GHC:-ghc}; sbcl_bin=${SBCL:-sbcl}; go_bin=${OMEGA_GO:-go}
# Private local outputs; no raw candidate data is committed by this gate.
umask 077
mkdir "$out"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
if [ "$#" -eq 2 ]; then
    test "$(wc -c < "$2")" -le 16777216
    test "$(tail -c 1 "$2" | od -An -tu1 | tr -d ' ')" = 10
    cp "$2" "$out/plan.tsv"
    printf "30\t00010111\t1\n90\t00010111\t1\n110\t00010111\t1\n" >> "$out/plan.tsv"
else sh "$here/plan.sh" > "$out/plan.tsv"; fi
# Strict resource limits before invoking either original generator.
awk -F '\t' 'NF!=3||$1!~/^(0|[1-9][0-9]*)$/||$1>255||$2!~/^[01]+$/||length($2)>8192||
  $3!~/^[1-9][0-9]*$/||$3>10000 {bad=1; exit 1}
  {rows+=$3; cells+=length($2)*$3; if(rows>16377 || cells>1000000){bad=1;exit 1}}
  END{if(bad||rows==0)exit 1; printf "PLAN_TRANSITIONS\t%d\nPLAN_CELL_OBSERVATIONS\t%d\n", rows,cells}' "$out/plan.tsv" > "$out/plan-counts.tsv"
# Reject CR, missing final LF, and oversized textual plan before use.
test "$(tail -c 1 "$out/plan.tsv" | od -An -tu1 | tr -d ' ')" = 10
test "$(wc -c < "$out/plan.tsv")" -le 16777216
(cd "$mem" && sha256sum -c source.sha256)
"$ghc_bin" -O2 -Wall -Werror -hide-all-packages -package base -i"$mem" -outputdir "$work" -o "$work/generate" "$here/Generate.hs"
"$work/generate" generate "$out/plan.tsv" > "$out/haskell.tsv"
"$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/generate.lisp" --end-toplevel-options generate "$out/plan.tsv" > "$out/lisp.tsv"
cmp "$out/haskell.tsv" "$out/lisp.tsv"
# Bind both existing producer source files, adapters, local policy/license,
# plan and serializer source. The independent trusted reference binds the
# actual native Haskell output bytes, not a candidate-verification flag.
sha256sum LICENSE "$mem/EpisodicMemoryEngine.hs" "$mem/episodic-memory-engine.lisp" "$here/Generate.hs" "$here/generate.lisp" "$here/plan.sh" "$here/check.sh" "$here/benchmark.sh" runtime/orchestrator/frontend/benchmark/measure.c "$go_path/training.go" "$go_path/verify.go" "$go_path/sexpr.go" "$go_path/format_v2.go" > "$out/sources.sha256"
(cd "$out" && sha256sum plan.tsv) >> "$out/sources.sha256"
source=$(sha256sum "$out/sources.sha256" | cut -d ' ' -f1)
ref=$(sha256sum "$out/haskell.tsv" | cut -d ' ' -f1)
license=OPAQUE_INTERNAL_RESEARCH
printf 'TRAINING_POLICY_V1\t%s\t%s\t%s\n' "$source" "$ref" "$license" > "$out/policy.tsv"
anchor=$(sha256sum "$out/policy.tsv" | cut -d ' ' -f1)
awk -v h="$source" -v l="$license" '{printf "%s\t%s\t%s\tNATIVE_CANDIDATE\n",h,l,$0}' "$out/lisp.tsv" > "$out/candidates.tsv"
(
 cd "$go_path"
 export GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off
 "$go_bin" test -count=1 ./...
 "$go_bin" vet ./...
 "$go_bin" build -buildvcs=false -o "$work/admit" .
)
admit() { "$work/admit" --training-admit "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/haskell.tsv" "$1" "$2"; }
check() { "$work/admit" --training-check "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/haskell.tsv" "$1/positive.bin" "$1/counterexamples.bin"; }
admit "$out/candidates.tsv" "$out/clean"
check "$out/clean"
"$work/admit" --training-export "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/haskell.tsv" "$out/clean/positive.bin" "$out/clean/counterexamples.bin" > "$out/admitted.tsv"
test "$(wc -l < "$out/admitted.tsv")" -eq "$(awk -F '\t' '$1=="POSITIVE"{print $2}' "$out/clean/admission.tsv")"
# Only the three seed observations are passed to either learner. The
# admitted record's EXPECTED_RESULT, provenance and other observations are
# not present in this file. Each learner starts a fresh engine/process.
awk -F '\t' '$2=="ECA_RING" && $4=="00010111" && ($5==30||$5==90||$5==110) && $8=="REFERENCE_EQUAL"{printf "%s\t%s\t%s\n",$5,$4,$6}' "$out/admitted.tsv" | sort -n > "$out/train.tsv"
test "$(wc -l < "$out/train.tsv")" -eq 3
"$work/generate" induce "$out/train.tsv" > "$out/induced-haskell.tsv"
"$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/generate.lisp" --end-toplevel-options induce "$out/train.tsv" > "$out/induced-lisp.tsv"
cmp "$out/induced-haskell.tsv" "$out/induced-lisp.tsv"
printf '30\t30\n90\t90\n110\t110\n' > "$work/induced.expected"
cmp "$out/induced-haskell.tsv" "$work/induced.expected"
"$work/generate" learn "$out/train.tsv" > "$out/heldout-haskell.tsv"
"$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/generate.lisp" --end-toplevel-options learn "$out/train.tsv" > "$out/heldout-lisp.tsv"
cmp "$out/heldout-haskell.tsv" "$out/heldout-lisp.tsv"
test "$(wc -l < "$out/heldout-haskell.tsv")" -eq 765
# These labels are evaluated in new reference processes AFTER prediction.
# The learner does not receive the plan or a label table.
awk 'BEGIN {rules[1]=30;rules[2]=90;rules[3]=110;
 for(r=1;r<=3;r++)for(n=0;n<256;n++){s="";v=n;for(i=0;i<8;i++){s=(v%2) s;v=int(v/2)}if(s!="00010111")printf "%d\t%s\t1\n",rules[r],s}}' > "$out/heldout-plan.tsv"
"$work/generate" generate "$out/heldout-plan.tsv" > "$out/heldout-reference-haskell.tsv"
"$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/generate.lisp" --end-toplevel-options generate "$out/heldout-plan.tsv" > "$out/heldout-reference-lisp.tsv"
cmp "$out/heldout-reference-haskell.tsv" "$out/heldout-reference-lisp.tsv"
awk -F '\t' 'NR==FNR{if($1 FS $2 in reference)exit 1;reference[$1 FS $2]=$3;next}
{key=$1 FS $2;if(!(key in reference)||$3!=reference[key]||$4!=$1||$5!="SymbolicExact")exit 1;delete reference[key]}
END{for(key in reference)exit 1}' "$out/heldout-reference-haskell.tsv" "$out/heldout-haskell.tsv"
# Reject train/holdout overlap across the whole generated positive shard,
# not just the three actual training observations. No exact-state replay
# baseline has a hit on the held-out inputs.
awk -F '\t' 'NR==FNR{held[$1 FS $2]=1;next}($5 FS $4 in held){exit 1}' "$out/heldout-reference-haskell.tsv" "$out/admitted.tsv"
test "$(awk -F '\t' '$1=="POSITIVE"{print $2}' "$out/clean/admission.tsv")" -gt 0
test "$(awk -F '\t' '$1=="COUNTEREXAMPLES"||$1=="MALFORMED"||$1=="UNAUTHORIZED"||$1=="UNQUALIFIED"{sum+=$2} END{print sum}' "$out/clean/admission.tsv")" -eq 0
# Negative controls are explicitly synthetic: mutate one observed bit,
# duplicate an existing record, use an unknown source and forbidden license,
# provide an invalid bit and a canonical input outside the trusted reference.
cp "$out/candidates.tsv" "$out/controls.tsv"
head -n1 "$out/candidates.tsv" >> "$out/controls.tsv"
awk -F '\t' 'NR==1{printf "%s\t%s\t%s\t%s\t%s%s\tSYNTHETIC_CONTROL\n",$1,$2,$3,$4,(substr($5,1,1)=="0"?"1":"0"),substr($5,2)}' "$out/candidates.tsv" >> "$out/controls.tsv"
printf '%064d\t%s\t30\t000\t000\tNATIVE_CANDIDATE\n' 0 "$license" >> "$out/controls.tsv"
printf '%s\tPRIVATE_DENIED\t30\t000\t000\tNATIVE_CANDIDATE\n' "$source" >> "$out/controls.tsv"
printf '%s\t%s\t30\t00x\t000\tNATIVE_CANDIDATE\n' "$source" "$license" >> "$out/controls.tsv"
# Find an absent reference key, not a guessed seed: width 8192 is always
# available in the bounded default plan; for custom plans fail if all chosen
# keys exist. Choose a single width/state pair not observed in this shard.
awk -F '\t' -v h="$source" -v l="$license" '
{seen[$1 FS $2]=1}
END{state="";for(i=0;i<8192;i++)state=state "0";for(r=0;r<256;r++)if(!seen[r FS state]){
printf "%s\t%s\t%d\t%s\t%s\tNATIVE_CANDIDATE\n",h,l,r,state,state;exit 0}exit 1}' "$out/haskell.tsv" >> "$out/controls.tsv"
head -n1 "$out/candidates.tsv" | sed 's/NATIVE_CANDIDATE$/SYNTHETIC_CONTROL/' >> "$out/controls.tsv"
admit "$out/controls.tsv" "$out/mixed"
check "$out/mixed"
"$work/admit" --training-export-negative "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/haskell.tsv" "$out/mixed/positive.bin" "$out/mixed/counterexamples.bin" > "$out/negative.tsv"
test "$(wc -l < "$out/negative.tsv")" -eq 1
awk -F '\t' '$8!="REFERENCE_MISMATCH"||$9!~/^SYNTHETIC_CONTROL\//{exit 1}' "$out/negative.tsv"
cmp "$out/clean/positive.bin" "$out/mixed/positive.bin"
awk -F '\t' '($1=="COUNTEREXAMPLES"&&$2!=1)||($1=="MALFORMED"&&$2!=1)||($1=="UNAUTHORIZED"&&$2!=2)||($1=="UNQUALIFIED"&&$2!=2){exit 1}' "$out/mixed/admission.tsv"
tac "$out/controls.tsv" > "$out/reordered.tsv"
admit "$out/reordered.tsv" "$out/reordered"
cmp "$out/mixed/positive.bin" "$out/reordered/positive.bin"
cmp "$out/mixed/counterexamples.bin" "$out/reordered/counterexamples.bin"
cmp "$out/mixed/admission.tsv" "$out/reordered/admission.tsv"
# A changed reference or frame must fail, even with caller-supplied results.
cp "$out/haskell.tsv" "$work/changed.tsv"; printf '0\t0\t1\n' >> "$work/changed.tsv"
if "$work/admit" --training-admit "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$work/changed.tsv" "$out/candidates.tsv" "$work/refused"; then exit 1; fi
test ! -e "$work/refused"
cp "$out/mixed/positive.bin" "$work/tampered.bin"; printf '\377' | dd of="$work/tampered.bin" bs=1 seek=8 conv=notrunc status=none
if "$work/admit" --training-check "$out/policy.tsv" "$anchor" "$out/sources.sha256" "$out/haskell.tsv" "$work/tampered.bin" "$out/mixed/counterexamples.bin"; then exit 1; fi
{
 cat "$out/plan-counts.tsv"
 printf 'NATIVE_LISP_HASKELL_ROWS\t%s\n' "$(wc -l < "$out/haskell.tsv")"
 printf 'TRAIN_HOLDOUT_KEY_OVERLAP\t0\nEPISODIC_EXACT_REPLAY_HITS\t0/765\nTRUTH_TABLE_REFERENCE\t765/765\nADMITTED_INDUCTION_SEEDS\t3\nNATIVE_HELDOUT_PREDICTIONS\t765\nNATIVE_HELDOUT_CELLS\t6120\nRULE_INDUCTION\t3/3\n'
 cat "$out/clean/admission.tsv"
 printf 'CONTROLLED_COUNTEREXAMPLES\t1\nCONTROLLED_MALFORMED\t1\nCONTROLLED_UNAUTHORIZED\t2\nCONTROLLED_UNQUALIFIED\t2\n'
 printf 'REORDER_PARITY\tPASS\nREFERENCE_TAMPER_REJECTED\tPASS\nFRAME_TAMPER_REJECTED\tPASS\n'
 printf 'GHC\t%s\nSBCL\t%s\nGO\t%s\n' "$("$ghc_bin" --numeric-version)" "$("$sbcl_bin" --version)" "$("$go_bin" version)"
 printf 'PRODUCTION_AUTHORITY\tNONE\nPRIVATE_ESTATE_IMPORTED\t0\n'
} | tee "$out/qualification.tsv"
 . "$here/benchmark.sh"
