#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C GOPROXY=off GOTOOLCHAIN=local
[ "$#" -eq 1 ] || { echo "usage: replay.sh NEW_OUTPUT" >&2; exit 2; }
mkdir "$1"
r=$(realpath "$1")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../../.." && pwd)
cd "$root"
d=runtime/orchestrator/training/morphogenesis/ternary-agent/composition
g=runtime/orchestrator/training/morphogenesis/ternary-agent/grammar
j=kernel/math/jvm/sovereign-math
m=archive/upstream/marlborg-worm
v=verify/ternary-agent
b="$r/build";mkdir "$b" "$b/java" "$b/coq" "$r/restored" "$b/seal" "$b/qa"
ghc=${GHC_BIN:-ghc};go=${GO_BIN:-go};sbcl=${SBCL_BIN:-sbcl};cc=${CC:-cc};javac=${JAVAC_BIN:-javac};java=${JAVA_BIN:-java};coqc=${COQC_BIN:-coqc}
export GOCACHE=${GOCACHE:-$b/gocache}
hash(){ sha256sum "$1" | cut -d' ' -f1; }
# Independently replay merged sources before attempting composition.
GHC_BIN="$ghc" CC="$cc" sh compiler/constraints/typed/replay.sh > "$r/dsss.tsv"
CC="$cc" sh compiler/constraints/affine/replay.sh > "$r/c3.tsv"
sh "$m/verify-source.sh" > "$r/marlborg.tsv"
tab=$(printf '\t')
count=0
while IFS="$tab" read -r mode blob bytes path; do
 [ "$mode" = mode ] && continue
 test "$(git hash-object "archive/upstream/c3-kernel/original/$path")" = "$blob"
 count=$((count+1))
