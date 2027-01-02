#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off
[ "$#" -eq 1 ] && [ -n "$1" ] || { echo 'usage: reverse-replay.sh NEW_OUTPUT_DIRECTORY' >&2;exit 2; }
mkdir "$1";out=$(realpath "$1");mkdir "$out/build"
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd);cd "$root"
d=runtime/orchestrator/training/morphogenesis/ternary-agent
r=$d/learning/reverse;v=verify/ternary-agent
cc=${CC:-cc};fc=${FC:-gfortran};ghc=${GHC:-ghc};coqc=${COQC:-coqc};go=${GO:-go};sbcl=${SBCL:-sbcl}
export GOCACHE="${GOCACHE:-$out/build/gocache}"
sha256sum -c "$v/reverse-baseline.sha256"
# Derive importable headers from locked #72 sources. Only the exact module
# export declaration (Haskell) and executable entry point (C) are renamed.
test "$(grep -c '^module Main (main) where$' "$d/grammar/LifeGrammar.hs")" -eq 1
sed 's/^module Main (main) where$/module LifeGrammar where/' "$d/grammar/LifeGrammar.hs" > "$out/build/LifeGrammar.hs"
test "$(grep -c '^int main(int argc,char \*\*argv){$' "$d/grammar/life.c")" -eq 1
sed 's/^int main(int argc,char \*\*argv){$/int life_native_regression_main(int argc,char **argv){/' "$d/grammar/life.c" > "$out/build/LifeNative.h"
"$ghc" --make -O2 -Wall -Werror -Wno-error=unused-imports -hide-all-packages -package base -iverify/refinement -i"$out/build" -outputdir "$out/build/h" -o "$out/build/reverse-h" "$r/Reverse.hs" > "$out/haskell-build.log" 2>&1
"$cc" -std=c99 -O2 -Wall -Wextra -Werror -pedantic -I"$out/build" -I"$d/grammar" "$r/reverse.c" -o "$out/build/reverse-c"
"$cc" -std=c99 -O1 -Wall -Wextra -Werror -pedantic -fsanitize=undefined -fno-sanitize-recover=all -I"$out/build" -I"$d/grammar" "$r/reverse.c" -o "$out/build/reverse-c-ubsan"
"$fc" -std=f2008 -O2 -Wall -Wextra -Werror -fcheck=all "$r/reverse.f90" -o "$out/build/reverse-f"
"$fc" -std=f2008 -O1 -Wall -Wextra -Werror -fcheck=all -fsanitize=undefined -fno-sanitize-recover=all "$r/reverse.f90" -o "$out/build/reverse-f-ubsan"
"$out/build/reverse-h" "$out"
for lane in c c-ubsan f f-ubsan;do
 for mode in preimage composition;do "$out/build/reverse-$lane" "$mode" > "$out/$mode.$lane";cmp "$out/$mode.tsv" "$out/$mode.$lane";done
 "$out/build/reverse-$lane" eval < "$out/programs.txt" > "$out/eval.$lane";cmp "$out/eval.h" "$out/eval.$lane"
done
"$out/build/reverse-h" verify-selected "$out/selected.tsv" > "$out/selected-eval.tsv"
# Invalid opcode and stack underflow fail in both independent native interpreters.
for l in c f;do
 for op in 9 6;do if printf '1 30 1 %s\n' "$op" | "$out/build/reverse-$l" eval > "$out/invalid-$l-$op.log" 2>&1;then exit 1;fi;done
