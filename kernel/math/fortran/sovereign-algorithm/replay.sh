#!/bin/sh
# Native qualification; no original source mutation or runtime activation.
set -eu
umask 077
export LC_ALL=C
[ "$#" -eq 1 ] || { echo "usage: replay.sh NEW_OUTPUT" >&2;exit 2; }
mkdir "$1";out=$(realpath "$1");mkdir "$out/build"
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd);cd "$root"
d=kernel/math/fortran/sovereign-algorithm
r=runtime/orchestrator/training/objective-selection/retry
a=archive/upstream/sovereign-algorithm-engine
orig="$a/original/kernels/fortran";b="$out/build"
fc=${FC:-gfortran};cc=${CC:-cc}
tab=$(printf '\t');count=0
while IFS="$tab" read -r blob path;do
 test "$(git hash-object "$a/original/$path")" = "$blob"
 count=$((count+1))
done < "$a/source-lock.tsv"
test "$count" = 6
printf 'source_blobs=%s\n' "$count" >"$out/qualification.tsv"
for file in "$orig"/*.f90;do
 n=$(basename "$file" .f90);rc=0
 (cd "$b";"$fc" -std=f2008 -Wall -Wextra -fcheck=all -fsyntax-only "$root/$file") > "$out/original-$n.log" 2>&1 || rc=$?
 test "$rc" -ne 0;printf '%s\t%s\n' "$n" "$rc" >> "$out/original-exits.tsv"
done
sed '/^program test_kernel/,$d' "$orig/modexp_dynamic_odd.f90" > "$b/modexp-original.f90"
sed '/^program test_modinv/,$d' "$orig/modinv.f90" > "$b/modinv-original.f90"
(cd "$b";"$fc" -std=f2008 -fcheck=all modexp-original.f90 "$root/$d/test-original-exp.f90" -o original-exp)
"$b/original-exp" normal | awk '{print $1}' > "$out/original-demo.tsv"
grep -Fx 25 "$out/original-demo.tsv"
rc=0;"$b/original-exp" wide > "$out/original-wide.log" 2>&1 || rc=$?
test "$rc" -ne 0;grep -q "above upper bound of 31" "$out/original-wide.log"
printf 'wide_window_exit=%s\n' "$rc" >> "$out/original-demo.tsv"
(cd "$b";"$fc" -fcheck=all modinv-original.f90 "$root/$d/test-original-inv.f90" -o original-inv)
timeout 5s "$b/original-inv" > "$out/original-even-inv.tsv"
grep -Fx 4 "$out/original-even-inv.tsv"
perl "$d/arithmetic-fixtures.pl" "$out/arithmetic.in" "$out/arithmetic.expected"
for build in opt checked;do
 flags='-O2'
 [ "$build" = opt ] || flags='-O1 -fcheck=all -fsanitize=undefined -fno-sanitize-recover=all'
 (cd "$b";"$fc" $flags -std=f2008 -Wall -Wextra -Werror "$root/$d/Arithmetic.f90" "$root/$d/arithmetic-driver.f90" -o "$build-arithmetic")
 "$b/$build-arithmetic" < "$out/arithmetic.in" > "$out/arithmetic.$build"
 cmp "$out/arithmetic.expected" "$out/arithmetic.$build"
 (cd "$b";"$fc" $flags -std=f2008 -Wall -Wextra -Werror "$root/$r/Retry.f90" "$root/$r/retry-driver.f90" -o "$build-retry")
 "$b/$build-retry" > "$out/retry.$build" 2> "$out/retry-controls.$build"
 grep -Fx 'invalid_controls=8' "$out/retry-controls.$build"
done
"$cc" -std=c99 -O2 -Wall -Wextra -Werror -fsanitize=undefined -fno-sanitize-recover=all "$r/retry-reference.c" -lm -o "$b/retry-ref"
"$b/retry-ref" > "$out/retry.c"
for build in opt checked;do
 awk -f "$r/compare.awk" "$out/retry.c" "$out/retry.$build" > "$out/retry-qualification.$build"
done
# Optimized and bounds-checked numeric streams are checked independently
# using the same tolerance contract, not bitwise equality across languages.
(cd "$b";"$fc" -O2 -std=f2008 -Wall -Wextra -Werror -fcheck=all -fsanitize=undefined -fno-sanitize-recover=all "$root/$d/Arithmetic.f90" "$root/$d/window-bench.f90" -o window)
"$b/window" prepare "$out/windows.tsv"
(cd "$out";sha256sum windows.tsv > windows.sha256;sha256sum -c windows.sha256)
"$b/window" run "$out/windows.tsv" > "$out/window-results.tsv" 2> "$out/window-metrics.tsv"
perl -MMath::BigInt -ane 'my($i,$j,$ex,$w,$r)=@F;my $g=53*$i-1000;my $m=Math::BigInt->new("9223372036854775807")->bsub(2*$i);my $x=Math::BigInt->new($g)->bmodpow($ex,$m);die "wrong modular power" unless "$x" eq "$r";END{die "count" unless $.==2048;print "independent_bigint_window_rows=$.\n"}' "$out/window-results.tsv" > "$out/window-qualification.tsv"
# Corrupted odd table must fail closed even without trusting external digest.
awk 'NR==1{$NF=$NF==0?1:0}1' "$out/windows.tsv" > "$out/windows-bad.tsv"
if "$b/window" run "$out/windows-bad.tsv" > "$b/bad.log" 2>&1;then exit 1;fi
printf 'arithmetic_rows=%s\nretry_steps=512\nretry_components=512000\nretry_controls=8\nwindow_rows=2048\nrestored_tables=32\ncorrupt_table_rejected=1\n' "$(wc -l < "$out/arithmetic.opt")" >> "$out/qualification.tsv"
test "$(wc -l < "$out/arithmetic.opt")" = 8203
(cd "$out";sha256sum qualification.tsv original-exits.tsv original-demo.tsv original-even-inv.tsv arithmetic.in arithmetic.expected arithmetic.opt arithmetic.checked retry.opt retry.checked retry.c retry-controls.opt retry-controls.checked retry-qualification.opt retry-qualification.checked windows.tsv windows.sha256 window-results.tsv window-metrics.tsv window-qualification.tsv > canonical.sha256)
cat "$out/qualification.tsv";cat "$out/window-metrics.tsv"
