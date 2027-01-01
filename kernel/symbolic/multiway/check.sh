#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
lane=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
out=${1:?new output directory required}
mkdir -p "$out"
test -z "$(ls -A "$out")"
out=$(CDPATH= cd -- "$out" && pwd)
perl -v >"$out/perl-version.txt"
perl -I"$lane/lib" -c "$lane/lib/QLambda/Multiway.pm" >"$out/syntax.txt" 2>&1
perl "$lane/tests/multiway.t" >"$out/multiway.tap"
perl "$lane/tests/braid-port.t" >"$out/braid-port.tap"
perl "$lane/bin/multiway.pl" explore <"$lane/fixtures/diamond.json" >"$out/diamond.json"
perl "$lane/bin/multiway.pl" explore <"$lane/fixtures/diamond.json" >"$out/diamond-repeat.json"
cmp "$out/diamond.json" "$out/diamond-repeat.json"
perl -MJSON::PP -e 'local $/;my $x=decode_json(<>);my $r=$x->{result};die "diamond mismatch" unless $x->{status} eq "UNADMITTED" && $r->{complete} && keys(%{$r->{states}})==3 && keys(%{$r->{occurrences}})==5 && keys(%{$r->{events}})==2 && @{$r->{transitions}}==4 && @{$r->{convergence}}==2' "$out/diamond.json"
set +e
printf '{"budget":{},"budget":{},"graph":{},"rules":[]}' | perl "$lane/bin/multiway.pl" explore >"$out/duplicate.stdout" 2>"$out/duplicate.stderr"
rc=$?
set -e
test "$rc" -eq 2
perl -MJSON::PP -e 'local $/;my $j=JSON::PP->new->canonical->ascii;my $x=$j->decode(<>);$x->{budget}{depth}=0;print $j->encode($x),"\n"' "$lane/fixtures/diamond.json" >"$out/limited-input.json"
set +e
perl "$lane/bin/multiway.pl" explore <"$out/limited-input.json" >"$out/limited.json"
rc=$?
set -e
test "$rc" -eq 3
perl -MJSON::PP -e 'local $/;my $x=decode_json(<>);die "missing cutoff" unless !$x->{result}{complete} && grep {$_ eq "depth"} @{$x->{result}{cut}}' "$out/limited.json"
tail -1 "$out/multiway.tap"; tail -1 "$out/braid-port.tap"
printf '%s\n' 'CLI deterministic replay PASS; duplicate input rejected; depth cutoff returned exit 3.'
