#!/bin/sh
set -eu
[ "$#" -eq 1 ] || exit 2
split=$1
export LC_ALL=C.UTF-8 DEX_ALLOW_CONTRACTIONS=0
: "${DEX_ROOT:?}" "${DEX:?}" "${DEX_CACHE_SEED:?}" "${JAVA_HOME:?}"
export dex_datadir="$DEX_ROOT"
J="$JAVA_HOME"
mkdir "$split"
while read -r id lane n form; do
 [ "$lane" = "$split" ] || continue
 # Create independent canonical output, from unchanged original program.
 while IFS= read -r bits && IFS= read -r seed; do
    printf '%s\n%s\n' "$bits" "$seed" | ../replay/temporal-O3
 done < "$id.input" > "$split/$id.reference"
 test "$(wc -l < "$split/$id.reference")" -eq 8
 for k in 0 1 2 3 4 5; do cat "$split/$id.reference"; done > "$split/$id.expected"
 # Interleave direct and folded; separate cold process wall & RSS.
 for backend in fortran jvm dex; do
   for mode in direct folded; do
     tag="$split/$id-$backend-$mode"
     case "$backend" in
       fortran) ./measure "$tag.process" ./fortran-bench "$id.input" "$tag.out" "$mode" > "$tag.timing";;
       jvm) ./measure "$tag.process" "$J/bin/java" JvmBench "$id.input" "$tag.out" "$mode" > "$tag.timing";;
       dex)
         folded=False; [ "$mode" = direct ] || folded=True
         cp dex-template.dx "$tag.dx"
         printf 'unsafe_io \\. bench(%s, %s, "%s.input", "%s.out")\n' "$n" "$folded" "$id" "$tag" >> "$tag.dx"
         export XDG_CACHE_HOME="$PWD/$tag-cache"
         mkdir "$XDG_CACHE_HOME";cp -R "$DEX_CACHE_SEED/dex" "$XDG_CACHE_HOME/"
         ./measure "$tag.process" timeout 120 "$DEX" --backend llvm --lib-path "$DEX_ROOT/lib" --prelude "$DEX_ROOT/lib/prelude.dx" script "$tag.dx" > "$tag.log" 2>&1
         if grep -Ei 'parse error|type error|compiler error|name error|not in scope|^error|INVALID_INPUT|SHORT_WRITE|TIMER_OR_FLUSH_FAILURE|CLOCK_ABI_ERROR' "$tag.log" | grep '^>'; then exit 1; fi
         sed -n 's/^> \[\([0-9, ]*\)\]$/\1/p' "$tag.log" | tr ',' '\n' | awk '{print NR "\t" $1}' > "$tag.timing";;
     esac
     cmp "$split/$id.expected" "$tag.out"
     test "$(wc -l < "$tag.timing")" -eq 5
     awk -F '\t' -v OFS='\t' -v id="$id" -v b="$backend" -v m="$mode" '{if($1!=NR||$2<=0)exit 1;print id,b,m,$1,$2}' "$tag.timing" >> "$split/timings.tsv"
     printf '%s\t%s\t%s\t%s\n' "$id" "$backend" "$mode" "$(cat "$tag.process")" >> "$split/process.tsv"
   done
 done
done < workloads.tsv
sort -t "$(printf '\t')" -k1,1 -k2,2 -k3,3 -k5,5n "$split/timings.tsv" | awk -F '\t' -v OFS='\t' '{key=$1 FS $2 FS $3;c[key]++;if(c[key]==3)m[key]=$5;if(c[key]==5)print $1,$2,$3,m[key],$5}' > "$split/medians.tsv"
cat "$split/medians.tsv"
