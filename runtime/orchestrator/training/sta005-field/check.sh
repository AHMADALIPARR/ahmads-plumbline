#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C.UTF-8
[ "$#" -eq 3 ] || { echo 'usage: check.sh T1_CORE STA002_PERSISTENCE NEW_OUTPUT' >&2; exit 2; }
t1=$(realpath "$1"); prior=$(realpath "$2"); mkdir "$3"; out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd); cd "$root"
d=runtime/orchestrator/training/sta005-field
: "${SICM_BUNDLE:?verified dependency bundle required}"
bundle=$(realpath "$SICM_BUNDLE")
(cd "$bundle"; sha256sum -c "$root/$d/jars.sha256")
cp=$(sed "s@^@$bundle/@" "$d/classpath-order.txt"|paste -sd: -)
export FIELD_CP="$cp"
sha256sum -c "$d/inherited.sha256"
ghc=${GHC:-ghc}; sbcl=${SBCL:-sbcl}; go=${OMEGA_GO:-go}
printf '%s  %s\n' "$(awk -F '\t' '$1=="SBCL_CORE_SHA256"{print $2}' evidence/training/t1/qualification.tsv)" "$t1" | sha256sum -c -
"$ghc" -O2 -Wall -Werror -hide-all-packages -package base -icompiler/pueir/stages -iverify/omega -outputdir "$out/ghc" -o "$out/reference" "$d/Reference.hs"
"$ghc" -O2 -hide-all-packages -package base -outputdir "$out/historical-ghc" -o "$out/historical" runtime/vortex/ResonanceVerify.hs
"$out/historical" > "$out/original-hs.log"
"${CC:-cc}" -O2 -Wall -Wextra -Werror runtime/orchestrator/frontend/benchmark/measure.c -o "$out/measure"
sh "$d/cases.sh" > "$out/cases.tsv"
"$out/reference" "$out/cases.tsv" > "$out/haskell.tsv"
java -Xmx768m -cp "$cp" clojure.main "$d/exact.clj" original > "$out/original-clj.log" 2> "$out/original-clj.err"
grep -F 'TRS num    = 388.985128' "$out/original-clj.log"
grep -F 'ORIGINAL_FIB_92_REJECTED true' "$out/original-clj.log"
grep -F 'ORIGINAL_PHI_ZERO_REJECTED true' "$out/original-clj.log"
java -Xmx768m -cp "$cp" clojure.main "$d/exact.clj" records "$out/cases.tsv" > "$out/clojure.tsv" 2> "$out/clojure.err"
cmp "$out/clojure.tsv" "$out/haskell.tsv"
test "$(wc -l < "$out/clojure.tsv")" -eq 823
java -Xmx768m -cp "$cp" clojure.main "$d/exact.clj" negative > "$out/negative.log" 2>&1
grep -Fx 'NEGATIVE_CONTROLS=6/6' "$out/negative.log"
"$out/measure" "$out/benchmark-process.tsv" java -Xmx768m -cp "$cp" clojure.main "$d/exact.clj" bench > "$out/benchmark.tsv" 2> "$out/benchmark.err"
test "$(wc -l < "$out/benchmark.tsv")" -eq 60
# Controlled symbolic hypothesis transfer across quadratic fields.
"$ghc" -O2 -Wall -hide-all-packages -package base -icompiler/pueir/stages -iverify/omega -icompiler/pueir/kernel/src -outputdir "$out/transfer-ghc" -o "$out/transfer" "$d/Transfer.hs"
"$ghc" -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$out/qa5-ghc" -o "$out/qa5-ref" kernel/inhibition/Reference.hs
"$out/transfer" source > "$out/source-observations.tsv"
mkdir "$out/learning"; l="$out/learning"
awk -F '\t' '$2=="TRUE"{print "SEED\tTRAIN_Q2_" $1}' "$out/source-observations.tsv" > "$l/pretrained.tsv"
awk '$1!="UNSUPPORTED_PHYSICAL"{print "HYP\tANALOGY_" $1;print "RULE\tMAP_" $1 "\tPRED_" $1 "_T\tTRAIN_Q2_" $1 "\tANALOGY_" $1}END{print "CHECKPOINT\tFIELD_PREDICT"}' "$d/relations.tsv" > "$l/fresh.tsv"
cat "$l/fresh.tsv" >> "$l/pretrained.tsv"
for c in fresh pretrained; do
 "$sbcl" --script kernel/inhibition/measure.lisp "$l/$c.tsv" "$l/$c-ledger.tsv" "$l/$c-events.txt" "$l/$c-spec.tsv" > "$l/$c.log" 2>&1
 "$out/qa5-ref" "$l/$c.tsv" "$l/$c-hs.tsv" "$l/$c-hs-events.txt" "$l/$c-hs-spec.tsv"
 cmp "$l/$c-ledger.tsv" "$l/$c-hs.tsv";cmp "$l/$c-events.txt" "$l/$c-hs-events.txt";cmp "$l/$c-spec.tsv" "$l/$c-hs-spec.tsv"
 awk -F '\t' -v OFS='\t' -v c="$c" 'NR==FNR{if($1=="FIELD_PREDICT"&&$2=="HYPOTHESIS_ONLY")p[$3]=1;next}{print c,$1,("PRED_" $1 "_T" in p?"HYPOTHESIS_TRUE":"ABSTAIN")}' "$l/$c-spec.tsv" "$d/relations.tsv" > "$l/$c-predictions.tsv"
