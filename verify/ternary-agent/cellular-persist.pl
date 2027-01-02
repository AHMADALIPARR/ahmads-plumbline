#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;use warnings;use JSON::PP;use Digest::SHA qw(sha256_hex);
my($out)=@ARGV;die "usage: cellular-persist.pl OUT" unless @ARGV==1;
sub read_file {open my $f,'<:raw',$_[0] or die $!;local $/;my $s=<$f>;close $f or die $!;return $s}
sub rows {split /\n/,read_file($_[0])}
my(%program,%expected,%frames,%negative,%seen);
for my $row(rows("$out/programs.h.tsv")){
 my($family,$rule,@es)=split /\t/,$row;
 die 'program frame' unless ($family eq 'B'&&@es==1)||($family eq 'T'&&@es==3);
 my $key=$family."_".$rule;die 'duplicate program' if exists $program{$key};$program{$key}=$row;
}
for my $row(rows("$out/outputs.f.tsv")){
 my($family,$rule,$cells)=split /\t/,$row;my $key=$family."_".$rule;
 die 'unknown program' unless exists $program{$key};
 $expected{$key}=join(',',map{$_ eq 'x'?-1:$_}split //,$cells);
}
for my $row(rows("$out/paired.f.tsv")){
 my($f,$p,$c,$n,$back)=split /\t/,$row;
 $expected{"P_${f}_${p}_${c}"}=join(',',split //,$n.$back);
}
for my $row(rows("$out/admission/admitted/qualified.tsv")){
 my @a=split /\t/,$row;die 'qualified frame' unless @a==12&&$a[4] eq "I_$a[8]"&&$a[11]=~/\A[0-9a-f]{64}\z/;
 die 'frame mismatch' unless exists $expected{$a[8]}&&delete($expected{$a[8]}) eq $a[5]&&!$seen{$a[11]}++;
 $frames{$a[8]}={frame_sha256=>$a[11],output=>$a[5]};
 $frames{$a[8]}{program_sha256}=sha256_hex($program{$a[8]}) if exists $program{$a[8]};
}
for my $row(rows("$out/admission/admitted/mismatches.tsv")){
 my @a=split /\t/,$row;
 die 'negative frame' unless @a==15&&$a[8]=~/\ANEG_(TABLE|ENCODING|PAIRED)\z/&&$a[5] ne $a[11]&&$a[-1]=~/\A[0-9a-f]{64}\z/&&!$seen{$a[-1]}++;
 $negative{$a[8]}=$row;
}
die 'count mismatch' unless !%expected&&keys(%program)==2443&&keys(%frames)==5359&&keys(%negative)==3;
my $json=JSON::PP->new->canonical->ascii;
sub save{my($n,$data)=@_;open my $f,'>:raw',"$out/$n" or die $!;print $f $json->encode($data),"\n";close $f or die $!}
save('certificates.json',{semantics=>read_file("$out/ReverseSemantics.v"),compiler=>read_file("$out/CellularCompiler.v"),assumptions=>read_file("$out/coq-assumptions.log"),frames=>\%frames});
save('programs.json',{programs=>read_file("$out/programs.h.tsv")});
save('history.json',{paired=>read_file("$out/paired.f.tsv"),refutations=>\%negative});
open my $q,'>',"$out/qa-fixture.tsv" or die $!;
my @keys=('B_30','B_90','T_2186','P_3_26_26');
for my $i(0..$#keys){die 'missing seed' unless exists $frames{$keys[$i]};print $q "SEED\t$keys[$i]\nRULE\tCELL_R$i\tCELL_PERSIST$i\t$keys[$i]\n"}
print $q "HYP\tBIO_COMMIT_REQUEST\nACTION\tBIO_COMMIT\tBIO_COMMIT_REQUEST\t0\nCHECKPOINT\tBIO_LOCAL\n";close $q;
open my $l,'>',"$out/qa-last.txt" or die $!;print $l "$keys[-1]\n";close $l;
print "persisted_programs\t2443\npersisted_paired_states\t2916\nframe_identities\t5359\nrefutations\t3\n";
