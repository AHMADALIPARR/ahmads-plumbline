#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-or-later
set -eu
umask 077
export LC_ALL=C
[ "$#" = 4 ] || { echo 'usage: check.sh ORIGINAL_VANISH_LISP QUALIFIED_VASM_OUTPUT QUALIFIED_SCALE_OUTPUT NEW_OUT' >&2; exit 2; }
here=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
u=$(CDPATH='' cd -- "$1" && pwd)
src=$(CDPATH='' cd -- "$2" && pwd)
scale=$(CDPATH='' cd -- "$3" && pwd)
out=$(realpath -m "$4")
mkdir "$out" "$out/traces" "$out/negative"
(cd "$src"; sha256sum -c replay.sha256) >"$out/source-check.log"
(cd "$scale"; sha256sum -c replay.sha256) >"$out/scale-check.log"
(cd "$u/.."; sha256sum -c ../provenance/source.sha256) >"$out/original-source-check.log"
sh "$here/build.sh" "$u" "$out/build"
"$src/reference" check "$src/requests.sexp" >"$out/pueir.tsv"
cmp "$out/pueir.tsv" "$src/pueir.tsv"
# All paths in this corpus are previously qualified; expected exit comes
# from independent PUEIR result, not the adapter's observations.
awk -F '\t' -v src="$src" 'NR>1 {if($5=="IDENTICALLY_ZERO")c=0;else if($5=="NOT_IDENTICALLY_ZERO")c=1;else exit 1;print $1,src "/images/" $1 ".elf",c}' OFS='\t' "$src/pueir-semantic.tsv" >"$out/manifest.tsv"
for n in 1 2 4 8 16 32 64 128; do printf 'scale%s\t%s/n%s.elf\t0\n' "$n" "$scale" "$n"; done >>"$out/manifest.tsv"
printf 'scale-negative\t%s/nonzero.elf\t1\n' "$scale" >>"$out/manifest.tsv"
printf 'tampered\t%s/tampered.elf\t2\n' "$src" >>"$out/manifest.tsv"
# Generate narrow malformed program controls via original writer; no
# hand-modified opcode or host executable, original AST/proof digest bound.
neg="$out/negative"
printf '<program><instruction opcode="PUSH_INT">1</instruction><instruction opcode="ADD"/><instruction opcode="HALT"/></program>\n' >"$neg/underflow.xml"
printf '<program><instruction opcode="HALT"/></program>\n' >"$neg/empty.xml"
printf '<program><instruction opcode="PUSH_INT">2</instruction><instruction opcode="PUSH_INT">-1</instruction><instruction opcode="POW"/><instruction opcode="HALT"/></program>\n' >"$neg/negative-pow.xml"
printf '<program><instruction opcode="PUSH_INT">0</instruction></program>\n' >"$neg/no-halt.xml"
{ printf '<program>'; i=0;while [ "$i" -lt 1025 ]; do printf '<instruction opcode="PUSH_INT">0</instruction>'; i=$((i+1));done;printf '<instruction opcode="HALT"/></program>\n'; } >"$neg/overflow.xml"
for id in underflow empty negative-pow no-halt overflow; do
 ast_digest=$(sha256sum "$src/images/poly01.ast.xml"|cut -d' ' -f1)
 prog_digest=$(sha256sum "$neg/$id.xml"|cut -d' ' -f1)
 printf '<certificate><classification>UNADMITTED_MALFORMED_CONTROL</classification><hashes><hash section=".vanish.ast" algorithm="sha256">%s</hash><hash section=".vanish.text" algorithm="sha256">%s</hash></hashes></certificate>' "$ast_digest" "$prog_digest" >"$neg/$id.cert.xml"
 "$src/c/vanish-elf" -o "$neg/$id.elf" "$neg/$id.xml" "$src/images/poly01.ast.xml" "$neg/$id.cert.xml" >"$neg/$id.writer.log" 2>&1
 printf '%s\t%s/%s.elf\t1\n' "$id" "$neg" "$id" >>"$out/manifest.tsv"
done
# Each listed image is opened once; validate two differently ordered calls
# on same live handles against original native CLI, including failures.
taskset -c "${CPU:-4}" "$out/build/resident" check "$out/manifest.tsv" "$out/traces" >"$out/resident.tsv"
printf 'case\toriginal_exit\tresident_exit\ttrace_matches\tstderr_matches\n' >"$out/parity.tsv"
while IFS="$(printf '\t')" read -r id path want; do
 rc=0; "$src/c/vanish-vm" "$path" >"$out/traces/$id.original.raw" 2>"$out/traces/$id.original.err" || rc=$?
 if [ "$want" = 2 ]; then
  test "$rc" = 1;grep -F 'hash mismatch' "$out/traces/$id.original.err" >/dev/null
  printf '%s\t%s\tLOAD_REJECTED\tNA\tNA\n' "$id" "$rc" >>"$out/parity.tsv"; continue
 fi
 test "$rc" = "$want"
 sed '1d' "$out/traces/$id.original.raw" >"$out/traces/$id.original.trace"
 cmp "$out/traces/$id.original.trace" "$out/traces/$id.0.trace"
 cmp "$out/traces/$id.0.trace" "$out/traces/$id.1.trace"
 cmp "$out/traces/$id.original.err" "$out/traces/$id.0.err"
 cmp "$out/traces/$id.0.err" "$out/traces/$id.1.err"
 printf '%s\t%s\t%s\tYES\tYES\n' "$id" "$rc" "$want" >>"$out/parity.tsv"
done <"$out/manifest.tsv"
# Compare file-level source identity as well as resident field digests.
(cd "$src"; sha256sum -c replay.sha256) >"$out/source-after.log"
(cd "$scale"; sha256sum -c replay.sha256) >"$out/scale-after.log"
(cd "$u/..";sha256sum -c ../provenance/source.sha256) >"$out/original-source-after.log"
# Measurement: qualified same-image execution; five batches per mode,
# original CLI opens/decodes each launch, same trace formatting to /dev/null.
taskset -c "${CPU:-4}" sh -c 'grep Cpus_allowed_list /proc/self/status;grep "model name" /proc/cpuinfo|head -1' >"$out/cpu.txt"
printf 'modules\tstage\ttrial\trepetitions\telapsed_ns\tpeak_rss_kib\n' >"$out/bench.tsv"
for n in 1 16 64 128; do
 reps=10; [ "$n" != 128 ] || reps=3
 taskset -c "${CPU:-4}" "$src/c/measure" "$out/resident-$n.rss" "$out/build/resident" bench "$scale/n$n.elf" "$reps" >"$out/resident-$n.timing"
 # peak RSS for whole benchmark process, not individual runs.
 rss=$(cut -f2 "$out/resident-$n.rss")
 awk -v n="$n" -v rss="$rss" 'BEGIN{OFS="\t"}{print n,$0,rss}' "$out/resident-$n.timing" >>"$out/bench.tsv"
 for trial in 1 2 3 4 5;do
  taskset -c "${CPU:-4}" "$src/c/measure" "$out/cli-$n.time" "$src/c/vanish-vm" "$scale/n$n.elf" >/dev/null
  printf '%s\tcli\t%s\t1\t%s\n' "$n" "$trial" "$(cat "$out/cli-$n.time")" >>"$out/bench.tsv"
 done
done
(cd "$out"; sha256sum pueir.tsv resident.tsv parity.tsv traces/*.trace traces/*.err) >"$out/replay.sha256"
