#!/bin/sh
set -eu
./observe train/timings.tsv features.tsv > train-labels-hs.tsv
cmp train-labels.tsv train-labels-hs.tsv
mkdir fitness-admission
dig=$(sha256sum train/timings.tsv|cut -d' ' -f1);f=fitness-admission
printf 'AWK_OBS\t%s\nHASKELL_OBS\t%s\n' "$dig" "$dig" > "$f/sources.tsv"
for b in AWK_OBS HASKELL_OBS; do
 file=train-labels.tsv; [ "$b" != HASKELL_OBS ] || file=train-labels-hs.tsv
 awk -F '\t' -v OFS='\t' -v b="$b" -v d="$dig" 'BEGIN{a["fortran-direct"]=0;a["fortran-folded"]=1;a["jvm-direct"]=2;a["jvm-folded"]=3;a["dex-direct"]=4;a["dex-folded"]=5}{if(!($3 in a))exit 1;print "SYMBOLIC_TRANSFER",1,"INT","BACKEND_FITNESS_OBSERVATION",$1,a[$3],"EXACT",0,$1 "-v1",b,d}' "$file" > "$f/$b.tsv"
done
printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(sha256sum "$f/sources.tsv"|cut -d' ' -f1)" "$(sha256sum "$f/HASKELL_OBS.tsv"|cut -d' ' -f1)" > "$f/policy.tsv"
anchor=$(sha256sum "$f/policy.tsv"|cut -d' ' -f1)
./admit --tensor-admit "$f/policy.tsv" "$anchor" "$f/sources.tsv" "$f/HASKELL_OBS.tsv" "$f/AWK_OBS.tsv" "$f/admitted" > "$f/admit.log"
./admit --tensor-check "$f/policy.tsv" "$anchor" "$f/sources.tsv" "$f/HASKELL_OBS.tsv" "$f/admitted/positive.bin" "$f/admitted/counterexamples.bin" > "$f/readback.log"
awk -F '\t' -v OFS='\t' 'BEGIN{m[0]="fortran-direct";m[1]="fortran-folded";m[2]="jvm-direct";m[3]="jvm-folded";m[4]="dex-direct";m[5]="dex-folded"} NR==FNR{feature[$1]=$3;next}{if(!($6 in m)||!($5 in feature))exit 1;print $5,feature[$5],m[$6]}' features.tsv "$f/admitted/qualified.tsv" |sort > "$f/admitted-labels.tsv"
cmp train-labels.tsv "$f/admitted-labels.tsv"
