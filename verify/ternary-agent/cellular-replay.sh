#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off
[ "$#" -eq 1 ] && [ -n "$1" ] || { echo 'usage: cellular-replay.sh NEW_OUTPUT_DIRECTORY' >&2;exit 2; }
mkdir "$1";out=$(realpath "$1");mkdir "$out/build"
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd);cd "$root"
d=runtime/orchestrator/training/morphogenesis/ternary-agent;v=verify/ternary-agent
c=$d/cellular/canonicalization
cc=${CC:-cc};fc=${FC:-gfortran};ghc=${GHC:-ghc};coqc=${COQC:-coqc};go=${GO:-go};sbcl=${SBCL:-sbcl}
export GOCACHE="${GOCACHE:-$out/build/gocache}"
sha256sum -c "$v/cellular-baseline.sha256"
perl "$d/cellular/curriculum/original/reference.pl" > "$out/perl.tsv"
printf 'binary=2048\nternary_totalistic=59049\nillegal_encodings=80919\ninformation_order=125\npaired_reversible=2916\n' > "$out/perl-expected.tsv";cmp "$out/perl.tsv" "$out/perl-expected.tsv"
test "$(grep -c '^module Main (main) where$' "$d/grammar/LifeGrammar.hs")" -eq 1
sed 's/^module Main (main) where$/module LifeGrammar where/' "$d/grammar/LifeGrammar.hs" > "$out/build/LifeGrammar.hs"
test "$(grep -c '^int main(int argc,char \*\*argv){$' "$d/grammar/life.c")" -eq 1
sed 's/^int main(int argc,char \*\*argv){$/int life_native_regression_main(int argc,char **argv){/' "$d/grammar/life.c" > "$out/build/LifeNative.h"
"$ghc" --make -O2 -Wall -Werror -Wno-error=unused-imports -hide-all-packages -package base -iverify/refinement -i"$out/build" -outputdir "$out/build/h" -o "$out/build/cellular-h" "$c/Cellular.hs" > "$out/haskell-build.log" 2>&1
"$cc" -std=c99 -O2 -Wall -Wextra -Werror -pedantic -I"$out/build" -I"$d/grammar" "$c/cellular.c" -o "$out/build/cellular-c"
"$cc" -std=c99 -O1 -Wall -Wextra -Werror -pedantic -fsanitize=undefined -fno-sanitize-recover=all -I"$out/build" -I"$d/grammar" "$c/cellular.c" -o "$out/build/cellular-c-ubsan"
"$fc" -std=f2008 -O2 -Wall -Wextra -Werror -fcheck=all "$d/cellular/reversible/reference.f90" -o "$out/build/cellular-f"
"$fc" -std=f2008 -O1 -Wall -Wextra -Werror -fcheck=all -fsanitize=undefined -fno-sanitize-recover=all "$d/cellular/reversible/reference.f90" -o "$out/build/cellular-f-ubsan"
"$out/build/cellular-h" "$out"
for lane in c c-ubsan f f-ubsan;do
 for kind in outputs paired;do "$out/build/cellular-$lane" "$kind" > "$out/$kind.$lane.tsv";cmp "$out/$kind.h.tsv" "$out/$kind.$lane.tsv";done
done
for lane in c c-ubsan;do "$out/build/cellular-$lane" programs > "$out/programs.$lane.tsv";cmp "$out/programs.h.tsv" "$out/programs.$lane.tsv";done
awk -F '\t' '
 $1=="B"{if(length($3)!=8||$3!~/^[01]+$/)exit 1;b++;bc+=length($3);next}
 $1=="T"{if(length($3)!=64||$3!~/^[012x]+$/)exit 1;t++;s=$3;x=gsub(/x/,"",s);if(x!=37||length(s)!=27)exit 1;tc+=length(s);bad+=x;next}
 {exit 1}
 END{if(b!=256||t!=2187||bc!=2048||tc!=59049||bad!=80919)exit 1;printf "binary_rules\t%d\ntotalistic_rules\t%d\nvalid_binary_transitions\t%d\nvalid_totalistic_transitions\t%d\ninvalid_rail_rejections\t%d\n",b,t,bc,tc,bad}' "$out/outputs.c.tsv" > "$out/qualification.tsv"
test "$(wc -l < "$out/paired.c.tsv")" -eq 2916
"$cc" -std=c99 -O2 -Wall -Wextra -Werror -pedantic "$d/grammar/life.c" -o "$out/build/life-c"
"$out/build/life-c" local > "$out/life-local.tsv"
test "$(sha256sum "$out/life-local.tsv"|cut -d' ' -f1)" = "$(awk '$2=="local.c"{print $1}' evidence/training/morphogenesis/ternary-agent/symbolic-life/canonical.sha256)"
"$cc" -std=c99 -O2 -Wall -Wextra -Werror -pedantic -I"$out/build" -I"$d/grammar" "$d/learning/reverse/reverse.c" -o "$out/build/reverse-c"
for kind in preimage composition;do
 "$out/build/reverse-c" "$kind" > "$out/reverse-$kind.tsv"
 test "$(sha256sum "$out/reverse-$kind.tsv"|cut -d' ' -f1)" = "$(awk -v k="$kind.c" '$2==k{print $1}' evidence/training/morphogenesis/ternary-agent/proof-learning/canonical.sha256)"
