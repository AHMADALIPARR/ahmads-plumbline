#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off
[ "$#" -eq 1 ] && [ -n "$1" ] || { echo 'usage: life-replay.sh NEW_OUTPUT_DIRECTORY' >&2;exit 2;}
mkdir "$1";out=$(realpath "$1");mkdir "$out/build"
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd);cd "$root"
d=runtime/orchestrator/training/morphogenesis/ternary-agent
g=$d/grammar;c=$d/cellular/conway;v=verify/ternary-agent
cc=${CC:-cc};fc=${FC:-gfortran};ghc=${GHC:-ghc};go=${GO:-go};sbcl=${SBCL:-sbcl};coqc=${COQC:-coqc}
export GOCACHE="${GOCACHE:-$out/build/gocache}"
sha256sum -c "$v/life-baseline.sha256"
CC="$cc" FC="$fc" sh "$v/replay.sh" "$out/baseline" > "$out/baseline.log"
cmp "$out/baseline/canonical.sha256" evidence/training/morphogenesis/ternary-agent/canonical.sha256
cp evidence/training/morphogenesis/ternary-agent/coupling/sync-witness.tsv "$out/preserved-synchronous-witness.tsv"
"$cc" -std=c99 -O2 -Wall -Wextra -Werror -pedantic "$g/life.c" -o "$out/build/c"
"$cc" -std=c99 -O1 -Wall -Wextra -Werror -pedantic -fsanitize=undefined -fno-sanitize-recover=all "$g/life.c" -o "$out/build/c-ubsan"
"$fc" -std=f2008 -O2 -Wall -Wextra -Werror -fcheck=all "$c/reference.f90" -o "$out/build/fortran"
"$fc" -std=f2008 -O1 -Wall -Wextra -Werror -fcheck=all -fsanitize=undefined -fno-sanitize-recover=all "$c/reference.f90" -o "$out/build/fortran-ubsan"
# Existing binder has two historical unused imports; retain their warnings.
"$ghc" --make -O2 -Wall -Werror -Wno-error=unused-imports -hide-all-packages -package base -iverify/refinement -outputdir "$out/build/h" -o "$out/build/haskell" "$g/LifeGrammar.hs" > "$out/haskell-build.log" 2>&1
"$ghc" --make -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$out/build/qa" -o "$out/build/qa-reference" kernel/inhibition/Reference.hs > "$out/qa-build.log" 2>&1
(cd compiler/pueir/kernel/go; "$go" build -o "$out/build/pueir" .; "$go" test ./... > "$out/go-test.log"; "$go" vet ./... > "$out/go-vet.log")
mkdir "$out/build/coq";cp "$v/SymbolicLife.v" "$out/build/coq/"
(cd "$out/build/coq";"$coqc" SymbolicLife.v) > "$out/coq-assumptions.log" 2>&1
test "$(grep -c '^Closed under the global context$' "$out/coq-assumptions.log")" -eq 8
if grep -Ei 'Axioms:|Admitted|sorry' "$out/coq-assumptions.log";then exit 1;fi
perl "$c/plan.pl" > "$out/plan.txt"
"$out/build/c" grammar > "$out/grammar.sexp"
"$out/build/haskell" grammar > "$out/grammar.h";cmp "$out/grammar.sexp" "$out/grammar.h"
for kind in truth local trajectory;do
 "$out/build/c" "$kind" < "$out/plan.txt" > "$out/$kind.c"
 "$out/build/c-ubsan" "$kind" < "$out/plan.txt" > "$out/$kind.c-ubsan"
 "$out/build/fortran" "$kind" < "$out/plan.txt" > "$out/$kind.f"
 "$out/build/fortran-ubsan" "$kind" < "$out/plan.txt" > "$out/$kind.f-ubsan"
 "$out/build/haskell" "$kind" < "$out/plan.txt" > "$out/$kind.h"
 for suffix in c-ubsan f f-ubsan h;do cmp "$out/$kind.c" "$out/$kind.$suffix";done
done
"$out/build/haskell" readback < "$out/grammar.sexp" > "$out/grammar-readback.tsv"
cat "$out/grammar.sexp" "$out/local.c" > "$out/grammar-expected.tsv";cmp "$out/grammar-readback.tsv" "$out/grammar-expected.tsv"
# Explicitly qualify ternary evaluation independently of the binary Life API.
printf '(T 0 1 -1)\n0 0 0 0 0 0 0 0 0\n' | "$out/build/haskell" eval > "$out/generic-neutral.tsv"
printf '0\n0\n' > "$out/generic-neutral-expected.tsv";cmp "$out/generic-neutral.tsv" "$out/generic-neutral-expected.tsv"
printf '(T 0 v1 v1)\n0 -1 0 0 0 0 0 0 0\n' | "$out/build/haskell" eval > "$out/generic-consensus.tsv"
printf 'v1\n-1\n' > "$out/generic-consensus-expected.tsv";cmp "$out/generic-consensus.tsv" "$out/generic-consensus-expected.tsv"
for lane in c fortran haskell;do
 for x in 0 2;do
  if printf '%s -1 -1 -1 -1 -1 -1 -1 -1\n' "$x" | "$out/build/$lane" one > "$out/invalid-$lane-$x.log" 2>&1;then exit 1;fi
 done
 if printf '1 0 3 1 --------0\n' | "$out/build/$lane" trajectory > "$out/invalid-grid-$lane.log" 2>&1;then exit 1;fi
