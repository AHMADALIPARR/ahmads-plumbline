#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
tab=$(printf '\t')
count=0
while IFS="$tab" read -r mode sha bytes path; do
  [ "$mode" = mode ] && continue
  test "$(git hash-object "$root/original/$path")" = "$sha"
  test "$(wc -c < "$root/original/$path" | tr -d ' ')" = "$bytes"
  count=$((count+1))
done < "$root/source-lock.tsv"
test "$count" = 59
printf 'verified=%s\n' "$count"
