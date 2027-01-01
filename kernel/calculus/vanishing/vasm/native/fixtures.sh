#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Fixed benign polynomial fixtures, not a general purpose compiler.
set -eu
[ "$#" = 2 ] || exit 2
original=$1; out=$2
mkdir "$out/images"
: >"$out/requests.sexp"
printf 'image\texpression\treference_expression\treference_scope\n' >"$out/fixture-map.tsv"
register() {
 printf '%s\t%s\t%s\t%s\n' "$id" "$1" "$2" "$3" >>"$out/fixture-map.tsv"
 printf '%s\n' "$2" >>"$out/requests.sexp"
}
for ex in ex1 ex2 ex3 ex4; do
 id=$ex
 c="$original/certificates/$ex.cert.xml"
 sed -n 's/.*<target>\(.*\)<\/target>.*/\1/p' "$c" | tr -d '\n' >"$out/images/$id.ast.xml"
 sed -n 's/.*<program>\(.*\)<\/program>.*/<program>\1<\/program>/p' "$c" | tr -d '\n' >"$out/images/$id.prog.xml"
 cp "$c" "$out/images/$id.cert.xml"
 case $id in
 ex1) register '(vanish (- x x))' '(vanish (- x x))' 'univariate degree<=32';;
 ex2) register '(vanish (- (pow x 4) 1))' '(vanish (- (pow x 4) 1))' 'unconditional; archived conditional witness separate';;
 ex3) register '(vanish (- x y))' '(vanish (- 1 0))' 'nonzero witness x=1,y=0';;
 ex4) register '(vanish (* x 0))' '(vanish (* x 0))' 'univariate degree<=32';;
 esac
done
i() { printf '<instruction opcode="PUSH_INT">%s</instruction>' "$1"; }
x() { printf '<instruction opcode="PUSH_SYMBOL">%s</instruction>' "${1:-x}"; }
op() { printf '<instruction opcode="%s"/>' "$1"; }
tail_ops() { op NORMALIZE; op ASSERT_ZERO; op VERIFY_PROOF; op HALT; printf '</program>'; }
seal_input() {
 ast_digest=$(sha256sum "$out/images/$id.ast.xml" | cut -d' ' -f1)
 prog_digest=$(sha256sum "$out/images/$id.prog.xml" | cut -d' ' -f1)
 # Explicit non-authoritative diagnostic metadata, no fabricated proof term.
 printf '<certificate><classification>UNADMITTED_DIAGNOSTIC</classification><hashes><hash section=".vanish.ast" algorithm="sha256">%s</hash><hash section=".vanish.text" algorithm="sha256">%s</hash></hashes></certificate>' "$ast_digest" "$prog_digest" >"$out/images/$id.cert.xml"
}
# fixed shape: (x+a)(x+b) - (x² + (a+b)x + ab + delta)
count=0
for a in -2 -1 1 2; do
 for b in -2 -1 1 2; do
  sum=$((a+b)); prod=$((a*b))
  for delta in 0 1; do
   count=$((count+1)); id=$(printf 'poly%02d' "$count"); last=$((prod+delta))
   lhs="(* (+ x $a) (+ x $b))"; rhs="(+ (+ (pow x 2) (* $sum x)) $last)"
   term="(vanish (- $lhs $rhs))"
   register "$term" "$term" 'univariate degree<=32'
   printf '<vanish><expr><sub><expr><mul><expr><add><expr><symbol>x</symbol></expr><expr><integer>%s</integer></expr></add></expr><expr><add><expr><symbol>x</symbol></expr><expr><integer>%s</integer></expr></add></expr></mul></expr><expr><add><expr><add><expr><pow><expr><symbol>x</symbol></expr><expr><integer>2</integer></expr></pow></expr><expr><mul><expr><integer>%s</integer></expr><expr><symbol>x</symbol></expr></mul></expr></add></expr><expr><integer>%s</integer></expr></add></expr></sub></expr></vanish>' "$a" "$b" "$sum" "$last" >"$out/images/$id.ast.xml"
   { printf '<program>';x;i "$a";op ADD;x;i "$b";op ADD;op MUL;x;i 2;op POW;i "$sum";x;op MUL;op ADD;i "$last";op ADD;op SUB;tail_ops; } >"$out/images/$id.prog.xml"
   seal_input
  done
 done
done
id=dup-square
register '(vanish (- (* x x) (pow x 2)))' '(vanish (- (* x x) (pow x 2)))' 'univariate degree<=32'
printf '<vanish><expr><sub><expr><mul><expr><symbol>x</symbol></expr><expr><symbol>x</symbol></expr></mul></expr><expr><pow><expr><symbol>x</symbol></expr><expr><integer>2</integer></expr></pow></expr></sub></expr></vanish>' >"$out/images/$id.ast.xml"
{ printf '<program>';x;op DUP;op MUL;x;i 2;op POW;op SUB;tail_ops; } >"$out/images/$id.prog.xml"
seal_input
id=yzero
register '(vanish (- y y))' '(vanish (- x x))' 'consistent alpha-renaming y to x'
printf '<vanish><expr><sub><expr><symbol>y</symbol></expr><expr><symbol>y</symbol></expr></sub></expr></vanish>' >"$out/images/$id.ast.xml"
{ printf '<program>';x y;x y;op SUB;tail_ops; } >"$out/images/$id.prog.xml"
seal_input
# Linked module classified only by its two independently verified components.
id=linked
register '(sequence (vanish (- x x)) (vanish (- y y)))' '(vanish (- x x))' 'both ex1 and yzero separately qualified as zero'
# Expected instruction sequence is the original linker's documented behavior.
{ sed 's/<instruction opcode="HALT"\/><\/program>$//' "$out/images/ex1.prog.xml"; sed 's/^<program>//' "$out/images/yzero.prog.xml"; } | tr -d '\n' >"$out/images/linked.prog.xml"
