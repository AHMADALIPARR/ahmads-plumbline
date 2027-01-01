#!/bin/sh
set -eu
# All outputs are independently computed; this emits inputs only.
for a in -3/2 -1/1 0/1 2/3 5/2; do for b in -3/2 -1/1 0/1 2/3 5/2; do
for c in -3/2 -1/1 0/1 2/3 5/2; do for d in -3/2 -1/1 0/1 2/3 5/2; do
 printf 'PAIR\t%s\t%s\t%s\t%s\n' "$a" "$b" "$c" "$d"
done;done;done;done
for n in $(seq -64 64) -1024 -512 -128 128 512 1024 4096 8192 16384 65536; do printf 'POWER\t%s\n' "$n";done
# Polynomial coefficients in Q(phi) and three evaluation points.
# D is the formal external variable derivative, phi held constant.
for a in -3/2 0/1 5/2; do for b in -1/1 0/1 2/3; do for c in -3/2 2/3; do
 for x in -2/1 0/1 3/2; do
   printf 'DIFF\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$a" "$b" "$c" "$b" "$c" "$a" "$x"
 done
done;done;done
