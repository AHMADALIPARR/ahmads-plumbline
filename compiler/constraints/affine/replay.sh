#!/bin/sh
set -eu
cd "$(dirname "$0")"
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT HUP INT TERM
perl -MMath::BigRat -e 'print "perl=$^V Math::BigRat=$Math::BigRat::VERSION\n"'
"${CC:-cc}" -std=c99 -Wall -Wextra -Werror -fsanitize=undefined -fno-sanitize-recover=all oracle.c -o "$out/oracle"
"$out/oracle" > "$out/reference"
perl replay.pl > "$out/native"
cmp "$out/reference" "$out/native"
test "$(wc -l < "$out/native")" = 11664
printf 'affine_pair_comparisons=11664\nedge_cases=6\nnegative_controls=7\n'
sha256sum "$out/native" | cut -d' ' -f1
