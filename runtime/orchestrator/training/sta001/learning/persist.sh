#!/bin/sh
set -eu
export LC_ALL=C
umask 077
[ "$#" -eq 4 ] || { echo "usage: persist.sh T1_CORE FROZEN_PREDICTIONS GO_READBACK NEW_OUTPUT" >&2; exit 2; }
core=$(realpath "$1");pred=$(realpath "$2");qualified=$(realpath "$3");mkdir "$4";out=$(realpath "$4")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../.." && pwd);cd "$root"
d=runtime/orchestrator/training/sta001/learning
(cd "$pred";sha256sum -c frozen.sha256)
awk -F '\t' -v OFS='\t' 'NR==FNR{if($1=="pretrained"&&$3=="HYPOTHESIS_TRUE")wanted[$2]=1;next}$1=="SYMBOLIC_TRANSFER"&&$9=="pretrained-v1"&&($4 in wanted){if(NF!=12||$6!=1||length($12)!=64||$12~/[^0-9a-f]/||seen[$4]++)exit 1;print $4,$6,$12}' "$pred/predictions.tsv" "$qualified" |sort > "$out/admitted.tsv"
test -s "$out/admitted.tsv"
"${SBCL:-sbcl}" --core "$core" --script "$d/restore.lisp" admit "$pred/complete.tsv" /dev/null "$out/admitted.tsv" "$out/admitted.core" "$out/before.tsv" "$out/t1-before.tsv"
"${SBCL:-sbcl}" --core "$out/admitted.core" "$out/after.tsv" "$out/t1-after.tsv" "$out/fresh-queries.tsv"
cmp "$out/before.tsv" "$out/after.tsv"
cmp "$pred/t1-before.tsv" "$out/t1-before.tsv"
cmp "$out/t1-before.tsv" "$out/t1-after.tsv"
awk -F '\t' '{print "FRESH_OBS_" $1 "_T"}' "$out/admitted.tsv"|sort > "$out/expected-queries.tsv"
sort "$out/fresh-queries.tsv" > "$out/sorted-queries.tsv"
cmp "$out/expected-queries.tsv" "$out/sorted-queries.tsv"
printf 'STA_T1_RECORDS\t%s\nSTA_FRESH_QUERIES\t%s\nSTA_RESTORE_STATE_DRIFT\t0\n' "$(wc -l < "$out/t1-after.tsv")" "$(wc -l < "$out/fresh-queries.tsv")"
