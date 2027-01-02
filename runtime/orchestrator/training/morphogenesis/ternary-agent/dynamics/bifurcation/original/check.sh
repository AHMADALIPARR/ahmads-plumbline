#!/bin/sh
set -eu
cd "$(dirname "$0")"
D=$(mktemp -d); trap 'rm -rf "$D"' EXIT HUP INT TERM
cc -std=c99 -O2 -Wall -Wextra -Werror -pedantic agent.c -o "$D/c"
gfortran -std=f2008 -O2 -Wall -Wextra -Werror -fcheck=all agent.f90 -o "$D/f"
"$D/c" > "$D/c.tsv"
"$D/f" > "$D/f.tsv"
cmp "$D/c.tsv" "$D/f.tsv"
wc -l < "$D/c.tsv"
sha256sum "$D/c.tsv" | cut -d ' ' -f1
awk '{n[$5]++} END {print "unique",n[1],"ties",n[0]}' "$D/c.tsv"
