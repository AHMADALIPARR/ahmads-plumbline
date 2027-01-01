#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
# Bounded audited entrypoints; no runtime installation, no live self-modification.
set -eu
[ "$#" = 2 ] || { echo 'usage: check.sh ORIGINAL_REPOSITORY NEW_OUTPUT_DIR' >&2; exit 2; }
here=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
original=$(CDPATH='' cd -- "$1" && pwd)
out=$(realpath -m "$2")
mkdir "$out"
(cd "$original" && sha256sum -c "$here/original.sha256") >"$out/original-check.log"
v="$original/vanish-lisp"
sbcl=${SBCL:-sbcl}
: "${LEAN_HOME:?existing Lean toolchain required}"
"$sbcl" --version >"$out/sbcl-version.log"
"$LEAN_HOME/bin/lean" --version >"$out/lean-version.log"
"${CC:-cc}" --version >"$out/cc-version.log"
# Self-rewriting demo executed only on disposable copies, never the originals,
# never exposed as an interactive symbolic evaluator.
printf 'copy\trun\texit\tsha256\n' >"$out/sbcl.tsv"
for tag in root nested; do
 case "$tag" in root) source="$original/vanishing_calculator.lisp";; nested) source="$v/vanishing-calculator/vanishing_calculator.lisp";; esac
 mkdir "$out/$tag"
 cp "$source" "$out/$tag/calculator.lisp"
 for run in 1 2 3 4; do
  rc=0
  "$sbcl" --script "$out/$tag/calculator.lisp" >"$out/$tag/run-$run.log" 2>"$out/$tag/run-$run.err" || rc=$?
  h=$(sha256sum "$out/$tag/calculator.lisp"|cut -d' ' -f1)
  printf '%s\t%s\t%s\t%s\n' "$tag" "$run" "$rc" "$h" >>"$out/sbcl.tsv"
  test "$rc" = 0
  test ! -s "$out/$tag/run-$run.err"
  if [ $((run%2)) = 0 ]; then
   cmp "$source" "$out/$tag/calculator.lisp"
   grep -Fx 'Engine restored. Run again to calculate.' "$out/$tag/run-$run.log" >/dev/null
  else
   grep -Fx 'Fibonacci(10): [0, 1, 1, 2, 3, 5, 8, 13, 21, 34]' "$out/$tag/run-$run.log" >/dev/null
   grep -Fx 'Primes(30): [2, 3, 5, 7, 11, 13, 17, 19, 23, 29]' "$out/$tag/run-$run.log" >/dev/null
   grep -Fx 'Factorial(5): 120' "$out/$tag/run-$run.log" >/dev/null
   grep -Fx ';;;; STATE: HIDDEN' "$out/$tag/calculator.lisp" >/dev/null
  fi
 done
