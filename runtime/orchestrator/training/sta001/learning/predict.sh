#!/bin/sh
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 3 ] || { echo "usage: predict.sh T1_CORE T4B_COMPLETE_FIXTURE NEW_OUTPUT" >&2; exit 2; }
core=$(realpath "$1"); prior=$(realpath "$2"); mkdir "$3"; out=$(realpath "$3")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd); cd "$root"
d=runtime/orchestrator/training/sta001/learning
sbcl=${SBCL:-sbcl}; ghc=${GHC:-ghc}
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cp "$d/tasks.tsv" "$out/tasks.tsv"
"$sbcl" --core "$core" --script "$d/restore.lisp" predict "$prior" "$out/tasks.tsv" "$out/fixture.tsv" "$out/ledger.tsv" "$out/spec.tsv" "$out/t1-before.tsv"
cat "$prior" "$out/fixture.tsv" > "$out/complete.tsv"
"$ghc" -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$tmp" -o "$tmp/ref" kernel/inhibition/Reference.hs >/dev/null
"$tmp/ref" "$out/complete.tsv" "$out/hs.tsv" "$out/hs-events.txt" "$out/hs-spec.tsv"
cmp "$out/ledger.tsv" "$out/hs.tsv"
cmp "$out/spec.tsv" "$out/hs-spec.tsv"
# Fresh cohort has the same hypothesis rules, without the learned premises.
sed '/^SEED/d' "$out/fixture.tsv" > "$out/fresh.tsv"
"$sbcl" --script kernel/inhibition/measure.lisp "$out/fresh.tsv" "$out/fresh-ledger.tsv" "$out/fresh-events.txt" "$out/fresh-spec.tsv" >/dev/null
"$tmp/ref" "$out/fresh.tsv" "$out/fresh-hs.tsv" "$out/fresh-hs-events.txt" "$out/fresh-hs-spec.tsv"
cmp "$out/fresh-ledger.tsv" "$out/fresh-hs.tsv"
cmp "$out/fresh-spec.tsv" "$out/fresh-hs-spec.tsv"
for cohort in fresh pretrained; do
 case "$cohort" in fresh) spec="$out/fresh-spec.tsv";; pretrained) spec="$out/spec.tsv";; esac
 awk -F '\t' -v OFS='\t' -v c="$cohort" 'NR==FNR{if($1=="STA_PREDICT"&&$2=="HYPOTHESIS_ONLY")h[$3]=1;next}{print c,$1,(h["PRED_" $1 "_T"]?"HYPOTHESIS_TRUE":"ABSTAIN")}' "$spec" "$out/tasks.tsv"
done > "$out/predictions.tsv"
(cd "$out"; sha256sum tasks.tsv fixture.tsv complete.tsv predictions.tsv t1-before.tsv > frozen.sha256)
cat "$out/predictions.tsv"
