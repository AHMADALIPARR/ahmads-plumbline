#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
[ "$#" = 2 ] || { echo 'usage: run.sh REQUEST_LINES NEW_OUTPUT_DIR' >&2; exit 2; }
input=$(realpath "$1");mkdir "$2";out=$(realpath "$2")
test "$(wc -c < "$input")" -le 2097152; test "$(wc -l < "$input")" -le 4096
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd); cd "$root"
d=kernel/calculus/vanishing
sbcl=${SBCL:-sbcl}
sha256sum -c kernel/symbolic/source.sha256 >/dev/null
sha256sum -c kernel/calculus/source.sha256 >/dev/null
"$sbcl" --noinform --script "$d/translate.lisp" "$input" "$out/commands.sexp" "$out/plan.tsv"
: > "$out/empty.sexp"
"$sbcl" --noinform --script kernel/symbolic/kernel.lisp save "$out/empty.sexp" "$out/world.core" > "$out/save.log" 2>&1
"$sbcl" --noinform --core "$out/world.core" "$out/commands.sexp" > "$out/native.tsv"
"$sbcl" --noinform --core "$out/world.core" "$out/commands.sexp" > "$out/fresh.tsv"
cmp "$out/native.tsv" "$out/fresh.tsv"
awk -F '\t' -v OFS='\t' 'FILENAME==ARGV[1]{result[FNR]=$NF;count++;next}
$2=="REJECTED"{print $1,"REJECTED","UNADMITTED";next}
{r=result[++at];if(r=="value equal")s=($2=="CERT"?"CONDITIONAL_IDENTITY":"IDENTICALLY_ZERO");
 else if(r=="value different")s=($2=="CERT"?"INVALID_CERTIFICATE":"NOT_IDENTICALLY_ZERO");
 else if(r=="limit"||r=="reject")s="ABSTAIN";else exit 1;print $1,s,"UNADMITTED"}
END{if(at!=count)exit 1}' "$out/native.tsv" "$out/plan.tsv" > "$out/results.tsv"
cat "$out/results.tsv"