done < archive/upstream/c3-kernel/source-lock.tsv
test "$count" -eq 11
# Check the original recorded JVM source lock, independent of the derivative.
test "$(git hash-object "$j/upstream/LiquidJava/DivisionLock.java")" = 1f76ce43fcab773af2c023a2c7c5f8e05eff9917
test "$(git hash-object "$j/upstream/LiquidJava/DivisionModuloLock.java")" = 4fc1486de031f735b64470ee6830dc4c1340c164
test "$(git hash-object "$j/upstream/LICENSE")" = c018583bc210095fd1ac2cbddde5bf59752b0c80
"$javac" -Xlint:all -Werror -d "$b/java" "$j/EuclideanDivision.java" "$j/EuclideanDivisionTest.java" "$d/TernaryWords.java"
"$java" -cp "$b/java" EuclideanDivisionTest > "$r/sovereign.tsv"
grep -Fx 'small=65280 edge=110 random=4096 bins=3217 rejects=3' "$r/sovereign.tsv"
# Only load the original file, never initialize the mutable VM or network.
rc=0
timeout 12s "$sbcl" --noinform --non-interactive --disable-debugger --load "$m/original/src/primitives.lisp" > "$r/marlborg-original.log" 2>&1 || rc=$?
test "$rc" -eq 1
grep -q 'CONTROL-STACK-EXHAUSTED' "$r/marlborg-original.log"
printf 'c3_original_blobs=11\nsovereign_original_blobs=3\nmarlborg_original_load_exit=1\nmarlborg_original_failure=CONTROL-STACK-EXHAUSTED\n' > "$r/independent.tsv"
# Formal gate: original Life proof and concrete three-flag composition.
cp "$v/SymbolicLife.v" "$d/Composition.v" "$b/coq/"
(cd "$b/coq"; "$coqc" SymbolicLife.v; "$coqc" Composition.v) > "$r/coq.log" 2>&1
test "$(grep -c '^Closed under the global context$' "$r/coq.log")" = 11
! grep -Eq '^Axioms:|Admitted|sorry' "$r/coq.log"
printf 'original_closed=8\ncomposition_closed=3\n' > "$r/formal.tsv"
"$java" -cp "$b/java" TernaryWords > "$r/jvm-words.tsv"
"$cc" -std=c99 -Wall -Wextra -Werror -fsanitize=undefined -fno-sanitize-recover=all -o "$b/words" "$d/words.c"
"$b/words" > "$r/c-words.tsv"
cmp "$r/jvm-words.tsv" "$r/c-words.tsv"
test "$(wc -l < "$r/jvm-words.tsv")" = 59049
sed 's/^module Main (main) where$/module LifeGrammar where/' "$g/LifeGrammar.hs" > "$b/LifeGrammar.hs"
"$ghc" -O2 -hide-all-packages -package base -icompiler/constraints/typed/src -i"$b" -iverify/refinement -outputdir "$b" -o "$b/compose" "$d/Compose.hs"
"$b/compose" plan > "$r/plan.sexp"
grep -Fx '(T v0 (T v1 -1 v2) 1)' "$r/plan.sexp"
# Extract one exact standalone definition. Nothing else from upstream loaded.
sed -n '/^(defun match-pattern /,/^(defun apply-rules /p' "$m/original/src/primitives.lisp" | sed '$d' > "$b/matcher.lisp"
"$sbcl" --script "$d/rewrite.lisp" "$b/matcher.lisp" "$r/plan.sexp" "$r/reduced.sexp" > "$r/rewrite.tsv"
"$b/compose" verify "$r/reduced.sexp" > "$r/composed.tsv"
"$cc" -std=c99 -Wall -Wextra -Werror -fsanitize=undefined -fno-sanitize-recover=all -o "$b/life" "$g/life.c"
"$b/life" local > "$r/reference.tsv"
cmp "$r/composed.tsv" "$r/reference.tsv"
perl -Icompiler/constraints/affine "$d/affine.pl" "$r/composed.tsv" > "$r/affine.tsv"
cmp "$r/affine.tsv" "$r/reference.tsv"
test "$(wc -l < "$r/reference.tsv")" = 512
printf '%s\n' '(T v0 1 -1)' > "$b/bad.sexp"
if "$b/compose" verify "$b/bad.sexp" > "$b/bad.log" 2>&1; then exit 1; fi
# Existing Go exact observation admission. One deliberate counterexample,
# no new schema or promotion beyond experimental observation.
"$go" -C compiler/pueir/kernel/go build -o "$b/pueir" .
"$go" -C compiler/pueir/kernel/go test ./... > "$b/go-test.log"
"$go" -C compiler/pueir/kernel/go vet ./... > "$b/go-vet.log"
csha=$(sha256sum "$d/Compose.hs" "$d/rewrite.lisp" "$d/affine.pl" compiler/constraints/typed/src/Dsss/Circuit/*.hs compiler/constraints/affine/Affine.pm "$m/original/src/primitives.lisp" "$g/LifeGrammar.hs" verify/refinement/Liquid/GameOfLifeBinder.hs |sha256sum|cut -d' ' -f1)
rsha=$(sha256sum "$g/life.c" runtime/orchestrator/training/morphogenesis/ternary-agent/dynamics/bifurcation/original/agent.c |sha256sum|cut -d' ' -f1)
printf 'COMPOSED\t%s\nC99_REFERENCE\t%s\nFALSE_CONTROL\t%s\n' "$csha" "$rsha" "$csha" > "$r/sources.tsv"
records(){
 awk -v OFS='\t' -v b="$2" -v dig="$3" '{if(NF!=7)exit 1;v=$1;for(i=2;i<=NF;i++)v=v "," $i;print "SYMBOLIC_TRANSFER","7","INT","COMPOSITION_LIFE","I_"$1,v,"EXACT","0","LIFE_"$1,b,dig}' "$1"
}
records "$r/composed.tsv" COMPOSED "$csha" > "$r/candidates.tsv"
records "$r/reference.tsv" C99_REFERENCE "$rsha" > "$r/expected.tsv"
awk -F '\t' -v OFS='\t' 'NR==1{$5="I_NEG";$9="LIFE_NEG";print}' "$r/expected.tsv" > "$b/negref.tsv"
cat "$b/negref.tsv" >> "$r/expected.tsv"
awk -F '\t' -v OFS='\t' -v d="$csha" '{$5="I_NEG";sub(/,-1$/,",1",$6);$10="FALSE_CONTROL";$11=d;print}' "$b/negref.tsv" >> "$r/candidates.tsv"
printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(hash "$r/sources.tsv")" "$(hash "$r/expected.tsv")" >"$r/policy.tsv"
"$b/pueir" --tensor-admit "$r/policy.tsv" "$(hash "$r/policy.tsv")" "$r/sources.tsv" "$r/expected.tsv" "$r/candidates.tsv" "$r/admitted" > "$r/admit.log"
"$b/pueir" --tensor-check "$r/policy.tsv" "$(hash "$r/policy.tsv")" "$r/sources.tsv" "$r/expected.tsv" "$r/admitted/positive.bin" "$r/admitted/counterexamples.bin" > "$r/readback.tsv"
for pair in POSITIVE:512 COUNTEREXAMPLES:1 DUPLICATE:0 MALFORMED:0 UNAUTHORIZED:0 UNQUALIFIED:0;do grep -Fx "$(printf '%s\t%s' "${pair%:*}" "${pair#*:}")" "$r/admitted/admission.tsv";done
# Preserve full-batch predicate-search boundary; store the qualified bytes
# as one digest-bound batch plus representative fact instead of raising bounds.
perl -MJSON::PP -e 'local $/; print JSON::PP->new->canonical->encode({kind=>"symbolic_program",before=>scalar(<>),after=>scalar(<>)}), "\n"' "$r/plan.sexp" "$r/reduced.sexp" > "$r/program.json"
perl -MJSON::PP -e 'local $/;print JSON::PP->new->canonical->encode({kind=>"qualified_observations",tsv=>scalar(<>)}),"\n"' "$r/admitted/qualified.tsv" > "$r/observations.json"
perl -MJSON::PP -e 'local $/;print JSON::PP->new->canonical->encode({kind=>"source_policy",sources=>scalar(<>),policy=>scalar(<>)}),"\n"' "$r/sources.tsv" "$r/policy.tsv" > "$r/provenance.json"
awk -F '\t' -v OFS='\t' 'NF==12&&$1=="SYMBOLIC_TRANSFER"&&$4=="COMPOSITION_LIFE"&&$9~/^LIFE_[0-9]+$/&&length($12)==64{if(seen[$9]++)exit 1;print "SEED",$9;count++}END{if(count!=512)exit 1;print "HYP","BIO_COMMIT_REQUEST";print "ACTION","BIO_COMMIT","BIO_COMMIT_REQUEST",0;print "CHECKPOINT","BIO_LOCAL"}' "$r/admitted/qualified.tsv" > "$r/overbound-fixture.tsv"
rc=0
"$sbcl" --script runtime/orchestrator/training/bio001/memory.lisp "$r/overbound-fixture.tsv" "$b/over-ledger" "$b/over-events" "$b/over-spec" "$b/over.core" "$b/over-active" "$r/program.json" "$r/observations.json" "$r/provenance.json" LIFE_511 > "$r/overbound.log" 2>&1 || rc=$?
test "$rc" -ne 0;grep -q 'Search incomplete: CLAUSE-BOUND' "$r/overbound.log"
printf 'full_512_fact_request=ABSTAIN_CLAUSE_BOUND\n' > "$r/qa-boundary.tsv"
digest=$(hash "$r/admitted/qualified.tsv"|tr 'a-f' 'A-F')
printf 'SEED\tLIFE_BATCH_%s\nSEED\tLIFE_511\nHYP\tBIO_COMMIT_REQUEST\nACTION\tBIO_COMMIT\tBIO_COMMIT_REQUEST\t0\nCHECKPOINT\tBIO_LOCAL\n' "$digest" > "$r/fixture.tsv"
"$ghc" -O2 -hide-all-packages -package base -outputdir "$b/qa" -o "$b/qa-reference" kernel/inhibition/Reference.hs
"$b/qa-reference" "$r/fixture.tsv" "$r/expected-ledger.tsv" "$r/expected-events.tsv" "$r/expected-spec.tsv"
"$sbcl" --script runtime/orchestrator/training/bio001/memory.lisp "$r/fixture.tsv" "$r/ledger.tsv" "$r/events.tsv" "$r/spec.tsv" "$r/memory.core" "$r/active.tsv" "$r/program.json" "$r/observations.json" "$r/provenance.json" LIFE_511 > "$r/save.log" 2>&1
cmp "$r/expected-ledger.tsv" "$r/ledger.tsv";cmp "$r/expected-events.tsv" "$r/events.tsv";cmp "$r/expected-spec.tsv" "$r/spec.tsv"
(cd "$r";sha256sum memory.core > core.sha256;sha256sum -c core.sha256)
"$sbcl" --core "$r/memory.core" "$r/restored" > "$r/restore.log" 2>&1
cmp "$r/active.tsv" "$r/restored/active.tsv";cmp "$r/program.json" "$r/restored/graph.json";cmp "$r/observations.json" "$r/restored/controller.json";cmp "$r/provenance.json" "$r/restored/lineage.json"
grep -Fx "$(printf 'ACTION\tBIO_COMMIT\tDENIED\t0')" "$r/ledger.tsv"
grep -Fx BIO_FRESH_OBSERVATION "$r/restored/fresh.tsv"
perl -MJSON::PP -0777 -ne 'my $p=decode_json($_);print $p->{after}' "$r/restored/graph.json" > "$r/restored/reduced.sexp"
cmp "$r/reduced.sexp" "$r/restored/reduced.sexp"
"$b/compose" verify "$r/restored/reduced.sexp" > "$r/restored/replay.tsv"
cmp "$r/reference.tsv" "$r/restored/replay.tsv"
perl -MJSON::PP -0777 -ne 'print decode_json($_)->{tsv}' "$r/restored/controller.json" > "$r/restored/qualified.tsv"
cmp "$r/admitted/qualified.tsv" "$r/restored/qualified.tsv"
# Existing native Plumbline WORM chain; fixed evidence file list, external
# count/head/digest anchor and actual content readback. No world commitment.
sha256sum "$d/"*.hs "$d/"*.lisp "$d/"*.pl "$d/"*.java "$d/"*.c "$d/"*.v "$d/replay.sh" "$v/SymbolicLife.v" "$g/LifeGrammar.hs" "$g/life.c" "$j/EuclideanDivision.java" compiler/constraints/typed/src/Dsss/Circuit/*.hs compiler/constraints/affine/Affine.pm "$m/original/src/primitives.lisp" runtime/vortex/ErrantGGML.hs compiler/pueir/common/src/Sha256.hs runtime/orchestrator/training/bio001/memory.lisp > "$r/source.sha256"
"$ghc" -O2 -hide-all-packages -package base -iruntime/vortex -icompiler/pueir/common/src -outputdir "$b/seal" -o "$b/worm" "$d/Seal.hs"
(cd "$r";"$b/worm" create > anchor.tsv; "$b/worm" verify "$(cat anchor.tsv)" > anchored-readback.tsv;cmp anchor.tsv anchored-readback.tsv)
[ "$(cut -d' ' -f1 "$r/anchor.tsv")" = 21 ]
# Independently check chain hash with core SHA-256 tool.
test "$(hash "$r/worm_chain.txt")" = "$(cut -d' ' -f3 "$r/anchor.tsv")"
cd "$r"
cp worm_chain.txt "$b/chain"
cp composed.tsv "$b/composed"
reject(){ if "$b/worm" verify "$(cat anchor.tsv)" > "$b/rejected.log" 2>&1;then exit 1;fi; }
printf 'alteration\n' >> composed.tsv; reject;cp "$b/composed" composed.tsv
sed '$d' "$b/chain" > worm_chain.txt; reject;cp "$b/chain" worm_chain.txt
printf '\n' >> worm_chain.txt; reject;cp "$b/chain" worm_chain.txt
: > worm_chain.txt; reject;cp "$b/chain" worm_chain.txt
sed '1s/./0/' "$b/chain" > worm_chain.txt; if cmp -s "$b/chain" worm_chain.txt;then sed '1s/./1/' "$b/chain" > worm_chain.txt;fi;reject;cp "$b/chain" worm_chain.txt
"$b/worm" verify "$(cat anchor.tsv)" > anchored-readback.tsv
printf 'words=59049\nlife=512\naffine_unique_minima=512\nwrong_branch_rejections=512\nproofs=11\npueir_positive=512\npueir_negative=1\nqa_batch_rows=512\nqa_active_facts=2\nqa_commit_denied=1\nworm_records=21\nworm_controls=5\nworld_ticks=0\n' > qualification.tsv
sha256sum dsss.tsv c3.tsv marlborg.tsv sovereign.tsv independent.tsv formal.tsv jvm-words.tsv c-words.tsv plan.sexp reduced.sexp rewrite.tsv composed.tsv reference.tsv affine.tsv sources.tsv expected.tsv candidates.tsv policy.tsv admitted/positive.bin admitted/counterexamples.bin admitted/qualified.tsv admitted/mismatches.tsv admitted/admission.tsv readback.tsv program.json observations.json provenance.json overbound-fixture.tsv qa-boundary.tsv fixture.tsv ledger.tsv events.tsv spec.tsv active.tsv restored/graph.json restored/controller.json restored/lineage.json restored/active.tsv restored/reduced.sexp restored/replay.tsv restored/qualified.tsv restored/fresh.tsv source.sha256 worm_chain.txt anchor.tsv anchored-readback.tsv qualification.tsv > canonical.sha256
cat qualification.tsv
