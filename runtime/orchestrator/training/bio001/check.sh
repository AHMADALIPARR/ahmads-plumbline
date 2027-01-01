#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 1 ] || { echo 'usage: check.sh NEW_OUTPUT' >&2;exit 2; }
mkdir "$1";out=$(realpath "$1")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd);cd "$root"
d=runtime/orchestrator/training/bio001
b="$out/build";mkdir "$b"
go=${GO:-go};ghc=${GHC:-ghc};sbcl=${SBCL:-sbcl};patscc=${PATSCC:-patscc};cc=${CC:-cc}
hash(){ sha256sum "$1"|cut -d' ' -f1; }
"$go" version >"$b/go-version.txt"; "$ghc" --version >"$b/ghc-version.txt"; "$sbcl" --version >"$b/sbcl-version.txt"
GOTOOLCHAIN=local GOPROXY=off GO111MODULE=off GOCACHE="$b/go-cache" "$go" build -o "$b/bridge" ./research/smp-bridge/sexpr
GOTOOLCHAIN=local GOPROXY=off GOCACHE="$b/go-cache" "$go" -C compiler/pueir/kernel/go build -o "$b/pueir" .
"$ghc" --make -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$b/ref-build" -o "$b/reference" "$d/Reference.hs"
"$ghc" --make -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$b/qa-build" -o "$b/qa-reference" kernel/inhibition/Reference.hs
sha256sum -c runtime/orchestrator/resonance/plasma/authority-source.sha256 > "$b/authority-source-check.txt"
a=research/plumbline-005/authority
# GHC 9.6 reports a preexisting Sha256 fixed-array pattern warning; retain it.
"$ghc" --make -O2 -Wall -Werror -Wno-error=incomplete-uni-patterns -hide-all-packages -package base -iverify/omega -icompiler/pueir/common/src -outputdir "$b/journal-build" -o "$b/journal" "$a/Journal.hs" >"$b/journal-build.log" 2>&1
(cd "$b" && "$patscc" -DATS_MEMALLOC_LIBC -IATS "$root/verify/linear" -I"$root/verify/linear" -I"$root/$a" -o authority "$root/verify/linear/linear_proofs.dats" "$root/verify/linear/wire_boundary.c" "$root/$a/transaction.c" "$root/$a/Authority.dats") >"$b/authority-build.log" 2>&1
"$cc" -O2 -std=c99 -pedantic -Wall -Wextra -Werror -Iruntime/orchestrator/ticks "$d/check-boundary.c" runtime/orchestrator/ticks/world_tick.c runtime/orchestrator/resonance/crypto/sha256.c -o "$b/boundary"
"$b/bridge" expr <"$d/genome.sexp" >"$b/genome.sexp";cmp "$d/genome.sexp" "$b/genome.sexp"
"$b/reference" "$d/environment.tsv" >"$b/reference-ledger.tsv"
candidate_digest=$(sha256sum "$d/organism.pl" kernel/symbolic/multiway/lib/QLambda/Multiway.pm "$d/genome.json" "$b/genome.sexp" "$d/environment.tsv" | awk '{print $1}' | sha256sum | cut -d' ' -f1)
reference_digest=$(sha256sum "$d/Reference.hs" "$d/environment.tsv" | awk '{print $1}' | sha256sum | cut -d' ' -f1)
records() {
 awk -F '\t' -v OFS='\t' -v backend="$2" -v digest="$3" '
 {if(NF!=11)exit 1;v=$1;for(i=2;i<=NF;i++)v=v "," $i;print "SYMBOLIC_TRANSFER","11","INT","BIO_CHAIN_LEDGER","I_" $1,v,"EXACT","0","BIO_TICK_" $1,backend,digest}' "$1"
}
run() {
 r="$out/$1";mkdir "$r"
 perl "$d/organism.pl" "$d/genome.json" "$b/genome.sexp" "$d/environment.tsv" "$r/organism" >"$r/organism.log"
 cmp "$r/organism/ledger.tsv" "$b/reference-ledger.tsv"
 grep -Fx 'SELECTED_EVENTS=4' "$r/organism.log"
 grep -Fx 'WORLD_TICKS_COMMITTED=0' "$r/organism.log"
 printf 'BIO_PERL\t%s\nBIO_HASKELL\t%s\nFALSE_CONTROL\t%s\n' "$candidate_digest" "$reference_digest" "$candidate_digest" >"$r/sources.tsv"
 records "$r/organism/ledger.tsv" BIO_PERL "$candidate_digest" >"$r/candidates.tsv"
 records "$b/reference-ledger.tsv" BIO_HASKELL "$reference_digest" >"$r/reference.tsv"
 awk -F '\t' -v OFS='\t' 'NR==1{$5="I_NEG";$9="BIO_NEG";print}' "$r/reference.tsv" >"$r/neg-ref.tsv"
 cat "$r/neg-ref.tsv" >>"$r/reference.tsv"
 awk -F '\t' -v OFS='\t' -v digest="$candidate_digest" '{sub(/^1,4,0,4,0,/,"1,4,0,4,1,",$6);$10="FALSE_CONTROL";$11=digest;print}' "$r/neg-ref.tsv" >>"$r/candidates.tsv"
 printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(hash "$r/sources.tsv")" "$(hash "$r/reference.tsv")" >"$r/policy.tsv"
 "$b/pueir" --tensor-admit "$r/policy.tsv" "$(hash "$r/policy.tsv")" "$r/sources.tsv" "$r/reference.tsv" "$r/candidates.tsv" "$r/admitted" >"$r/admit.log"
 "$b/pueir" --tensor-check "$r/policy.tsv" "$(hash "$r/policy.tsv")" "$r/sources.tsv" "$r/reference.tsv" "$r/admitted/positive.bin" "$r/admitted/counterexamples.bin" >"$r/readback.tsv"
 grep -Fx "$(printf 'POSITIVE\t8')" "$r/admitted/admission.tsv"
 grep -Fx "$(printf 'COUNTEREXAMPLES\t1')" "$r/admitted/admission.tsv"
 for m in DUPLICATE MALFORMED UNAUTHORIZED UNQUALIFIED;do grep -Fx "$(printf '%s\t0' "$m")" "$r/admitted/admission.tsv";done
 # Ingest only the bounded numeric observations whose exact independent
 # reference survived Go readback. A graph event itself is not authority.
 for tick in 7 8;do
   t="$r/t$tick";mkdir "$t" "$t/restored"
   awk -F '\t' -v OFS='\t' -v n="$tick" '
     NF==12 && $1=="SYMBOLIC_TRANSFER" && $4=="BIO_CHAIN_LEDGER" && $9~/^BIO_TICK_[1-8]$/ && length($12)==64 {
       k=substr($9,10)+0; if(k<=n){if(seen[k]++)exit 1;print "SEED",$9;print "RULE","BIO_R"k,"BIO_PERSIST_"k,$9;count++}}
     END{if(count!=n)exit 1;print "HYP","BIO_COMMIT_REQUEST";print "ACTION","BIO_COMMIT","BIO_COMMIT_REQUEST",0;print "CHECKPOINT","BIO_LOCAL"}' "$r/admitted/qualified.tsv" >"$t/fixture.tsv"
   "$b/qa-reference" "$t/fixture.tsv" "$t/expected.tsv" "$t/expected-events.tsv" "$t/expected-spec.tsv"
   "$sbcl" --script "$d/memory.lisp" "$t/fixture.tsv" "$t/ledger.tsv" "$t/events.tsv" "$t/spec.tsv" "$t/memory.core" "$t/active.tsv" "$r/organism/graph-$tick.json" "$r/organism/controller-$tick.json" "$r/organism/lineage.json" "BIO_TICK_$tick" >"$t/save.log" 2>&1 || { tail -n 20 "$t/save.log" >&2;exit 1; }
   cmp "$t/expected.tsv" "$t/ledger.tsv";cmp "$t/expected-events.tsv" "$t/events.tsv";cmp "$t/expected-spec.tsv" "$t/spec.tsv"
   grep -Fx "$(printf 'ACTION\tBIO_COMMIT\tDENIED\t0')" "$t/ledger.tsv"
   sha256sum "$t/memory.core" >"$t/core.sha256";sha256sum -c "$t/core.sha256"
   "$sbcl" --core "$t/memory.core" "$t/restored" >"$t/restore.log" 2>&1 || { tail -n 20 "$t/restore.log" >&2;exit 1; }
   cmp "$t/active.tsv" "$t/restored/active.tsv"
   cmp "$r/organism/graph-$tick.json" "$t/restored/graph.json"
   cmp "$r/organism/controller-$tick.json" "$t/restored/controller.json"
   cmp "$r/organism/lineage.json" "$t/restored/lineage.json"
   grep -Fx BIO_FRESH_OBSERVATION "$t/restored/fresh.tsv"
 done
 # Authentic native authority boundary, isolated experiment namespace.
 # Graph observations are NOT the authorized PLUMBLINE-004A wire.
 mkdir -m700 "$r/registry";ns=$(printf BIO-AGENT-001-CANDIDATE | sha256sum | cut -d' ' -f1);empty=$(printf ''|sha256sum|cut -d' ' -f1)
 journal="$r/registry/$ns/journal"
 "$b/authority" "$b/journal" "$r/registry" "$ns" init 0 1 "$empty" "$empty" - - - >"$r/init.log" 2>&1
 before=$(hash "$journal")
 : >"$r/authority-exits.tsv"
 for op in issue commit;do
   rc=0
   "$b/authority" "$b/journal" "$r/registry" "$ns" "$op" 1 1 "$(hash "$r/organism/controller-8.json")" "$(hash "$r/admitted/positive.bin")" "$r/organism/controller-8.json" "$r/admitted/positive.bin" "$r/admitted/positive.bin" >"$r/$op.log" 2>&1 || rc=$?
   test "$rc" -ne 0;test "$(hash "$journal")" = "$before";printf '%s\t%s\n' "$op" "$rc" >>"$r/authority-exits.tsv"
 done
 "$b/journal" status "$journal" "$ns" >"$r/authority-state.tsv"
 grep -Fx "$(printf 'STATE\t1\t0\t0\t0\t0')" "$r/authority-state.tsv"
 "$b/boundary" "$r/t7/memory.core" "$r/t7/restored/controller.json" "$r/t7/restored/graph.json" "$r/t8/memory.core" "$r/t8/restored/controller.json" "$r/t8/restored/graph.json" >"$r/world-boundary.tsv"
 grep -Fx "$(printf 'WORLD_TICKS_COMMITTED\t0')" "$r/world-boundary.tsv"
 # Canonical replay excludes actual native heap bytes and run-specific paths.
 (cd "$r";sha256sum organism/ledger.tsv organism/trace.json organism/lineage.json organism/graph-*.json organism/controller-*.json admitted/positive.bin admitted/counterexamples.bin admitted/qualified.tsv admitted/mismatches.tsv admitted/admission.tsv readback.tsv t7/fixture.tsv t7/ledger.tsv t7/events.tsv t7/spec.tsv t7/active.tsv t7/restored/graph.json t7/restored/controller.json t7/restored/lineage.json t7/restored/fresh.tsv t8/fixture.tsv t8/ledger.tsv t8/events.tsv t8/spec.tsv t8/active.tsv t8/restored/graph.json t8/restored/controller.json t8/restored/lineage.json t8/restored/fresh.tsv authority-exits.tsv authority-state.tsv world-boundary.tsv >replay.sha256)
}
run first
run second
cmp "$out/first/replay.sha256" "$out/second/replay.sha256"
printf 'BIO_FIXED_RULE_SIMULATION_TICKS\t8\nBIO_SELECTED_EVENTS\t4\nBIO_STARVED_TICKS\t4\nBIO_LEDGER_VECTOR_COMPONENTS\t88/88\nGO_POSITIVE\t8\nGO_NEGATIVE\t1\nNATIVE_QA5_RESTORED_IMAGES\t4/4\nATS_ISSUE_COMMIT_DENIED_PER_RUN\t2/2\nCANONICAL_REPLAY\t%s/%s\nWORLD_TICKS_COMMITTED\t0\nG7\tUNSEALED\n' "$(wc -l <"$out/first/replay.sha256")" "$(wc -l <"$out/second/replay.sha256")" >"$out/qualification.tsv"
cat "$out/qualification.tsv"
