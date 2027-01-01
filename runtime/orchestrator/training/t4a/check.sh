#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH= cd -- "$here/../../../.." && pwd)
mem="$root/runtime/orchestrator/memory"
shard=$(CDPATH= cd -- "${1:?T3 archive directory required}" && pwd)
mkdir -p "${2:?output directory required}"
out=$(CDPATH= cd -- "$2" && pwd)
test "$shard" != "$out"
export LC_ALL=C
(cd "$shard" && sha256sum -c "$root/evidence/training/t3/replay.sha256") > "$out/t3-readback.log"
(cd "$root" && grep '  runtime/orchestrator/memory/.*[.]\(hs\|lisp\)$' evidence/training/t3/sources.sha256 | sha256sum -c -) > "$out/original-source-readback.log"
test "$(wc -l < "$out/original-source-readback.log")" -eq 2
cmp "$shard/pred-cl.tsv" "$shard/pred-hs.tsv"
cmp "$shard/ref-cl.tsv" "$shard/ref-hs.tsv"
cmp "$shard/pred-cl.tsv" "$shard/ref-cl.tsv"
cmp "$shard/learned/base.tsv" "$shard/reference/base.tsv"
cmp "$shard/learned/compositions.tsv" "$shard/reference/compositions.tsv"
awk -f "$here/reduce.awk" "$shard/learned/base.tsv" "$shard/learned/compositions.tsv" > "$out/reduction.tsv"
mkdir -p "$out/build" "$out/period-build"
"${GHC:-ghc}" -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$out/build" -o "$out/reference" "$here/Reference.hs"
"$out/reference" "$shard/reference/base.tsv" "$shard/reference/compositions.tsv" > "$out/reference.tsv"
"${SBCL:-sbcl}" --noinform --script "$here/reference.lisp" "$shard/reference/base.tsv" "$shard/reference/compositions.tsv" > "$out/reference-cl.tsv"
cmp "$out/reduction.tsv" "$out/reference.tsv"
cmp "$out/reduction.tsv" "$out/reference-cl.tsv"
"${GHC:-ghc}" -O2 -Wall -Werror -hide-all-packages -package base -i"$mem" -outputdir "$out/period-build" -o "$out/periodicity" "$here/Periodicity.hs"
"$out/periodicity" "$out/reduction.tsv" > "$out/periodicity-hs.tsv"
"${SBCL:-sbcl}" --noinform --non-interactive --load "$mem/episodic-memory-engine.lisp" --load "$here/periodicity.lisp" --end-toplevel-options "$out/reduction.tsv" > "$out/periodicity-cl.tsv"
cmp "$out/periodicity-hs.tsv" "$out/periodicity-cl.tsv"
# Both composition orders are noncommuting for rules 30 and 90.
# Identity and involution witnesses must reduce even at narrow widths.
awk -F '\t' '($1==30&&$2==90){a="b"$6; x=$3==2&&$4==30&&$5==90}
 ($1==90&&$2==30){b="b"$6;y=$3==2&&$4==90&&$5==30}
 ($1==51&&$2==51){z=$3==0}
 ($1==204&&$2==90){q=$3==1&&$4==90}
 END{exit !(x&&y&&z&&q&&a!=b)}' "$out/reduction.tsv"
# Truncated and duplicate catalog controls reject independently.
sed '$d' "$shard/learned/compositions.tsv" > "$out/invalid.tsv"
if awk -f "$here/reduce.awk" "$shard/learned/base.tsv" "$out/invalid.tsv" > /dev/null 2>&1; then exit 1; fi
if "$out/reference" "$shard/reference/base.tsv" "$out/invalid.tsv" > /dev/null 2>&1; then exit 1; fi
if "${SBCL:-sbcl}" --noinform --script "$here/reference.lisp" "$shard/reference/base.tsv" "$out/invalid.tsv" > /dev/null 2>&1; then exit 1; fi
sed '2c\0	0	00000000000000000000000000000000' "$shard/learned/compositions.tsv" > "$out/invalid.tsv"
if awk -f "$here/reduce.awk" "$shard/learned/base.tsv" "$out/invalid.tsv" > /dev/null 2>&1; then exit 1; fi
if "$out/reference" "$shard/reference/base.tsv" "$out/invalid.tsv" > /dev/null 2>&1; then exit 1; fi
if "${SBCL:-sbcl}" --noinform --script "$here/reference.lisp" "$shard/reference/base.tsv" "$out/invalid.tsv" > /dev/null 2>&1; then exit 1; fi
rm "$out/invalid.tsv"
awk -F '\t' 'BEGIN{OFS="\t"; n=0}
 {if(NF!=6||$1!=int(n/256)||$2!=n%256||$3!~/^[012]$/)exit 1;n++;counts[$3]++;classes["b"$6]++}
 END{if(n!=65536)exit 1;for(k in classes)c++;print "ORDERED_INPUTS",n;print "EXACT_MINIMALITY_PARITY",n"/"n;print "NATIVE_REDUCTION_PATHS","3/3";print "IDENTITY_REDUCTIONS",counts[0];print "UNARY_REDUCTIONS",counts[1];print "BINARY_CANONICAL",counts[2];print "SEMANTIC_CLASSES",c;print "INPUT_OPERATORS",n*2;print "REDUCED_OPERATORS",counts[1]+2*counts[2];print "T3_CANONICAL_READBACK","414/414";print "ORIGINAL_SOURCE_READBACK","2/2";print "ORDER_PRESERVING_CONTROLS","4/4";print "INVALID_CATALOG_REJECTIONS","6/6"}' "$out/reduction.tsv" > "$out/qualification.tsv"
awk -F '\t' 'BEGIN{OFS="\t"} $1=="O"{o++;if($5==0){rec++;if($6==1)fixed++};if($5>mu)mu=$5;if($6>period)period=$6}
 $1=="R"{r++}
 END{if(o!=15872||r!=63240)exit 1;print "FINITE_RING_ORBIT_PARITY",o"/"o;print "FINITE_RING_REDUCTION_PARITY",r"/"r;print "RECURRENT_INITIAL_STATES",rec;print "FIXED_INITIAL_STATES",fixed;print "LONGEST_TRANSIENT",mu;print "LONGEST_PERIOD",period}' "$out/periodicity-hs.tsv" >> "$out/qualification.tsv"
(cd "$out" && sha256sum reduction.tsv reference.tsv reference-cl.tsv periodicity-hs.tsv periodicity-cl.tsv qualification.tsv > canonical.sha256)
cat "$out/qualification.tsv"
