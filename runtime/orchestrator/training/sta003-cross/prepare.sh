#!/bin/sh
set -eu
[ "$#" -eq 1 ] || exit 2
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
d="$root/runtime/orchestrator/training/sta003-cross"
mkdir "$1"; out=$(realpath "$1")
: "${FC:=gfortran}" "${JAVA_HOME:?}" "${CLOJURE_CP:?}" "${DEX_ROOT:?}" "${DEX:?}" "${DEX_CACHE_SEED:?}" "${DEX_UPSTREAM_MANIFEST:?}"
# FC may be wrapped to find a restored Debian compiler's libraries.
(cd "$d/original";sha256sum -c source.sha256)
(cd "$root/runtime/orchestrator/memory";sha256sum -c source.sha256)
printf '%s  %s\n' a00c6e98ee5d5cecf8a87f7b3dea1c17cc562d96d47982879ddf123fde6002ab "$DEX" 2aad34b8f9989a9a70822b533b955fa687ede099cf85783a7583bd8d9796822d "$DEX_ROOT/src/lib/dexrt.bc" 47e8f20f36bf91cb5e6add36178d9e9080b7e8d8a216b6da6b43fa73051f72fd "$DEX_UPSTREAM_MANIFEST" 6c7bc1f95ee5d1616f8fd17512c571a9ef32480f134862f91d130d180d077f9d "$DEX_CACHE_SEED/dex/dex.cache" | sha256sum -c -
(cd "$DEX_ROOT";sha256sum -c "$DEX_UPSTREAM_MANIFEST") > "$out/dex-source.log"
mkdir "$out/replay" "$out/bench"
cp "$d/original/"*.f90 "$d/original/"*.java "$d/original/"*.clj "$d/ExportCorpus.java" "$d/clojure-replay.clj" "$out/replay/"
cp "$d/"*.hs "$d/fortran-bench.f90" "$d/FoldCheck.f90" "$d/FoldExpected.java" "$d/JvmBench.java" "$d/backend-fit.lisp" "$d/workloads.tsv" "$d/run-split.sh" "$d/fitness-admit.sh" "$out/bench/"
cp "$d/original/TemporalOracle.java" "$out/bench/"
cd "$out/replay"
"$FC" -std=f2018 -Wall -Wextra -Werror -fcheck=all -O0 temporal.f90 -o temporal-O0
"$FC" -std=f2018 -Wall -Wextra -Werror -O3 temporal.f90 -o temporal-O3
"$JAVA_HOME/bin/javac" TemporalOracle.java Replay.java ExportCorpus.java
PATH="$JAVA_HOME/bin:$PATH" "$JAVA_HOME/bin/java" Replay > replay.log
"$JAVA_HOME/bin/java" ExportCorpus > export.log
"$JAVA_HOME/bin/java" -cp "$CLOJURE_CP" clojure.main clojure-replay.clj > clojure-replay.log
cd "$out/bench"
cat "$d/fortran-head.inc" > fortran-module.f90
awk '/^  p=\.false\./{take=1} take && /write\(\*,/ {exit} take {print}' "$d/original/temporal.f90" | sed '$d' >> fortran-module.f90
cat "$d/fortran-tail.inc" >> fortran-module.f90
"$FC" -std=f2018 -Wall -Wextra -Werror -O3 fortran-module.f90 fortran-bench.f90 -o fortran-bench
"$FC" -std=f2018 -Wall -Wextra -Werror -fcheck=all -O0 fortran-module.f90 FoldCheck.f90 -o foldcheck
"$JAVA_HOME/bin/javac" TemporalOracle.java JvmBench.java FoldExpected.java
awk -F '\t' '{print $1;print $2}' ../replay/corpus.tsv | ./foldcheck > fold-results.tsv
"$JAVA_HOME/bin/java" FoldExpected ../replay/corpus.tsv > fold-expected.tsv
cmp fold-results.tsv fold-expected.tsv
test "$(wc -l < fold-results.tsv)" -eq 72
# Generate the previously qualified Dex adapter. Only initial state parameter changes.
sed '/^bitList 30/,$d' "$root/compiler/pueir/native/dex/CAReconcile.dx" | sed 's/Fin 11/Fin 1021/g;s/`rem` 11/`rem` 1021/g;s/+ 10)/+ 1020)/g' > native-template.dx
sed 's/Fin 11/Fin 1021/g;s/`rem` 11/`rem` 1021/g;s/+ 10\*d/+ 1020*d/g' "$root/runtime/orchestrator/training/sta002/rule90/dex-direct.dx" >> native-template.dx
cat "$root/runtime/orchestrator/training/sta003/mersenne.dx" >> native-template.dx
sed 's/def directTicks(bits: (Fin n)=>Bool)/def directTicksSeed(seed: (Fin 1021)=>Bool, bits: (Fin n)=>Bool)/;s/fold((initUser(), 1), bits/fold((seed, 1), bits/;s/def compressedTicks(bits: (Fin n)=>Bool)/def compressedTicksSeed(seed: (Fin 1021)=>Bool, bits: (Fin n)=>Bool)/;s/directTicks(reduceMersenne(bits))/directTicksSeed(seed, reduceMersenne(bits))/' native-template.dx > dex-template.dx
printf '\n' >> dex-template.dx
cat "$d/dex-io.dx" >> dex-template.dx
awk '{id=$1;n=$3;form=$4;path=id ".input";for(rep=0;rep<8;rep++){for(i=0;i<n;i++)printf "%d",(form=="dense"||form=="sparse"&&i==0||form=="stripe"&&i%2==0)>path;printf "\n">path;for(i=0;i<1021;i++)printf "%d",((i*i+13*i+rep*i+rep)%11<5)>path;printf "\n">path}}' workloads.tsv
awk '{n=$3;f=$4;w=(f=="dense"?n:f=="sparse"?1:int((n+1)/2));ks="1 3 5 8 16 51 128 170 256 512 1024 2048 4096";m=split(ks,a," ");s="";for(i=1;i<=m;i++)s=s (n>=a[i]?1:0);s=s (n<=5?1:0) (w==0?1:0) (w==1?1:0) (4*w>=n?1:0) (2*w>=n?1:0) (4*w>=3*n?1:0) (w==n?1:0);print $1 "\t" $2 "\t" s}' workloads.tsv > features.tsv
awk -F '\t' '$2=="holdout"{print $1 "\t" $3}' features.tsv > holdout-features.tsv
"${CC:-cc}" -O2 -Wall -Wextra -Werror "$root/runtime/orchestrator/frontend/benchmark/measure.c" -o measure
mem="$root/runtime/orchestrator/memory"
"${GHC:-ghc}" -O2 -Wall -Werror -hide-all-packages -package base -i"$mem" -outputdir ghc -o backend-fit BackendFit.hs
"${GHC:-ghc}" -O2 -Wall -Werror -hide-all-packages -package base -outputdir obs-ghc -o observe Observe.hs
(cd "$root/compiler/pueir/kernel/go"; GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off GOCACHE="$out/go-cache" "${OMEGA_GO:-go}" build -buildvcs=false -o "$out/bench/admit" .)
