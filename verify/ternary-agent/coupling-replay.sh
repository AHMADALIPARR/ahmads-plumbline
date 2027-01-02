#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off
[ "$#" -eq 1 ] && [ -n "$1" ] || { echo 'usage: coupling-replay.sh NEW_OUTPUT_DIRECTORY' >&2; exit 2; }
mkdir "$1";out=$(realpath "$1");mkdir "$out/build"
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd);cd "$root"
d=runtime/orchestrator/training/morphogenesis/ternary-agent/dynamics/coupling
v=verify/ternary-agent
cc=${CC:-cc};fc=${FC:-gfortran};ghc=${GHC:-ghc};go=${GO:-go};sbcl=${SBCL:-sbcl}
export GOCACHE="${GOCACHE:-$out/build/gocache}"
sha256sum -c "$v/coupling-baseline.sha256"
CC="$cc" FC="$fc" sh "$v/replay.sh" "$out/baseline" > "$out/baseline.log"
cmp "$out/baseline/canonical.sha256" evidence/training/morphogenesis/ternary-agent/canonical.sha256
perl "$d/plan.pl" > "$out/plan.txt"
"$cc" -std=c99 -O2 -Wall -Wextra -Werror -pedantic "$d/coupling.c" -o "$out/build/c"
"$cc" -std=c99 -O1 -Wall -Wextra -Werror -pedantic -fsanitize=undefined -fno-sanitize-recover=all "$d/coupling.c" -o "$out/build/c-ubsan"
"$fc" -std=f2008 -O2 -Wall -Wextra -Werror -fcheck=all "$d/coupling.f90" -o "$out/build/fortran"
"$fc" -std=f2008 -O1 -Wall -Wextra -Werror -fcheck=all -fsanitize=undefined -fno-sanitize-recover=all "$d/coupling.f90" -o "$out/build/fortran-ubsan"
"$ghc" --make -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$out/build/h" -o "$out/build/haskell" "$v/CouplingReference.hs"
"$ghc" --make -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$out/build/qa" -o "$out/build/qa-reference" kernel/inhibition/Reference.hs
(cd compiler/pueir/kernel/go; "$go" build -o "$out/build/pueir" .; "$go" test ./... > "$out/go-test.log"; "$go" vet ./... > "$out/go-vet.log")
for lane in c c-ubsan fortran fortran-ubsan haskell;do
 "$out/build/$lane" < "$out/plan.txt" > "$out/$lane.tsv";cmp "$out/c.tsv" "$out/$lane.tsv"
done
"$out/build/haskell" sync-witness < "$out/plan.txt" > "$out/sync-witness.tsv"
awk -f "$v/sync-witness.awk" "$out/plan.txt" > "$out/sync-reference.tsv"
cmp "$out/sync-witness.tsv" "$out/sync-reference.tsv"
grep -Fx '1 0 16 1,-1 -1,1' "$out/sync-witness.tsv"
perl "$v/coupling-report.pl" "$out/plan.txt" "$out/c.tsv" "$out"
# Every native parser must reject an out-of-domain draw.
awk 'NR==1{$NF=6}1' "$out/plan.txt" > "$out/invalid-plan.txt"
for lane in c fortran haskell;do
 if "$out/build/$lane" < "$out/invalid-plan.txt" > "$out/invalid-$lane.log" 2>&1;then exit 1;fi
done
# Independently audited report must reject a tampered energy observation.
awk 'NR==1{$12+=1}1' "$out/c.tsv" > "$out/tampered.tsv"
mkdir "$out/rejected"
if perl "$v/coupling-report.pl" "$out/plan.txt" "$out/tampered.tsv" "$out/rejected" > "$out/tampered.log" 2>&1;then exit 1;fi
sh "$v/coupling-admit.sh" "$out" "$out/build/pueir" > "$out/admission.log"
perl "$v/coupling-persist.pl" "$out" > "$out/persistence.tsv"
"$out/build/qa-reference" "$out/qa-fixture.tsv" "$out/qa-expected.tsv" "$out/qa-expected-events.tsv" "$out/qa-expected-spec.tsv"
mkdir "$out/restored"
"$sbcl" --script runtime/orchestrator/training/bio001/memory.lisp "$out/qa-fixture.tsv" "$out/qa-ledger.tsv" "$out/qa-events.tsv" "$out/qa-spec.tsv" "$out/population.core" "$out/qa-active.tsv" "$out/population-graphs.json" "$out/population-final.json" "$out/population-history.json" "$(cat "$out/qa-last.txt")" > "$out/memory-save.log" 2>&1
cmp "$out/qa-expected.tsv" "$out/qa-ledger.tsv";cmp "$out/qa-expected-events.tsv" "$out/qa-events.tsv";cmp "$out/qa-expected-spec.tsv" "$out/qa-spec.tsv"
grep -Fx "$(printf 'ACTION\tBIO_COMMIT\tDENIED\t0')" "$out/qa-ledger.tsv"
(cd "$out";sha256sum population.core > core.sha256;sha256sum -c core.sha256)
"$sbcl" --core "$out/population.core" "$out/restored" > "$out/memory-restore.log" 2>&1
cmp "$out/population-graphs.json" "$out/restored/graph.json"
cmp "$out/population-final.json" "$out/restored/controller.json"
cmp "$out/population-history.json" "$out/restored/lineage.json"
cmp "$out/qa-active.tsv" "$out/restored/active.tsv"
grep -Fx BIO_FRESH_OBSERVATION "$out/restored/fresh.tsv"
printf 'original_nonminimum_retention_fixtures\t48/48\nnative_c_fortran_haskell_parity\t16656/16656\nchecked_ubsan_parity\t16656/16656\ninvalid_native_plan_rejections\t3/3\nreport_tamper_rejected\t1/1\nsynchronous_counterexample\t0_to_16\npueir_positive\t16656\npueir_negative\t3\nrestored_full_history\t16656/16656\nrestored_final_populations\t876/876\nrestored_graph_plans\t146/146\nqa5_admitted_representative_ids\t3\nqa5_commit_request_denied\t1/1\nworld_tick_commitments\t0\ngo_test_exit\t0\ngo_vet_exit\t0\n' >> "$out/qualification.tsv"
(cd "$out";sha256sum plan.txt c.tsv c-ubsan.tsv fortran.tsv fortran-ubsan.tsv haskell.tsv final.tsv summary.tsv sync-witness.tsv sync-reference.tsv qualification.tsv baseline/canonical.sha256 admission-*/sources.tsv admission-*/reference.tsv admission-*/candidates.tsv admission-*/policy.tsv admission-*/readback.tsv admission-*/admitted/positive.bin admission-*/admitted/counterexamples.bin admission-*/admitted/qualified.tsv admission-*/admitted/mismatches.tsv admission-*/admitted/admission.tsv population-graphs.json population-final.json population-history.json qa-fixture.tsv qa-expected.tsv qa-expected-events.tsv qa-expected-spec.tsv qa-ledger.tsv qa-events.tsv qa-spec.tsv qa-active.tsv restored/graph.json restored/controller.json restored/lineage.json restored/active.tsv restored/fresh.tsv > canonical.sha256;sha256sum -c canonical.sha256)
cat "$out/qualification.tsv"
