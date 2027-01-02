#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;use warnings;use JSON::PP;
my($out)=@ARGV;die 'output' unless defined $out;
sub rows {my $p=shift;open my $f,'<',$p or die $!;my @r;while(<$f>){chomp;push @r,$_}close $f;return @r}
my(%candidate,%valid,%invalid,%relations,%digests);
for my $row(rows("$out/candidates.tsv")){
 my @f=split /\t/,$row;die 'candidate shape' unless @f==10&&$f[7] eq $f[8]&&($f[8] eq '0'||$f[8] eq '1')&&($f[5] eq $f[6])==($f[8] eq '1');
 die 'candidate duplicate' if exists $candidate{$f[0]};$candidate{$f[0]}=\@f;
}
for my $kind(qw(preimage composition)){
 my $i=0;for my $row(rows("$out/$kind.c")){$relations{uc($kind)."_".(++$i)}=join(',',split / /,$row)}
 for my $row(rows("$out/admission-$kind/admitted/qualified.tsv")){
  my @a=split /\t/,$row;die 'relation admission shape' unless @a==12&&$a[3] eq 'TERNARY_REVERSE_RELATION'&&$a[4] eq "I_$a[8]"&&$a[11]=~/\A[0-9a-f]{64}\z/;
  die 'relation mismatch' unless exists $relations{$a[8]}&&delete($relations{$a[8]}) eq $a[5]&&!$digests{$a[11]}++;
 }
 die 'relation count' unless !%relations;
}
for my $class(qw(qualified mismatches)){
 for my $row(rows("$out/admission-eval/admitted/$class.tsv")){
  my @a=split /\t/,$row;die 'candidate admission shape' unless @a==($class eq 'qualified'?12:15)&&$a[3] eq 'TERNARY_REPAIR_CERT'&&$a[4] eq "I_$a[8]"&&$a[8]=~/\AREPAIR_[0-9]+\z/&&$a[-1]=~/\A[0-9a-f]{64}\z/;
  my $id=substr($a[8],7);my $f=delete $candidate{$id} or die 'unbound candidate';
  die 'candidate result mismatch' unless $f->[6] eq $a[5]&&!$digests{$a[-1]}++;
  if($class eq 'qualified'){die 'uncertified positive' unless $f->[8]==1&&$f->[5] eq $a[5];$valid{$id}={row=>join("\t",@$f),frame_sha256=>$a[-1]}}
  else{die 'invalid refutation' unless $f->[8]==0&&$f->[5] eq $a[11]&&$f->[5] ne $a[5];$invalid{$id}={row=>join("\t",@$f),frame_sha256=>$a[-1]}}
 }
}
die 'admission count' unless !%candidate&&keys(%valid)==18&&keys(%invalid)==3246&&keys(%digests)==9312;
my @selected=rows("$out/selected.tsv");die 'selected count' unless @selected==2;
my @seeds;for my $s(@selected){my($id)=split /\t/,$s;die 'selected not qualified' unless exists $valid{$id}&&$valid{$id}{row} eq $s;push @seeds,"REPAIR_$id"}
my $json=JSON::PP->new->canonical->ascii;
sub save{my($name,$x)=@_;open my $f,'>',"$out/$name" or die $!;print $f $json->encode($x),"\n";close $f or die $!}
save('certificates.json',{semantics=>join("\n",rows("$out/ReverseSemantics.v"))."\n",selected=>join("\n",rows("$out/Selected.v"))."\n",assumptions=>[rows("$out/coq-assumptions.log")]});
save('selected-programs.json',{selected=>\@selected,positive=>[map{$valid{$_}}sort{$a<=>$b}keys %valid]});
save('repair-history.json',{refutations=>[map{$invalid{$_}}sort{$a<=>$b}keys %invalid]});
open my $q,'>',"$out/qa-fixture.tsv" or die $!;
for my $i(0..$#seeds){print $q "SEED\t$seeds[$i]\nRULE\tREPAIR_R$i\tREPAIR_PERSIST$i\t$seeds[$i]\n"}
print $q "HYP\tBIO_COMMIT_REQUEST\nACTION\tBIO_COMMIT\tBIO_COMMIT_REQUEST\t0\nCHECKPOINT\tBIO_LOCAL\n";close $q;
open my $last,'>',"$out/qa-last.txt" or die $!;print $last "$seeds[-1]\n";close $last;
print "verified_repair_candidates\t18\nretained_refutations\t3246\nselected_certificates\t2\n";