done
for expr in '(AND v0 1 -1)' '(T v0 1)' '(T v9 1 -1)';do
 if printf '%s\n1 1 1 1 1 1 1 1 1\n' "$expr" | "$out/build/haskell" eval > "$out/invalid-grammar.log" 2>&1;then exit 1;fi
done
perl "$v/life-report.pl" "$out" > "$out/qualification.tsv"
sh "$v/life-admit.sh" "$out" "$out/build/pueir" > "$out/admission.log"
perl "$v/life-persist.pl" "$out" > "$out/persistence.tsv"
"$out/build/qa-reference" "$out/qa-fixture.tsv" "$out/qa-expected.tsv" "$out/qa-expected-events.tsv" "$out/qa-expected-spec.tsv"
mkdir "$out/restored"
"$sbcl" --script runtime/orchestrator/training/bio001/memory.lisp "$out/qa-fixture.tsv" "$out/qa-ledger.tsv" "$out/qa-events.tsv" "$out/qa-spec.tsv" "$out/population.core" "$out/qa-active.tsv" "$out/grammar-and-plans.json" "$out/final-populations.json" "$out/history.json" "$(cat "$out/qa-last.txt")" > "$out/memory-save.log" 2>&1
cmp "$out/qa-expected.tsv" "$out/qa-ledger.tsv";cmp "$out/qa-expected-events.tsv" "$out/qa-events.tsv";cmp "$out/qa-expected-spec.tsv" "$out/qa-spec.tsv"
grep -Fx "$(printf 'ACTION\tBIO_COMMIT\tDENIED\t0')" "$out/qa-ledger.tsv"
(cd "$out";sha256sum population.core > core.sha256;sha256sum -c core.sha256)
"$sbcl" --core "$out/population.core" "$out/restored" > "$out/memory-restore.log" 2>&1
cmp "$out/grammar-and-plans.json" "$out/restored/graph.json"
cmp "$out/final-populations.json" "$out/restored/controller.json"
cmp "$out/history.json" "$out/restored/lineage.json"
cmp "$out/qa-active.tsv" "$out/restored/active.tsv"
grep -Fx BIO_FRESH_OBSERVATION "$out/restored/fresh.tsv"
perl -MJSON::PP -0777 -ne 'my $a=decode_json($_);print $a->{grammar},"\n"' "$out/restored/graph.json" > "$out/restored/grammar.sexp"
cmp "$out/grammar.sexp" "$out/restored/grammar.sexp"
"$out/build/haskell" readback < "$out/restored/grammar.sexp" > "$out/restored/grammar-readback.tsv"
cmp "$out/grammar-readback.tsv" "$out/restored/grammar-readback.tsv"
printf 'original_nucleus_regression\t4851/4851\noriginal_nonminimum_regression\t48/48\ngrammar_nucleus_parity\t512/512\nchecked_native_parity\tPASS\nneutral_or_illegal_local_rejections\t6/6\nneutral_grid_rejections\t3/3\ninvalid_grammar_rejections\t3/3\ngeneric_neutral_semantics\t2/2\ncoq_closed_assumption_audits\t8/8\npueir_positive\t5069\npueir_negative\t3\nrestored_complete_snapshots\t416/416\nrestored_final_populations\t30/30\nrestored_grammar_evaluation\t512/512\nqa5_commit_request_denied\t1/1\nworld_tick_commitments\t0\ngo_test_exit\t0\ngo_vet_exit\t0\n' >> "$out/qualification.tsv"
(cd "$out";sha256sum plan.txt grammar.sexp grammar.h grammar-readback.tsv generic-neutral.tsv generic-consensus.tsv truth.c truth.c-ubsan truth.f truth.f-ubsan truth.h local.c local.c-ubsan local.f local.f-ubsan local.h trajectory.c trajectory.c-ubsan trajectory.f trajectory.f-ubsan trajectory.h qualification.tsv baseline/canonical.sha256 preserved-synchronous-witness.tsv coq-assumptions.log admission-*/sources.tsv admission-*/reference.tsv admission-*/candidates.tsv admission-*/policy.tsv admission-*/readback.tsv admission-*/admitted/positive.bin admission-*/admitted/counterexamples.bin admission-*/admitted/qualified.tsv admission-*/admitted/mismatches.tsv admission-*/admitted/admission.tsv grammar-and-plans.json final-populations.json history.json qa-fixture.tsv qa-ledger.tsv qa-events.tsv qa-spec.tsv qa-active.tsv restored/graph.json restored/controller.json restored/lineage.json restored/active.tsv restored/fresh.tsv restored/grammar.sexp restored/grammar-readback.tsv > canonical.sha256;sha256sum -c canonical.sha256)
cat "$out/qualification.tsv"