done
# Compatibility lane: preserve pinned version file, invoke supplied native
# Lean explicitly, report actual version and proof-test exits separately.
mkdir "$out/lean-copy"
cp -R "$v/lean" "$v/lakefile.toml" "$v/lean-toolchain" "$v/tests" "$out/lean-copy/"
(
 cd "$out/lean-copy"
 export PATH="$LEAN_HOME/bin:$PATH"
 "$LEAN_HOME/bin/lake" build >"$out/lean-build.log" 2>&1
 "$LEAN_HOME/bin/lake" env lean tests/certificates/CertificateTests.lean >"$out/lean-CertificateTests.log" 2>&1
 "$LEAN_HOME/bin/lake" env lean tests/lean-cross-check.lean >"$out/lean-lean-cross-check.log" 2>&1
 "$LEAN_HOME/bin/lake" env lean tests/axioms.lean >"$out/lean-axioms.log" 2>&1
 "$LEAN_HOME/bin/lake" env lean "$here/CertificateControls.lean" >"$out/lean-certificate-controls.log" 2>&1
)
# Only accepted axioms from the original audit and separate controls.
test "$(wc -l <"$out/lean-axioms.log")" = 13
test "$(wc -l <"$out/lean-certificate-controls.log")" = 4
# Parse the exact bracketed axiom list rather than rely on unsupported lookahead.
awk '/depends on axioms:/{sub(/^.*\[/,"");sub(/\]$/,"");gsub(/ /,"");n=split($0,a,",");for(i=1;i<=n;i++)if(a[i]!="propext"&&a[i]!="Quot.sound"&&a[i]!="Classical.choice")exit 1}' "$out/lean-axioms.log" "$out/lean-certificate-controls.log"
printf 'lake-build\t0\ncertificate-test\t0\nlean-cross-check\t0\naxioms-audit\t0\ncertificate-controls\t0\n' >"$out/lean.tsv"
# Original native C source only, same compile flags as original run_pipeline.
cc=${CC:-cc}
flags='-std=gnu11 -O2 -Wall -Wextra -Werror'
bin="$out/c"; cert="$out/cert"
mkdir "$bin" "$cert"
"$cc" $flags -I "$v/math" -o "$bin/test-poly" "$v/math/test_poly.c" "$v/math/poly.c"
"$bin/test-poly" >"$bin/poly.log"
test "$(grep -c '^PASS ' "$bin/poly.log")" = 13; grep -Fx 'POLY TEST PASS' "$bin/poly.log" >/dev/null
"$cc" $flags -o "$bin/ampl-check" "$v/ampl/check.c"
"$bin/ampl-check" >"$bin/ampl.log"
grep -F 'max violation over S = 0' "$bin/ampl.log" >/dev/null
"$cc" $flags -o "$bin/vanishing-calculator" "$v/vanishing-calculator/vanishing_calculator.c"
"$bin/vanishing-calculator" >"$bin/calculator.log"
grep -Fx '34 21 13 8 5 3 2 1 1 0 ' "$bin/calculator.log" >/dev/null
for stage in writer/vanish-elf loader/vanish-load linker/vanish-link; do
 "$cc" $flags -I "$v/elf/abi" -o "$bin/${stage##*/}" "$v/elf/$stage.c" "$v/elf/abi/elfio.c" "$v/elf/abi/sha256.c" "$v/elf/abi/verify.c"
done
"$cc" $flags -I "$v/elf/abi" -I "$v/math" -o "$bin/vanish-vm" "$v/vm/vanish-vm.c" "$v/math/poly.c" "$v/elf/abi/elfio.c" "$v/elf/abi/sha256.c" "$v/elf/abi/verify.c"
# Recover exact archived XML bytes, no claim fresh XSLT or Racket execution.
printf 'example\twriter_exit\tloader_exit\tvm_exit\tresidual\n' >"$out/elf.tsv"
: >"$out/archived-programs.txt"
for ex in ex1 ex2 ex3 ex4; do
 c="$v/certificates/$ex.cert.xml"
 sed -n 's/.*<target>\(.*\)<\/target>.*/\1/p' "$c" | tr -d '\n' >"$cert/$ex.ast.xml"
 sed -n 's/.*<program>\(.*\)<\/program>.*/<program>\1<\/program>/p' "$c" | tr -d '\n' >"$cert/$ex.prog.xml"
 asth=$(sha256sum "$cert/$ex.ast.xml"|cut -d' ' -f1)
 progh=$(sha256sum "$cert/$ex.prog.xml"|cut -d' ' -f1)
 grep -F "<hash section=\".vanish.ast\" algorithm=\"sha256\">$asth" "$c" >/dev/null
 grep -F "<hash section=\".vanish.text\" algorithm=\"sha256\">$progh" "$c" >/dev/null
 grep -oE '<instruction opcode="[^"]+"(/>|>[^<]*</instruction>)' "$cert/$ex.prog.xml" | sed -E 's/<instruction opcode="([^"]+)"\/>/\1/;s/<instruction opcode="([^"]+)">([^<]*)<\/instruction>/\1 \2/' >>"$out/archived-programs.txt"
 "$bin/vanish-elf" -o "$cert/$ex.elf" "$cert/$ex.prog.xml" "$cert/$ex.ast.xml" "$c" >"$cert/$ex.writer.log" 2>&1
 "$bin/vanish-load" "$cert/$ex.elf" --dump >"$cert/$ex.loader.log" 2>&1
 rc=0; "$bin/vanish-vm" "$cert/$ex.elf" >"$cert/$ex.vm.log" 2>&1 || rc=$?
 residual=$(grep 'ASSERT_ZERO' "$cert/$ex.vm.log"|sed 's/^.*ASSERT_ZERO //')
 case "$ex" in ex1|ex4) test "$rc" = 0; test "$residual" = 'OK: top is 0';;
 ex2) test "$rc" = 1; test "$residual" = 'FAIL: residual x^4 - 1';;
 ex3) test "$rc" = 1; test "$residual" = 'FAIL: residual x - y';; esac
 printf '%s\t0\t0\t%s\t%s\n' "$ex" "$rc" "$residual" >>"$out/elf.tsv"
