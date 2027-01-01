#!/bin/sh
set -eu
[ "$#" = 1 ] || { echo "usage: $0 QUALIFIED_OUTPUT_DIR" >&2; exit 2; }
out=$(CDPATH= cd -- "$1" && pwd)
test ! -e "$out/samples.tsv"
test -x "$out/shadow-scale"
tab=$(printf '\t')
printf 'lane\tmode\tticks\tencoded_bits\tns\n' > "$out/samples.tsv"
tail -n +2 "$out/records.tsv" | while IFS="$tab" read -r lane family ticks bits p residue bc rc seq eq status; do
  case "$lane" in LOCAL|PREFIX) ;; *) continue ;; esac
  modes='binary reduced'
  if [ "$status" = PASS ]; then modes="$modes sequential"; fi
  for mode in $modes; do
    # A separate warm-up process is discarded. Each sample is a new process
    # but its monotonic interval excludes process startup and period search.
    "$out/shadow-scale" bench "$lane" "$mode" "$ticks" >/dev/null
    for rep in 1 2 3 4 5 6 7; do
      "$out/shadow-scale" bench "$lane" "$mode" "$ticks" >> "$out/samples.tsv"
    done
  done
done
printf 'lane\tmode\tticks\tencoded_bits\tsamples\tmedian_ns\tp95_ns\n' > "$out/benchmark.tsv"
tail -n +2 "$out/samples.tsv" | LC_ALL=C sort -t "$tab" -k1,1 -k2,2 -k3,3 -k5,5n | awk -F '\t' '
function emit(){ if(k!=""){if(n!=7)exit 1; print k "\t" n "\t" arr[4] "\t" arr[7]}}
{newk=$1 "\t" $2 "\t" $3 "\t" $4;if(newk!=k){emit();k=newk;n=0}arr[++n]=$5}
END{emit()}' >> "$out/benchmark.tsv"
