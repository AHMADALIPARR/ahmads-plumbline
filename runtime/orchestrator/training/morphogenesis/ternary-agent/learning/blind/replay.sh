#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off
[ "$#" -eq 1 ] || { echo "usage: replay.sh NEW_OUTPUT_DIRECTORY" >&2;exit 2; }
mkdir "$1";out=$(realpath "$1");mkdir "$out/build" "$out/prior"
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../../../.." && pwd)
cd "$root"
d=runtime/orchestrator/training/morphogenesis/ternary-agent/learning/blind
g=runtime/orchestrator/training/morphogenesis/ternary-agent/grammar
cell=runtime/orchestrator/training/morphogenesis/ternary-agent/cellular/canonicalization
b="$out/build";p="$out/prior"
cc=${CC:-cc};go=${GO_BIN:-go};sbcl=${SBCL_BIN:-sbcl}
export GOCACHE=${GOCACHE:-$b/gocache}
hash(){ sha256sum "$1"|cut -d' ' -f1; }
sed 's/^int main(int argc,char \*\*argv){$/int life_native_regression_main(int argc,char **argv){/' "$g/life.c" > "$b/LifeNative.h"
sed 's/^int main(int argc,char \*\*argv){$/int cellular_regression_main(int argc,char **argv){/' "$cell/cellular.c" > "$b/CellularNative.h"
"$cc" -std=c99 -O2 -Wall -Wextra -Werror -Wno-misleading-indentation -I"$b" -I"$g" "$d/learn.c" -o "$b/learn"
"$cc" -std=c99 -O1 -Wall -Wextra -Werror -Wno-misleading-indentation -fsanitize=undefined -fno-sanitize-recover=all -I"$b" -I"$g" "$d/learn.c" -o "$b/learn-ubsan"
"$go" -C compiler/pueir/kernel/go build -o "$b/pueir" .
perl -Icompiler/constraints/affine "$d/constraints.pl" > "$out/masks.tsv"
rs=$(sha256sum "$d/protocol.pl" "$d/evaluate.pl" "$d/admit.pl" |sha256sum|cut -d' ' -f1)
cs=$(sha256sum "$d/learn.c" "$g/life.c" "$cell/cellular.c" "$d/constraints.pl" compiler/constraints/affine/Affine.pm |sha256sum|cut -d' ' -f1)
admit(){
 dir=$1; key=$2; result=$3; count=$4
 mkdir "$dir"
 test "$(perl "$d/admit.pl" "$key" "$result" "$dir/expected.tsv" "$dir/candidate.tsv" "$rs" "$cs")" = "$count"
 printf 'BLIND_ORACLE\t%s\nBLIND_NATIVE\t%s\n' "$rs" "$cs" > "$dir/sources.tsv"
 printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(hash "$dir/sources.tsv")" "$(hash "$dir/expected.tsv")" > "$dir/policy.tsv"
 "$b/pueir" --tensor-admit "$dir/policy.tsv" "$(hash "$dir/policy.tsv")" "$dir/sources.tsv" "$dir/expected.tsv" "$dir/candidate.tsv" "$dir/admitted" > "$dir/admit.log"
 "$b/pueir" --tensor-check "$dir/policy.tsv" "$(hash "$dir/policy.tsv")" "$dir/sources.tsv" "$dir/expected.tsv" "$dir/admitted/positive.bin" "$dir/admitted/counterexamples.bin" > "$dir/readback.tsv"
 grep -Fx "$(printf 'POSITIVE\t%s' "$count")" "$dir/admitted/admission.tsv"
 for v in COUNTEREXAMPLES DUPLICATE MALFORMED UNAUTHORIZED UNQUALIFIED;do grep -Fx "$(printf '%s\t0' "$v")" "$dir/admitted/admission.tsv";done
}
# Prior is independently learned and admitted before any held-out key is made.
perl "$d/protocol.pl" train 1 "$p/input.tsv" "$p/key.tsv"
"$b/learn" P "$out/masks.tsv" "$p/input.tsv" "$p/results.tsv" "$p/cache.tsv" - >"$p/train.log" 2>&1
perl "$d/evaluate.pl" train "$p/input.tsv" "$p/key.tsv" "$p/results.tsv" > "$p/evaluation.tsv"
admit "$p/admission" "$p/key.tsv" "$p/results.tsv" 16
perl -MJSON::PP -0777 -ne 'print JSON::PP->new->canonical->encode({cache=>$_}),"\n"' "$p/cache.tsv" > "$p/program.json"
perl -MJSON::PP -0777 -ne 'print JSON::PP->new->canonical->encode({qualified=>$_}),"\n"' "$p/admission/admitted/qualified.tsv" > "$p/admitted.json"
digest=$(hash "$p/cache.tsv")
printf '{"cache_sha256":"%s","qualified_sha256":"%s"}\n' "$digest" "$(hash "$p/admission/admitted/qualified.tsv")" > "$p/provenance.json"
printf 'SEED\tBLIND_CACHE_%s\nSEED\tBLIND_PRIOR\nHYP\tBIO_COMMIT_REQUEST\nACTION\tBIO_COMMIT\tBIO_COMMIT_REQUEST\t0\nCHECKPOINT\tBIO_LOCAL\n' "$(printf %s "$digest"|tr 'a-f' 'A-F')" > "$p/fixture.tsv"
"$sbcl" --script runtime/orchestrator/training/bio001/memory.lisp "$p/fixture.tsv" "$p/ledger.tsv" "$p/events.tsv" "$p/spec.tsv" "$p/memory.core" "$p/active.tsv" "$p/program.json" "$p/admitted.json" "$p/provenance.json" BLIND_PRIOR > "$p/save.log" 2>&1
grep -Fx "$(printf 'ACTION\tBIO_COMMIT\tDENIED\t0')" "$p/ledger.tsv"
# Charge whole prior learning cost per seed plus restored image/cache bytes
# (one ledger unit per 64 bytes) amortized over 2450 non-low-budget tasks.
# This deliberately overcharges repeated prior training across seeds.
traincost=$(awk -F '\t' '{s+=$5}END{print s}' "$p/results.tsv")
bytes=$(wc -c < "$p/memory.core");cachebytes=$(wc -c < "$p/cache.tsv")
fee=$(( (traincost+(bytes+63)/64+(cachebytes+63)/64+2449)/2450 ))
printf 'prior_training_units=%s\ncore_bytes=%s\ncache_bytes=%s\nper_task_setup_fee=%s\n' "$traincost" "$bytes" "$cachebytes" "$fee" > "$out/cost-policy.tsv"
# Image sizes can vary by host build. This recorded setup cost is included in
# comparisons; canonical replay is scoped to identical runtime/toolchain.
: > "$out/metrics.tsv";: > "$out/timing.tsv";: > "$out/seed-hashes.tsv"
for seed in $(seq 1 32);do
 s="$out/seed-$seed";mkdir "$s" "$s/restored"
 perl "$d/protocol.pl" test "$seed" "$s/input.tsv" "$s/key.tsv"
 start=$(date +%s%N)
 "$sbcl" --core "$p/memory.core" "$s/restored" > "$s/restore.log" 2>&1
 end=$(date +%s%N);printf '%s\tRESTORE\t%s\tNA\n' "$seed" "$((end-start))" >> "$out/timing.tsv"
 cmp "$p/active.tsv" "$s/restored/active.tsv";cmp "$p/program.json" "$s/restored/graph.json";cmp "$p/admitted.json" "$s/restored/controller.json";cmp "$p/provenance.json" "$s/restored/lineage.json"
 grep -Fx BIO_FRESH_OBSERVATION "$s/restored/fresh.tsv" >/dev/null
 perl -MJSON::PP -0777 -ne 'print decode_json($_)->{cache}' "$s/restored/graph.json" > "$s/cache.tsv"
 test "$(hash "$s/cache.tsv")" = "$digest"
 for lane in A B C;do
   start=$(date +%s%N)
   if [ "$lane" = C ];then "$b/learn" "$lane" "$out/masks.tsv" "$s/input.tsv" "$s/$lane.tsv" "$s/cache.tsv" "$fee" 2>"$s/$lane.rss";else "$b/learn" "$lane" "$out/masks.tsv" "$s/input.tsv" "$s/$lane.tsv" 2>"$s/$lane.rss";fi
   end=$(date +%s%N);printf '%s\t%s\t%s\t%s\n' "$seed" "$lane" "$((end-start))" "$(cut -d= -f2 "$s/$lane.rss")" >> "$out/timing.tsv"
 done
 perl "$d/evaluate.pl" "$seed" "$s/input.tsv" "$s/key.tsv" "$s/A.tsv" "$s/B.tsv" "$s/C.tsv" >> "$out/metrics.tsv"
 # First seed checked under UBSan and independently admitted once per unique
 # semantic law. Do not claim 32 duplicate admissions as unique knowledge.
 if [ "$seed" = 1 ];then
  for lane in A B C;do
   if [ "$lane" = C ];then "$b/learn-ubsan" "$lane" "$out/masks.tsv" "$s/input.tsv" "$s/$lane.checked" "$s/cache.tsv" "$fee" 2>"$s/$lane.checked.rss";else "$b/learn-ubsan" "$lane" "$out/masks.tsv" "$s/input.tsv" "$s/$lane.checked" 2>"$s/$lane.checked.rss";fi
   cmp "$s/$lane.tsv" "$s/$lane.checked"
  done
  admit "$out/unique" "$s/key.tsv" "$s/B.tsv" 2444
 fi
 (cd "$s";sha256sum input.tsv key.tsv A.tsv B.tsv C.tsv cache.tsv restored/active.tsv restored/graph.json restored/controller.json restored/lineage.json restored/fresh.tsv) > "$s/canonical.sha256"
 printf '%s\t%s\n' "$seed" "$(hash "$s/canonical.sha256")" >> "$out/seed-hashes.tsv"
done
perl "$d/aggregate.pl" "$out/metrics.tsv" > "$out/aggregate.tsv"
(cd "$out";sha256sum masks.tsv cost-policy.tsv prior/input.tsv prior/key.tsv prior/results.tsv prior/cache.tsv prior/admission/admitted/positive.bin prior/admission/admitted/qualified.tsv prior/active.tsv prior/provenance.json metrics.tsv aggregate.tsv seed-hashes.tsv unique/admitted/positive.bin unique/admitted/qualified.tsv > canonical.sha256)
cat "$out/aggregate.tsv"
