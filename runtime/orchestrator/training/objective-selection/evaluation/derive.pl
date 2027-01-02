#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict; use warnings;
local $/; my $s=<>;
sub once { my($pattern,$replacement)=@_; my $n=($s=~s/$pattern/$replacement/g); die "baseline anchor count $n\n" unless $n==1; }
once(qr/^root=\$\(CDPATH=.*?;cd "\$root"$/m, 'root=${ROBUST_ROOT:?};cd "$root"');
once(qr/^mkdir "\$out\/build"; .*?Acquire\.hs"$/m, 'mkdir "$out/build"; ln -s "${ROBUST_CA:?}" "$out/ca"');
once(qr/^awk -F .*? > "\$out\/objective-plan\.tsv"$/m, 'perl "${ROBUST_GENERATOR:?}" "${ROBUST_SEED:?}" "$out/prior/recalled.tsv" "$out/objective-plan.tsv" "$out/holdout.tsv"');
once(qr/^cut -f2 "\$out\/objective-plan\.tsv".*? > "\$out\/holdout\.tsv"$/m, ': # generated together with seed plan');
once(qr/^\(cd "\$g"; "\$go" build -o "\$out\/pueir" \.\)$/m, 'ln -s "${ROBUST_PUEIR:?}" "$out/pueir"');
once(qr/^source=\$\(h "\$out\/sources\.sha256"\);/m, 'sha256sum "$ROBUST_GENERATOR" "$ROBUST_DERIVE" >> "$out/sources.sha256"
printf "%s\n" "$ROBUST_SEED" > "$out/seed.txt"
(cd "$out";sha256sum seed.txt) >> "$out/sources.sha256"
source=$(h "$out/sources.sha256");');
# Measure actual fresh saved-image invocation (with query and QA5 readback).
once(qr/^ "\$sbcl" --noinform --core "\$out\/\$lane\/world\.core".*?$/m, ' restore_start=$(now)
 "$sbcl" --noinform --core "$out/$lane/world.core" "$out/$lane/restore" > "$out/$lane/restore.log" 2>&1
 printf "%s_restore_query_ns\t%s\n" "$lane" "$(( $(now)-restore_start ))" >> "$out/timing.tsv"');
print $s;