done
cat "$l/fresh-predictions.tsv" "$l/pretrained-predictions.tsv" > "$l/predictions.tsv"
(cd "$l";sha256sum fresh.tsv pretrained.tsv predictions.tsv > frozen.sha256)
"$out/transfer" target > "$l/haskell-target.tsv"
java -Xmx768m -cp "$cp" clojure.main "$d/exact.clj" transfer > "$l/clj-target.tsv" 2> "$l/clj-target.err"
cmp "$l/haskell-target.tsv" "$l/clj-target.tsv"
(cd "$l";sha256sum -c frozen.sha256)
awk -F '\t' -v OFS='\t' 'NR==FNR{truth[$1]=$2;next}{print $1,$2,$3,($2 in truth?truth[$2]:"UNESTABLISHED"),($3=="ABSTAIN"?"ABSTAIN":truth[$2]=="TRUE"?"MATCH":"REFUTED")}' "$l/haskell-target.tsv" "$l/predictions.tsv" > "$l/evaluation.tsv"
sha256sum "$d/Transfer.hs" compiler/pueir/stages/OmegaResonance.hs compiler/pueir/kernel/src/Pueir/ExactAlgebra.hs > "$l/reference-source.sha256"
sha256sum "$d/relations.tsv" "$d/exact.clj" kernel/inhibition/measure.lisp > "$l/candidate-source.sha256"
hs=$(sha256sum "$l/reference-source.sha256"|cut -d' ' -f1)
qa=$(sha256sum "$l/candidate-source.sha256"|cut -d' ' -f1)
printf 'QA5_HYPOTHESIS\t%s\nHASKELL_QUADRATIC\t%s\n' "$qa" "$hs" > "$l/sources.tsv"
awk -F '\t' -v OFS='\t' -v dig="$qa" '$1=="pretrained"&&$3=="HYPOTHESIS_TRUE"{print "SYMBOLIC_TRANSFER",1,"BIT","Q5_"$2,$2"-heldout",1,"EXACT",0,$2"-field-v1","QA5_HYPOTHESIS",dig}' "$l/predictions.tsv" > "$l/candidates.tsv"
awk -F '\t' -v OFS='\t' -v dig="$hs" '{print "SYMBOLIC_TRANSFER",1,"BIT","Q5_"$1,$1"-heldout",($2=="TRUE"?1:0),"EXACT",0,$1"-field-v1","HASKELL_QUADRATIC",dig}' "$l/haskell-target.tsv" > "$l/reference.tsv"
(cd compiler/pueir/kernel/go; GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOCACHE="$l/go-cache" "$go" build -buildvcs=false -o "$l/admit" .)
printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(sha256sum "$l/sources.tsv"|cut -d' ' -f1)" "$(sha256sum "$l/reference.tsv"|cut -d' ' -f1)" > "$l/policy.tsv"
anchor=$(sha256sum "$l/policy.tsv"|cut -d' ' -f1)
"$l/admit" --tensor-admit "$l/policy.tsv" "$anchor" "$l/sources.tsv" "$l/reference.tsv" "$l/candidates.tsv" "$l/admitted"
"$l/admit" --tensor-check "$l/policy.tsv" "$anchor" "$l/sources.tsv" "$l/reference.tsv" "$l/admitted/positive.bin" "$l/admitted/counterexamples.bin"
grep -Fx "$(printf 'POSITIVE\t5')" "$l/admitted/admission.tsv";grep -Fx "$(printf 'COUNTEREXAMPLES\t3')" "$l/admitted/admission.tsv"
awk -F '\t' -v OFS='\t' '{if($6!="1"||length($12)!=64)exit 1;sub(/^Q5_/,"",$4);print $4,$12}' "$l/admitted/qualified.tsv" > "$l/positive.tsv"
mkdir "$l/persistence"; o="$l/persistence"
"$sbcl" --core "$prior/admitted.core" "$o/prior-state.tsv" "$o/prior-t1.tsv" "$o/prior-queries.tsv" > "$o/prior.log" 2>&1
cmp "$prior/before.tsv" "$o/prior-state.tsv";cmp "$prior/t1-before.tsv" "$o/prior-t1.tsv";cmp "$prior/fresh-queries.tsv" "$o/prior-queries.tsv"
sed '/^(let ((args (cdr sb-ext:\*posix-argv\*)))$/,$d' runtime/orchestrator/training/sta002/learning/restore.lisp > "$o/helpers.lisp"
"$sbcl" --core "$t1" --script "$d/restore.lisp" "$o/helpers.lisp" "$prior" "$l/positive.tsv" "$o/field.core" "$o/before.tsv" "$o/t1-before.tsv" > "$o/persist.log" 2>&1
"$sbcl" --core "$o/field.core" "$o/after.tsv" "$o/restored-prior.tsv" "$o/t1-after.tsv" "$o/fresh-queries.tsv" > "$o/restore.log" 2>&1
cmp "$o/before.tsv" "$o/after.tsv";cmp "$o/prior-state.tsv" "$o/restored-prior.tsv";cmp "$o/prior-t1.tsv" "$o/t1-after.tsv"
awk -F '\t' '{print "FRESH_OBS_STA5_FIELD_"$1"_T"}' "$l/positive.tsv"|sort > "$o/expected-queries.tsv"
cmp "$o/expected-queries.tsv" "$o/fresh-queries.tsv"
test "$(wc -l < "$o/t1-after.tsv")" -eq 512
test "$(wc -l < "$o/fresh-queries.tsv")" -eq 5
# The authoritative World Tick and lease registry are not modified by any fixture.
printf 'FIELD_RECORDS\t823\nNEGATIVE_CONTROLS\t6\nTRANSFER_POSITIVE\t5\nTRANSFER_REFUTED\t3\nRESTORED_T1\t512\nRESTORED_FIELD_QUERIES\t5\n' > "$out/qualification.tsv"
cat "$out/qualification.tsv"
