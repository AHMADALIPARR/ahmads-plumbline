#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" = 1 ] || exit 2
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd); cd "$root"
d=runtime/orchestrator/training/sia001/temporal
a=runtime/orchestrator/training/sta001/rule90
b=runtime/orchestrator/training/sta002/rule90
m=runtime/orchestrator/memory
mkdir "$1"; out=$(realpath "$1")
(cd "$m"; sha256sum -c source.sha256)
"${GHC:-ghc}" -O2 -Wall -Werror -hide-all-packages -package base -i"$m" -i"$a" -i"$b" -outputdir "$out/ghc" -main-is TemporalInformation -o "$out/check" "$d/TemporalInformation.hs" "$a/Temporal90.hs" "$b/Scaling90.hs"
"$out/check" > "$out/temporal-information.tsv"
"$out/check" > "$out/fresh.tsv"
cmp "$out/temporal-information.tsv" "$out/fresh.tsv"
awk -F'\t' 'NR>1{n++; all+=$3; if($2<=16) bounded+=$3; if($2==0)zero++;else if($8>0)loss++}END{if(n!=72||zero!=9||loss!=63)exit 1;printf "UNIFORM_ENSEMBLES\t%d\nDIRECT_POLYNOMIAL_STATES\t%d\nBOUNDED_SEQUENTIAL_STATES\t%d\nIDENTITY_CASES\t%d\nINFORMATION_LOSS_CASES\t%d\n",n,all,bounded,zero,loss}' "$out/temporal-information.tsv" > "$out/qualification.tsv"
cat "$out/qualification.tsv"