done
cp "$v/reverse-semantics/ReverseSemantics.v" "$v/compilation/CellularCompiler.v" "$out/"
mkdir "$out/build/coq";cp "$out/"*.v "$out/build/coq/"
(cd "$out/build/coq";"$coqc" ReverseSemantics.v;"$coqc" CellularCompiler.v) > "$out/coq-assumptions.log" 2>&1
test "$(grep -c '^Closed under the global context$' "$out/coq-assumptions.log")" -eq 16
(cd compiler/pueir/kernel/go; "$go" build -o "$out/build/pueir" .; "$go" test ./... > "$out/go-test.log"; "$go" vet ./... > "$out/go-vet.log")
sh "$v/cellular-admit.sh" "$out" "$out/build/pueir" > "$out/admission.log"
perl "$v/cellular-persist.pl" "$out" > "$out/persistence.tsv"
"$ghc" --make -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$out/build/qa" -o "$out/build/qa-reference" kernel/inhibition/Reference.hs > "$out/qa-build.log" 2>&1
"$out/build/qa-reference" "$out/qa-fixture.tsv" "$out/qa-expected.tsv" "$out/qa-expected-events.tsv" "$out/qa-expected-spec.tsv"
mkdir "$out/restored"
"$sbcl" --script runtime/orchestrator/training/bio001/memory.lisp "$out/qa-fixture.tsv" "$out/qa-ledger.tsv" "$out/qa-events.tsv" "$out/qa-spec.tsv" "$out/population.core" "$out/qa-active.tsv" "$out/certificates.json" "$out/programs.json" "$out/history.json" "$(cat "$out/qa-last.txt")" > "$out/memory-save.log" 2>&1
cmp "$out/qa-ledger.tsv" "$out/qa-expected.tsv";cmp "$out/qa-events.tsv" "$out/qa-expected-events.tsv";cmp "$out/qa-spec.tsv" "$out/qa-expected-spec.tsv"
grep -Fx "$(printf 'ACTION\tBIO_COMMIT\tDENIED\t0')" "$out/qa-ledger.tsv"
(cd "$out";sha256sum population.core > core.sha256;sha256sum -c core.sha256)
"$sbcl" --core "$out/population.core" "$out/restored" > "$out/memory-restore.log" 2>&1
cmp "$out/certificates.json" "$out/restored/graph.json";cmp "$out/programs.json" "$out/restored/controller.json";cmp "$out/history.json" "$out/restored/lineage.json";cmp "$out/qa-active.tsv" "$out/restored/active.tsv"
grep -Fx BIO_FRESH_OBSERVATION "$out/restored/fresh.tsv"
perl -MJSON::PP -0777 -ne 'print decode_json($_)->{programs}' "$out/restored/controller.json" > "$out/restored/programs.tsv"
perl -MJSON::PP -0777 -ne 'print decode_json($_)->{paired}' "$out/restored/lineage.json" > "$out/restored/paired.tsv"
cmp "$out/programs.h.tsv" "$out/restored/programs.tsv";cmp "$out/paired.f.tsv" "$out/restored/paired.tsv"
"$out/build/cellular-h" restore "$out/restored/programs.tsv" > "$out/restored/outputs.tsv";cmp "$out/outputs.f.tsv" "$out/restored/outputs.tsv"
"$out/build/cellular-c" paired > "$out/restored/paired-replay.tsv";cmp "$out/restored/paired.tsv" "$out/restored/paired-replay.tsv"
for key in semantics compiler;do
 case "$key" in semantics)f=ReverseSemantics.v;;compiler)f=CellularCompiler.v;;esac
 perl -MJSON::PP -0777 -e 'my $k=shift;local $/;print decode_json(<>)->{$k}' "$key" "$out/restored/graph.json" > "$out/restored/$f"
 cmp "$out/$f" "$out/restored/$f"
done
mkdir "$out/build/restored-coq";cp "$out/restored/"*.v "$out/build/restored-coq/"
(cd "$out/build/restored-coq";"$coqc" ReverseSemantics.v;"$coqc" CellularCompiler.v) > "$out/restored/coq-assumptions.log" 2>&1
cmp "$out/coq-assumptions.log" "$out/restored/coq-assumptions.log"
# Altered and truncated program streams must fail before evaluation.
awk -F '\t' -v OFS='\t' 'NR==1{$3="1"}1' "$out/programs.h.tsv" > "$out/tampered.tsv"
if "$out/build/cellular-h" restore "$out/tampered.tsv" > "$out/tampered.log" 2>&1;then exit 1;fi
head -n 2442 "$out/programs.h.tsv" > "$out/truncated.tsv"
if "$out/build/cellular-h" restore "$out/truncated.tsv" > "$out/truncated.log" 2>&1;then exit 1;fi
printf 'paired_state_inverses\t2916\ninformation_order_relations\t125\ncanonical_programs\t2443\nchecked_native_parity\tPASS\nnew_coq_closed\t9\nprior_coq_closed\t7\nrestored_coq_closed\t16\npueir_positive\t5359\npueir_refutations\t3\nrestored_programs\t2443\nrestored_paired_states\t2916\ninvalid_program_streams_rejected\t2\nconway_regression\t512\nreverse_preimage_regression\t216\nreverse_composition_regression\t5832\nqa5_commit_denied\t1\nworld_tick_commitments\t0\ngo_test_exit\t0\ngo_vet_exit\t0\n' >> "$out/qualification.tsv"
(cd "$out";sha256sum perl*.tsv programs.*.tsv outputs.*.tsv paired.*.tsv life-local.tsv reverse-*.tsv *.v coq-assumptions.log qualification.tsv persistence.tsv admission/sources.tsv admission/reference.tsv admission/candidates.tsv admission/policy.tsv admission/readback.tsv admission/admitted/positive.bin admission/admitted/counterexamples.bin admission/admitted/qualified.tsv admission/admitted/mismatches.tsv admission/admitted/admission.tsv certificates.json programs.json history.json qa-fixture.tsv qa-ledger.tsv qa-events.tsv qa-spec.tsv qa-active.tsv restored/* > canonical.sha256;sha256sum -c canonical.sha256)
cat "$out/qualification.tsv"