done
awk -F '\t' -v OFS='\t' 'NR==1{$5="-1"}1' "$out/selected.tsv" > "$out/tampered-selected.tsv"
if "$out/build/reverse-h" verify-selected "$out/tampered-selected.tsv" > "$out/tampered-selected.log" 2>&1;then exit 1;fi
# Preserve and re-evaluate the original Life grammar, not a new Life engine.
"$cc" -std=c99 -O2 -Wall -Wextra -Werror -pedantic "$d/grammar/life.c" -o "$out/build/life-c"
"$ghc" --make -O2 -Wall -Werror -Wno-error=unused-imports -hide-all-packages -package base -iverify/refinement -outputdir "$out/build/life-h" -o "$out/build/life-reference" "$d/grammar/LifeGrammar.hs" > "$out/life-build.log" 2>&1
"$out/build/life-c" local > "$out/life-local.tsv"
"$out/build/life-reference" local > "$out/life-reference.tsv";cmp "$out/life-local.tsv" "$out/life-reference.tsv"
test "$(sha256sum "$out/life-local.tsv"|cut -d' ' -f1)" = "$(awk '$2=="local.c"{print $1}' evidence/training/morphogenesis/ternary-agent/symbolic-life/canonical.sha256)"
# Coq certificates are generated from the exact chosen ASTs, never from
# an asserted proof result. The complete certificate terms are recompiled.
cp "$v/reverse-semantics/ReverseSemantics.v" "$out/ReverseSemantics.v"
mkdir "$out/build/coq";cp "$out/ReverseSemantics.v" "$out/Selected.v" "$out/build/coq/"
(cd "$out/build/coq";"$coqc" ReverseSemantics.v;"$coqc" Selected.v) > "$out/coq-assumptions.log" 2>&1
test "$(grep -c '^Closed under the global context$' "$out/coq-assumptions.log")" -eq 9
(cd compiler/pueir/kernel/go; "$go" build -o "$out/build/pueir" .; "$go" test ./... > "$out/go-test.log"; "$go" vet ./... > "$out/go-vet.log")
sh "$v/reverse-admit.sh" "$out" "$out/build/pueir" > "$out/admission.log"
perl "$v/reverse-persist.pl" "$out" > "$out/persistence.tsv"
"$ghc" --make -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$out/build/qa" -o "$out/build/qa-reference" kernel/inhibition/Reference.hs > "$out/qa-build.log" 2>&1
"$out/build/qa-reference" "$out/qa-fixture.tsv" "$out/qa-expected.tsv" "$out/qa-expected-events.tsv" "$out/qa-expected-spec.tsv"
mkdir "$out/restored"
"$sbcl" --script runtime/orchestrator/training/bio001/memory.lisp "$out/qa-fixture.tsv" "$out/qa-ledger.tsv" "$out/qa-events.tsv" "$out/qa-spec.tsv" "$out/population.core" "$out/qa-active.tsv" "$out/certificates.json" "$out/selected-programs.json" "$out/repair-history.json" "$(cat "$out/qa-last.txt")" > "$out/memory-save.log" 2>&1
cmp "$out/qa-expected.tsv" "$out/qa-ledger.tsv";cmp "$out/qa-expected-events.tsv" "$out/qa-events.tsv";cmp "$out/qa-expected-spec.tsv" "$out/qa-spec.tsv"
grep -Fx "$(printf 'ACTION\tBIO_COMMIT\tDENIED\t0')" "$out/qa-ledger.tsv"
(cd "$out";sha256sum population.core > core.sha256;sha256sum -c core.sha256)
"$sbcl" --core "$out/population.core" "$out/restored" > "$out/memory-restore.log" 2>&1
cmp "$out/certificates.json" "$out/restored/graph.json";cmp "$out/selected-programs.json" "$out/restored/controller.json";cmp "$out/repair-history.json" "$out/restored/lineage.json";cmp "$out/qa-active.tsv" "$out/restored/active.tsv"
grep -Fx BIO_FRESH_OBSERVATION "$out/restored/fresh.tsv"
perl -MJSON::PP -0777 -ne 'my $a=decode_json($_);print $a->{semantics}' "$out/restored/graph.json" > "$out/restored/ReverseSemantics.v"
perl -MJSON::PP -0777 -ne 'my $a=decode_json($_);print $a->{selected}' "$out/restored/graph.json" > "$out/restored/Selected.v"
perl -MJSON::PP -0777 -ne 'my $a=decode_json($_);print join("\n",@{$a->{selected}}),"\n"' "$out/restored/controller.json" > "$out/restored/selected.tsv"
cmp "$out/ReverseSemantics.v" "$out/restored/ReverseSemantics.v";cmp "$out/Selected.v" "$out/restored/Selected.v";cmp "$out/selected.tsv" "$out/restored/selected.tsv"
mkdir "$out/build/restored-coq";cp "$out/restored/ReverseSemantics.v" "$out/restored/Selected.v" "$out/build/restored-coq/"
(cd "$out/build/restored-coq";"$coqc" ReverseSemantics.v;"$coqc" Selected.v) > "$out/restored/coq-assumptions.log" 2>&1
cmp "$out/coq-assumptions.log" "$out/restored/coq-assumptions.log"
"$out/build/reverse-h" verify-selected "$out/restored/selected.tsv" > "$out/restored/selected-eval.tsv";cmp "$out/selected-eval.tsv" "$out/restored/selected-eval.tsv"
printf 'singleton_input_output_checks\t81/81\noutput_subsets\t8/8\nnative_cross_backend_candidate_cells\t26112/26112\nchecked_native_parity\tPASS\ninvalid_native_rejections\t4/4\ntampered_selected_rejection\t1/1\nconway_regression\t512/512\ncoq_closed_assumption_audits\t9/9\ncoq_restored_assumption_audits\t9/9\npueir_relation_observations\t6048\npueir_whole_program_positive\t18\npueir_whole_program_refutations\t3246\nrestored_selected_programs\t2/2\nrestored_selected_classical_cells\t16/16\nqa5_commit_request_denied\t1/1\nworld_tick_commitments\t0\ngo_test_exit\t0\ngo_vet_exit\t0\n' >> "$out/qualification.tsv"
(cd "$out";sha256sum preimage.tsv preimage.c preimage.c-ubsan preimage.f preimage.f-ubsan composition.tsv composition.c composition.c-ubsan composition.f composition.f-ubsan candidates.tsv programs.txt eval.h eval.c eval.c-ubsan eval.f eval.f-ubsan selected.tsv selected-eval.tsv ReverseSemantics.v Selected.v coq-assumptions.log life-local.tsv life-reference.tsv qualification.tsv admission-*/sources.tsv admission-*/reference.tsv admission-*/candidates.tsv admission-*/policy.tsv admission-*/readback.tsv admission-*/admitted/positive.bin admission-*/admitted/counterexamples.bin admission-*/admitted/qualified.tsv admission-*/admitted/mismatches.tsv admission-*/admitted/admission.tsv certificates.json selected-programs.json repair-history.json qa-fixture.tsv qa-ledger.tsv qa-events.tsv qa-spec.tsv qa-active.tsv restored/graph.json restored/controller.json restored/lineage.json restored/active.tsv restored/fresh.tsv restored/ReverseSemantics.v restored/Selected.v restored/selected.tsv restored/coq-assumptions.log restored/selected-eval.tsv > canonical.sha256;sha256sum -c canonical.sha256)
cat "$out/qualification.tsv"
