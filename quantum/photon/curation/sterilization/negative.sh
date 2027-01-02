#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" -eq 1 ] || exit 2
out=$(realpath "$1");i="$out/input";b="$out/pueir";d="$out/negative"
anchor=$(sha256sum "$i/policy.tsv"|cut -d' ' -f1);mkdir "$d"
cp "$i/candidates.tsv" "$d/candidates.tsv"
perl -ne 'chomp;my @a=split /\t/,$_,-1;if(!$m&&$a[0] eq "CMS30554"){$m=1;print "$_\n";print "bad\trow\n";for my $p([2,"https://opendata.cern.ch/eos/opendata/cms/61906161-574B-F749.root"],[1,"heldout"],[0,"CMS34121"],[4,"1"],[7,"NA"],[17,"2"],[19,"0.123456789012"],[18,"149"],[20,"2"],[21,"NA"]){my @b=@a;$b[$p->[0]]=$p->[1];print join("\t",@b),"\n"}}elsif(!$s&&$a[0] eq "CMS34121"){$s=1;my @b=@a;$b[17]="NA";print join("\t",@b),"\n"}' "$i/candidates.tsv" >> "$d/candidates.tsv"
"$b" --photon-admit "$i/policy.tsv" "$anchor" "$i/sources.tsv" "$i/reference.tsv" "$i/cert.tsv" "$i/receipts.tsv" "$d/candidates.tsv" "$d/admitted" > "$d/admit.tsv"
test "$(wc -l < "$d/admitted/quarantine.tsv")" -eq 13
cmp "$out/admitted/observations.bin" "$d/admitted/observations.bin"
for kind in digest truncate duplicate;do
 f="$d/$kind.bin"
 case "$kind" in digest)perl -0777 -pe 'substr($_,100,1)=chr(ord(substr($_,100,1))^1)' "$out/admitted/observations.bin" > "$f";;truncate)head -c -1 "$out/admitted/observations.bin" > "$f";;duplicate)cat "$out/admitted/observations.bin" "$out/admitted/observations.bin" > "$f";;esac
 if "$b" --photon-check "$i/policy.tsv" "$anchor" "$i/sources.tsv" "$i/reference.tsv" "$i/cert.tsv" "$i/receipts.tsv" "$f" "$d/$kind.out" > "$d/$kind.log" 2>&1;then exit 1;fi
 test ! -e "$d/$kind.out";printf '%s\tREJECTED\n' "$kind"
done
for kind in anchor ref cert receipt;do
 a=$anchor;r=$i/reference.tsv;c=$i/cert.tsv;q=$i/receipts.tsv
 case "$kind" in anchor)a=$(printf '%064d' 0);;ref)cp "$r" "$d/ref.tsv";printf '\n' >> "$d/ref.tsv";r="$d/ref.tsv";;cert)cp "$c" "$d/cert.tsv";printf '1\t1\t1\n' >> "$d/cert.tsv";c="$d/cert.tsv";;receipt)sed '2d' "$q" > "$d/receipt.tsv";q="$d/receipt.tsv";;esac
 if "$b" --photon-check "$i/policy.tsv" "$a" "$i/sources.tsv" "$r" "$c" "$q" "$out/admitted/observations.bin" "$d/$kind.out" > "$d/$kind.log" 2>&1;then exit 1;fi
 test ! -e "$d/$kind.out";printf '%s\tREJECTED\n' "$kind"
done