done
cmp "$out/archived-programs.txt" "$out/lean-lean-cross-check.log"
"$bin/vanish-link" -o "$cert/linked.elf" "$cert/ex1.elf" "$cert/ex4.elf" >"$cert/linked-writer.log" 2>&1
"$bin/vanish-load" "$cert/linked.elf" >"$cert/linked-loader.log" 2>&1
"$bin/vanish-vm" "$cert/linked.elf" >"$cert/linked-vm.log" 2>&1
# Actual one-byte AST tamper; hash failure must occur.
cp "$cert/ex1.elf" "$cert/tampered.elf"
offset=$(LC_ALL=C grep -aobF "$(cat "$cert/ex1.ast.xml")" "$cert/ex1.elf"|head -1|cut -d: -f1)
test -n "$offset"
printf '?'|dd of="$cert/tampered.elf" bs=1 seek="$offset" conv=notrunc status=none
rc=0; "$bin/vanish-load" "$cert/tampered.elf" >"$cert/tampered-loader.log" 2>&1 || rc=$?
test "$rc" = 1; grep -Fx 'vanish-load: hash mismatch for .vanish.ast' "$cert/tampered-loader.log" >/dev/null
# Non-proof witness with nonzero remainder, re-sealed deliberately to
# demonstrate that the binary integrity check is not math verification.
sed 's/<remainder>0<\/remainder>/<remainder>1<\/remainder>/' "$v/certificates/ex1.cert.xml" >"$cert/invalid-witness.xml"
"$bin/vanish-elf" -o "$cert/invalid-witness.elf" "$cert/ex1.prog.xml" "$cert/ex1.ast.xml" "$cert/invalid-witness.xml" >"$cert/invalid-witness-writer.log"
"$bin/vanish-load" "$cert/invalid-witness.elf" >"$cert/invalid-witness-loader.log"
"$bin/vanish-vm" "$cert/invalid-witness.elf" >"$cert/invalid-witness-vm.log"
grep -F 'VERIFY_PROOF OK: digests match .vanish.hash' "$cert/invalid-witness-vm.log" >/dev/null
printf 'tamper-loader-exit\t1\nresealed-invalid-witness-loader-exit\t0\nresealed-invalid-witness-vm-exit\t0\n' >"$out/elf-controls.tsv"
# Deliberate out-of-domain overflow diagnostics, not plain-kernel rejection.
"$cc" $flags -fsanitize=undefined -fno-sanitize-recover=undefined -I "$v/math" "$here/poly-controls.c" "$v/math/poly.c" -o "$bin/poly-controls"
"$bin/poly-controls" >"$bin/poly-controls.tsv"
printf 'fixture\tinstrumented_exit\n' >"$out/overflow.tsv"
for test in overflow-add overflow-mul overflow-neg; do
 rc=0; "$bin/poly-controls" "$test" >"$bin/$test.log" 2>&1 || rc=$?
 test "$rc" = 1; grep -F 'runtime error:' "$bin/$test.log" >/dev/null
 printf '%s\t%s\n' "$test" "$rc" >>"$out/overflow.tsv"
done
(cd "$original" && sha256sum -c "$here/original.sha256") >"$out/original-after.log"
# No path-containing traces or nondeterministic build timing in canonical manifest.
(cd "$out" && sha256sum sbcl.tsv lean.tsv lean-axioms.log lean-certificate-controls.log lean-lean-cross-check.log elf.tsv archived-programs.txt elf-controls.tsv overflow.tsv c/poly.log c/ampl.log c/calculator.log c/poly-controls.tsv cert/*.ast.xml cert/*.prog.xml cert/ex?.elf cert/linked.elf cert/invalid-witness.elf) >"$out/replay.sha256"
