#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
cd "$root"
test "$#" -eq 2 || { echo 'usage: check.sh VERIFIED_T1_SHARD NEW_OUTPUT' >&2; exit 2; }
case "$1" in /*) shard=$1;; *) shard="$PWD/$1";; esac
case "$2" in /*) out=$2;; *) out="$PWD/$2";; esac
test ! -e "$out" || { echo 'output exists' >&2; exit 2; }
umask 077
mkdir "$out"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
here=runtime/orchestrator/training/t2
mem=runtime/orchestrator/memory
go_path=compiler/pueir/kernel/go
evidence="$root/evidence/training/t1"
ghc_bin=${GHC:-ghc}; sbcl_bin=${SBCL:-sbcl}; go_bin=${OMEGA_GO:-go}
# Validate the actual T1 shard against Git-recorded independent identities,
# not merely a self-supplied manifest. Core identity is checked separately.
(cd "$shard" && sha256sum -c "$evidence/replay.sha256")
core_sha=$(awk -F '\t' '$1=="SBCL_CORE_SHA256"{print $2}' "$evidence/qualification.tsv")
test -n "$core_sha"
printf '%s  %s\n' "$core_sha" "$shard/learned.core" | sha256sum -c -
(cd "$mem" && sha256sum -c source.sha256)
"$ghc_bin" -O2 -Wall -Werror -hide-all-packages -package base -i"$mem" -outputdir "$work" -o "$work/transfer" "$here/Transfer.hs"
"${CC:-cc}" -std=c99 -O2 -Wall -Wextra -Werror -pedantic runtime/orchestrator/frontend/benchmark/measure.c -o "$work/measure"
(
 cd "$go_path"; export GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off
 "$go_bin" test -count=1 ./...
 "$go_bin" vet ./...
 "$go_bin" build -buildvcs=false -o "$work/go-admit" .
)
anchor=$(sha256sum "$shard/policy.tsv"|cut -d' ' -f1)
"$work/go-admit" --training-check "$shard/policy.tsv" "$anchor" "$shard/sources.sha256" "$shard/train-reference.tsv" "$shard/mixed/positive.bin" "$shard/mixed/counterexamples.bin"
"$work/go-admit" --training-export "$shard/policy.tsv" "$anchor" "$shard/sources.sha256" "$shard/train-reference.tsv" "$shard/mixed/positive.bin" "$shard/mixed/counterexamples.bin" > "$out/admitted.tsv"
cmp "$shard/admitted.tsv" "$out/admitted.tsv"
awk -F '\t' 'NR==FNR{ids[$1]=$2;next}
$8=="REFERENCE_EQUAL"&&$4!="00000000"{if(!($5 in ids))exit 1;printf "%s\t%s\t%s\n",ids[$5],$4,$6}' "$shard/context-map.tsv" "$out/admitted.tsv" > "$work/blind-unsorted.tsv"
sort "$work/blind-unsorted.tsv" > "$out/blind-checkpoint.tsv"
cmp "$shard/full.tsv" "$out/blind-checkpoint.tsv"
# Restore and evaluate the actual saved image without loading engine sources.
"$sbcl_bin" --core "$shard/learned.core" --noinform --non-interactive --eval '(episodic-memory-engine::t1-restored)' > "$out/restored-t1.tsv"
cmp "$shard/checkpoint-post.tsv" "$out/restored-t1.tsv"
sh "$here/plan.sh" "$out" "$shard/context-map.tsv"
sha256sum "$mem/EpisodicMemoryEngine.hs" "$mem/episodic-memory-engine.lisp" "$here/Transfer.hs" "$here/transfer.lisp" "$here/plan.sh" "$here/check.sh" "$go_path/training.go" "$go_path/verify.go" runtime/orchestrator/frontend/benchmark/measure.c evidence/training/t1/replay.sha256 evidence/training/t1/qualification.tsv > "$out/sources.sha256"
(cd "$out" && sha256sum long.tsv stress.tsv pairs.tsv local.tsv cycles.tsv pair-map.tsv local-map.tsv blind-checkpoint.tsv) >> "$out/sources.sha256"
printf 'lane\tbackend\tphase\telapsed_ns\tpeak_rss_kib\n' > "$out/process-timings.tsv"
measure() {
 lane=$1;backend=$2;phase=$3;file=$4;shift 4
 "$work/measure" "$work/timing.tsv" "$@" > "$file"
 printf '%s\t%s\t%s\t%s\n' "$lane" "$backend" "$phase" "$(cat "$work/timing.tsv")" >> "$out/process-timings.tsv"
}
# All learner outputs occur before the runner constructs any numeric plan,
# and before any expected transition or composed table is evaluated.
for lane in long stress pairs local cycles; do
 measure "$lane" haskell predict "$out/$lane-predict-hs.tsv" "$work/transfer" predict "$out/blind-checkpoint.tsv" "$out/$lane.tsv"
 measure "$lane" sbcl-restored predict "$out/$lane-predict-cl.tsv" "$sbcl_bin" --core "$shard/learned.core" --noinform --non-interactive --load "$here/transfer.lisp" --end-toplevel-options predict "$out/$lane.tsv"
 cmp "$out/$lane-predict-hs.tsv" "$out/$lane-predict-cl.tsv"
done
printf 'lane\tcases\tsteps\tcells\n' > "$out/lane-counts.tsv"
for lane in long stress pairs local cycles; do
 awk -F '\t' 'NR==FNR{r[$2]=$1;next}
 {n=split($4,a,",");s="";for(i=1;i<=n;i++){if(!(a[i] in r))exit 1;s=s (i==1?"":",") r[a[i]]}printf "%s\t%s\t%s\t%s\n",$1,$2,$3,s}' "$shard/context-map.tsv" "$out/$lane.tsv" > "$out/$lane-numeric.tsv"
 measure "$lane" haskell reference "$out/$lane-reference-hs.tsv" "$work/transfer" reference "$out/$lane-numeric.tsv"
 measure "$lane" sbcl reference "$out/$lane-reference-cl.tsv" "$sbcl_bin" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/transfer.lisp" --end-toplevel-options reference "$out/$lane-numeric.tsv"
 cmp "$out/$lane-reference-hs.tsv" "$out/$lane-reference-cl.tsv"
 cmp "$out/$lane-predict-hs.tsv" "$out/$lane-reference-hs.tsv"
 # No width-eight state is admitted to this transfer plan.
 awk -F '\t' -v lane="$lane" 'NR==FNR{if(length($2)==8||$3<1)exit 1;cases++;steps+=$3;cells+=length($2)*$3;next}
 {if(length($3)!=length($4)||length($3)==8||$3!~/^[01]+$/||$4!~/^[01]+$/)exit 1;n++;m+=length($4)}
 END{if(n!=steps||m!=cells||cases==0)exit 1;printf "%s\t%d\t%d\t%d\n",lane,cases,n,m}' "$out/$lane.tsv" "$out/$lane-predict-hs.tsv" >> "$out/lane-counts.tsv"
done
# Compare all ordered pair outcomes and both identity orders; equality on
# this one seed is not a proof of global commutation.
awk -F '\t' '
FILENAME==ARGV[1]{if($1==204)identity=$2;next}
FILENAME==ARGV[2]{first[$1]=$2;second[$1]=$3;pair[$2 SUBSEP $3]=$1;next}
$2==0{start[$1]=$3;once[$1]=$4;next}
$2==1{final[$1]=$4;next}
END{
 if(identity=="")exit 1
 for(k in first){ordered++;a=first[k];b=second[k];reverse=pair[b SUBSEP a];
 if(!(k in final)||!(reverse in final))exit 1;
 if(a<b){unordered++;if(final[k]!=final[reverse])different++}
 if(a==identity||b==identity){idchecks++;if(final[k]!=final[reverse])exit 1;
 if(a==identity&&once[k]!=start[k])exit 1;if(b==identity&&once[k]!=final[k])exit 1}
 }
 if(ordered!=65536||unordered!=32640||idchecks!=511||different==0)exit 1
 printf "ORDERED_PAIR_CASES\t65536\nUNORDERED_DISTINCT_RULE_PAIRS\t%d\nORDER_DIFFERENCE_WITNESSES\t%d\nSAME_ON_TEST_SEED_ONLY\t%d\nIDENTITY_ORDER_CONTROLS\t%d/511\n",unordered,different,unordered-different,idchecks
}' "$shard/context-map.tsv" "$out/pair-map.tsv" "$out/pairs-predict-hs.tsv" > "$out/composition-counts.tsv"
# Preserve a concrete order counterexample in the private shard.
awk -F '\t' '
FILENAME==ARGV[1]{if($1==30)a=$2;if($1==90)b=$2;next}
FILENAME==ARGV[2]{if($2==a&&$3==b)ab=$1;if($2==b&&$3==a)ba=$1;next}
$1==ab&&$2==0{seed=$3}
$1==ab&&$2==1{f=$4}
$1==ba&&$2==1{g=$4}
END{if(seed==""||f==""||g==""||f==g)exit 1;printf "30_then_90\t%s\t%s\n90_then_30\t%s\t%s\n",seed,f,seed,g}' "$shard/context-map.tsv" "$out/pair-map.tsv" "$out/pairs-predict-hs.tsv" > "$out/order-witness.tsv"
# Derive radius-two neighborhood tables by projection of the already
# learned pair operators. Compare each of 100 selected pairs' entire
# unseen width-23 ring against the radius-two table (no new learner).
awk -F '\t' '
FILENAME==ARGV[1]{key[$1]=$2 SUBSEP $3 SUBSEP $4;families[$2 SUBSEP $3]=1;next}
FILENAME==ARGV[2]&&$2==1{if(!($1 in key)||key[$1] in table)exit 1;table[key[$1]]=substr($4,3,1);localbits++;next}
FILENAME==ARGV[2]{next}
FILENAME==ARGV[3]{pair[$1]=$2 SUBSEP $3;next}
$2==0{if(pair[$1] in families)orig[$1]=$3;next}
$2==1&&($1 in orig){
 s=orig[$1];n=length(s);pred="";
 for(i=0;i<n;i++){pattern="";for(d=-2;d<=2;d++)pattern=pattern substr(s,((i+d+n)%n)+1,1);
  k=pair[$1] SUBSEP pattern;if(!(k in table))exit 1;pred=pred table[k]}
 if(pred!=$4)exit 1;comparisons++;cells+=n
}
END{if(localbits!=3200||comparisons!=100||cells!=2300)exit 1;printf "RADIUS2_LOCAL_BITS\t%d/3200\nRADIUS2_RING_CASES\t%d/100\nRADIUS2_RING_CELLS\t%d/2300\n",localbits,comparisons,cells}
' "$out/local-map.tsv" "$out/local-predict-hs.tsv" "$out/pair-map.tsv" "$out/pairs-predict-hs.tsv" >> "$out/composition-counts.tsv"
{
 printf 'T1_ARCHIVE_CANONICAL_FILES\t41/41\nT1_ADMISSION_READBACK\t768/768\nT1_NEGATIVE_READBACK\t256/256\nT1_RESTORED_CONTEXT_RECORDS\t512/512\nT1_BLIND_OBSERVATIONS\t512\nTRAIN_HOLDOUT_WIDTH_OVERLAP\t0\n'
 awk -F '\t' 'NR>1{printf "%s_CASES\t%s\n%s_STEPS\t%s\n%s_CELLS\t%s\n",toupper($1),$2,toupper($1),$3,toupper($1),$4;n+=$3;c+=$4;k+=$2}
 END{if(n!=189824||c!=7170944)exit 1;printf "MATCHING_CASES\t%d\nMATCHING_STEPS\t%d/%d\nMATCHING_CELLS\t%d/%d\n",k,n,n,c,c}' "$out/lane-counts.tsv"
 cat "$out/composition-counts.tsv"
 printf 'GHC\t%s\nSBCL\t%s\nGO\t%s\n' "$("$ghc_bin" --numeric-version)" "$("$sbcl_bin" --version)" "$("$go_bin" version)"
 printf 'PRIVATE_ESTATE_IMPORTED\t0\nPRODUCTION_AUTHORITY\tNONE\n'
} > "$out/qualification.tsv"
cat "$out/qualification.tsv"
{
 printf 'baseline_revision\t';git rev-parse HEAD
 printf 'cpu\t';grep -m1 'model name' /proc/cpuinfo|cut -d: -f2-|sed 's/^ *//'
 printf 'affinity\t';grep '^Cpus_allowed_list:' /proc/self/status|cut -f2
 printf 'kernel\t';uname -srm
 printf 'ghc\t';"$ghc_bin" --numeric-version
 printf 'sbcl\t';"$sbcl_bin" --version
 printf 'clock\tmonotonic whole-process wall time; peak RSS from wait4\n'
 printf 'T1_CORE_SHA256\t%s\n' "$core_sha"
} > "$out/platform.tsv"
