#!/bin/sh
set -eu
[ "$#" -eq 2 ] || { echo "usage: pinned.sh BENCH_OUTPUT CPU" >&2;exit 2; }
cd "$1"; cpu=$2
: "${DEX_ROOT:?}" "${DEX:?}" "${DEX_CACHE_SEED:?}" "${JAVA_HOME:?}"
export dex_datadir="$DEX_ROOT" LC_ALL=C.UTF-8 DEX_ALLOW_CONTRACTIONS=0
mkdir pinned
for run in 1 2 3; do
  case $run in 1) order="fortran dex jvm";;2) order="dex jvm fortran";;3) order="jvm fortran dex";;esac
  for backend in $order; do
    modes="direct folded"; [ "$run" != 2 ] || modes="folded direct"
    for mode in $modes; do
      tag="pinned/$run-$backend-$mode"
      case "$backend" in
        fortran) taskset -c "$cpu" ./measure "$tag.process" ./fortran-bench t04.input "$tag.out" "$mode" > "$tag.timing";;
        jvm) taskset -c "$cpu" ./measure "$tag.process" "$JAVA_HOME/bin/java" JvmBench t04.input "$tag.out" "$mode" > "$tag.timing";;
        dex)
          folded=False;[ "$mode" = direct ] || folded=True
          cp dex-template.dx "$tag.dx"
          printf 'unsafe_io \\. bench(4096, %s, "t04.input", "%s.out")\n' "$folded" "$tag" >> "$tag.dx"
          export XDG_CACHE_HOME="$PWD/$tag-cache";mkdir "$XDG_CACHE_HOME";cp -R "$DEX_CACHE_SEED/dex" "$XDG_CACHE_HOME/"
          taskset -c "$cpu" ./measure "$tag.process" timeout 120 "$DEX" --backend llvm --lib-path "$DEX_ROOT/lib" --prelude "$DEX_ROOT/lib/prelude.dx" script "$tag.dx" > "$tag.log" 2>&1
          sed -n 's/^> \[\([0-9, ]*\)\]$/\1/p' "$tag.log" |tr ',' '\n' |awk '{print NR "\t" $1}' > "$tag.timing";;
      esac
      cmp train/t04.expected "$tag.out"
      test "$(wc -l < "$tag.timing")" -eq 5
      awk -F '\t' -v OFS='\t' -v r="$run" -v b="$backend" -v m="$mode" '{if($1!=NR||$2<=0)exit 1;print r,b,m,$1,$2}' "$tag.timing" >> pinned/timings.tsv
      printf '%s\t%s\t%s\t%s\n' "$run" "$backend" "$mode" "$(cat "$tag.process")" >> pinned/process.tsv"
    done
  done
done
test "$(wc -l < pinned/timings.tsv)" -eq 90
sort -t "$(printf '\t')" -k2,2 -k3,3 -k5,5n pinned/timings.tsv |awk -F '\t' -v OFS='\t' '{k=$2 FS $3;n[k]++;if(n[k]==8)m[k]=$5;if(n[k]==15)print $2,$3,m[k],$5}' > pinned/medians.tsv
cat pinned/medians.tsv
