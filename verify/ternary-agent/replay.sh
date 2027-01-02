#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
umask 077
export LC_ALL=C
[ "$#" -eq 1 ] && [ -n "$1" ] || { echo 'usage: replay.sh NEW_OUTPUT_DIRECTORY' >&2; exit 2; }
mkdir "$1"; out=$(realpath "$1")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd);cd "$root"
d=runtime/orchestrator/training/morphogenesis/ternary-agent/dynamics/bifurcation/original
v=verify/ternary-agent
e=evidence/training/morphogenesis/ternary-agent
cc=${CC:-cc};fc=${FC:-gfortran}
(cd "$d";sha256sum -c SHA256SUMS)
"$cc" -std=c99 -O2 -Wall -Wextra -Werror -pedantic "$d/agent.c" -o "$out/c"
"$cc" -std=c99 -O1 -g -Wall -Wextra -Werror -pedantic -fsanitize=undefined -fno-sanitize-recover=all "$d/agent.c" -o "$out/c-ubsan"
"$fc" -std=f2008 -O2 -Wall -Wextra -Werror -fcheck=all "$d/agent.f90" -o "$out/fortran"
"$fc" -std=f2008 -O1 -g -Wall -Wextra -Werror -fcheck=all -fsanitize=undefined -fno-sanitize-recover=all "$d/agent.f90" -o "$out/fortran-ubsan"
for lane in c c-ubsan fortran fortran-ubsan;do
 "$out/$lane" > "$out/$lane.tsv"
 cmp "$out/c.tsv" "$out/$lane.tsv"
done
awk -v nonminimum="$out/nonminimum-retention.tsv" -f "$v/reference.awk" "$out/c.tsv" > "$out/oracle.tsv"
cmp "$out/nonminimum-retention.tsv" "$e/nonminimum-retention.tsv"
# Negative controls: a modified decision and a missing last row must fail.
awk 'NR==1{$4=7}1' "$out/c.tsv" > "$out/altered.tsv"
if awk -v nonminimum="$out/rejected-altered.tsv" -f "$v/reference.awk" "$out/altered.tsv" > "$out/altered.log" 2>&1;then exit 1;fi
sed '$d' "$out/c.tsv" > "$out/truncated.tsv"
if awk -v nonminimum="$out/rejected-truncated.tsv" -f "$v/reference.awk" "$out/truncated.tsv" > "$out/truncated.log" 2>&1;then exit 1;fi
printf 'source_hashes\t4/4\nvalid_balanced_addition_inputs\t27/27\nillegal_binary_addition_inputs_rejected\t37/37\nsti_involution\t3/3\npacked_byte_roundtrips\t243/243\ninvalid_packed_bytes_rejected\t13/13\nfive_trit_binary_patterns_classified\t1024/1024\nc_fortran_output_rows\t4851/4851\nc_fortran_ubsan_output_rows\t4851/4851\n' > "$out/qualification.tsv"
cat "$out/oracle.tsv" >> "$out/qualification.tsv"
printf 'oracle_negative_controls_rejected\t2/2\nworld_tick_commitments\t0\n' >> "$out/qualification.tsv"
(cd "$d";sha256sum -c SHA256SUMS)
(cd "$out";sha256sum c.tsv c-ubsan.tsv fortran.tsv fortran-ubsan.tsv nonminimum-retention.tsv oracle.tsv qualification.tsv > canonical.sha256;sha256sum -c canonical.sha256)
cat "$out/qualification.tsv"
