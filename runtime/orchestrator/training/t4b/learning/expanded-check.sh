#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 3 ] || { echo "usage: expanded-check.sh VERIFIED_T3.tsv VERIFIED_T1.core NEW_OUTPUT" >&2; exit 2; }
t3=$(realpath "$1"); t1=$(realpath "$2")
mkdir "$3"; out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd)
cd "$root"
d=runtime/orchestrator/training/t4b/learning
go=${OMEGA_GO:-go}
: "${DEX:?pinned Dex executable required}" "${DEX_ROOT:?pinned Dex source required}" "${DEX_UPSTREAM_MANIFEST:?pinned upstream manifest required}" "${DEX_SHA256:?pinned executable SHA256 required}"
[ "$DEX_SHA256" = a00c6e98ee5d5cecf8a87f7b3dea1c17cc562d96d47982879ddf123fde6002ab ]
pin() { printf "%s  %s\n" "$1" "$2" | sha256sum -c -; }
pin "$DEX_SHA256" "$DEX"
pin 2aad34b8f9989a9a70822b533b955fa687ede099cf85783a7583bd8d9796822d "$DEX_ROOT/src/lib/dexrt.bc"
pin 47e8f20f36bf91cb5e6add36178d9e9080b7e8d8a216b6da6b43fa73051f72fd "$DEX_UPSTREAM_MANIFEST"
(cd "$DEX_ROOT" && sha256sum -c "$DEX_UPSTREAM_MANIFEST") > "$out/upstream-readback.log"
test "$(wc -l < "$out/upstream-readback.log")" -eq 260
work=$(mktemp -d);trap 'rm -rf "$work"' EXIT
export GOCACHE=${GOCACHE:-$work/go-cache}
mkdir -p "$GOCACHE"
"${CC:-cc}" -O2 -Wall -Wextra -Werror runtime/orchestrator/frontend/benchmark/measure.c -o "$work/measure"
run() {
 stage=$1;shift
 "$work/measure" "$out/$stage-time.tsv" "$@" > "$out/$stage.log" 2>&1 || { tail -60 "$out/$stage.log" >&2; exit 1; }
}
run predict sh "$d/predict.sh" "$t3" "$t1" "$out/prediction" "$d/expanded-tasks.tsv"
(cd "$out/prediction" && sha256sum -c frozen.sha256)
# Isolate native compiler cache writes when independent lanes execute.
for lane in apl circuits; do
 mkdir "$out/cache-$lane"
 if [ -n "${DEX_CACHE_SEED:-}" ]; then cp -a "$DEX_CACHE_SEED/." "$out/cache-$lane/"; fi
done
run apl env XDG_CACHE_HOME="$out/cache-apl" sh "$d/../arrays/check.sh" "$out/apl"
run circuits env XDG_CACHE_HOME="$out/cache-circuits" sh "$d/../circuits/check.sh" "$out/circuits"
run evaluate sh "$d/expanded-evaluate.sh" "$out/prediction" "$out/apl" "$out/circuits" "$out/evaluation"
(
 cd compiler/pueir/kernel/go
 export GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off
 "$go" build -buildvcs=false -o "$work/admit" .
)
e="$out/evaluation"
sha256sum -c "$e/qa5-sources.sha256" > "$out/qa5-source-readback.log"
awk '$2!="APL_CANDIDATE" && $2!="APL_REFERENCE" && $2!="CIRCUIT_LAWS" {print}' "$e/reference-sources.sha256" | sha256sum -c - > "$out/reference-source-readback.log"
for pair in "APL_CANDIDATE:$out/apl/candidate.tsv" "APL_REFERENCE:$out/apl/reference.tsv" "CIRCUIT_LAWS:$out/circuits/laws.tsv"; do
 name=${pair%%:*}; path=${pair#*:}
 digest=$(awk -v name="$name" '$2==name{print $1}' "$e/reference-sources.sha256")
 pin "$digest" "$path"
done
printf "SBCL_QA5\t%s\nHASKELL_EXACT\t%s\n" "$(sha256sum "$e/qa5-sources.sha256" | cut -d" " -f1)" "$(sha256sum "$e/reference-sources.sha256" | cut -d" " -f1)" > "$work/expected-sources.tsv"
cmp "$work/expected-sources.tsv" "$e/sources.tsv"
printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(sha256sum "$e/sources.tsv" | cut -d' ' -f1)" "$(sha256sum "$e/reference.tsv" | cut -d' ' -f1)" > "$e/policy.tsv"
anchor=$(sha256sum "$e/policy.tsv" | cut -d' ' -f1)
run go-admit "$work/admit" --tensor-admit "$e/policy.tsv" "$anchor" "$e/sources.tsv" "$e/reference.tsv" "$e/candidates.tsv" "$out/admitted"
run go-readback "$work/admit" --tensor-check "$e/policy.tsv" "$anchor" "$e/sources.tsv" "$e/reference.tsv" "$out/admitted/positive.bin" "$out/admitted/counterexamples.bin"
awk -F '\t' '
$2=="RESONANCE_PHYSICAL_PREDICTION"{if($3!="ABSTAIN")exit 1;n++}
END{if(n!=2)exit 1}' "$out/prediction/predictions.tsv"
awk -F '\t' '$1=="RESONANCE_PHYSICAL_PREDICTION"{if($3!="UNESTABLISHED")exit 1;n++}END{if(n!=1)exit 1}' "$e/exact-results.tsv"
for f in "$e/candidates.tsv" "$out/admitted/qualified.tsv" "$out/admitted/mismatches.tsv"; do
 if grep -Fq RESONANCE_PHYSICAL_PREDICTION "$f"; then exit 1; fi
done
run continue sh "$d/continue.sh" "$out/prediction" "$out/admitted/qualified.tsv" "$out/continued"
run post-admit sh "$d/persist-admitted.sh" "$t1" "$out/continued" "$out/post-admit"
run all-verified sh "$d/persist-all-verified.sh" "$t1" "$out/prediction" "$out/admitted/qualified.tsv" "$out/continued" "$out/all-observed"
{
 cat "$e/evaluation-counts.tsv"
 cat "$out/admitted/admission.tsv"
 cat "$out/continued/qualification.tsv"
 cat "$out/post-admit/qualification.tsv"
 sed 's/^/ALL_VERIFIED_/' "$out/all-observed/qualification.tsv"
 printf 'PHYSICAL_MAPPING\tUNESTABLISHED\n'
} > "$out/qualification.tsv"
cat "$out/qualification.tsv"
