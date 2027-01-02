#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;use warnings;use JSON::PP;
my($out)=@ARGV;die "missing output directory" unless defined $out;
my %admitted;my %digests;my @seed;
for my $l(0..2){
 open my $q,'<',"$out/admission-$l/admitted/qualified.tsv" or die $!;
 my $n=0;
 while(<$q>){
  chomp;my @a=split /\t/;die 'qualified record shape' unless @a==12&&$a[0] eq 'SYMBOLIC_TRANSFER'&&$a[2] eq 'INT'&&$a[3] eq 'TERNARY_COUPLING_STEP'&&$a[4]=~/\AI_(\d+)_($l)_([01])_(\d+)\z/&&$a[9] eq 'TC_C99'&&$a[11]=~/\A[0-9a-f]{64}\z/;
  my $key=substr($a[4],2);
  die 'id, signature, or digest' if exists $admitted{$key}||$a[8] ne "TC_$key"||$digests{$a[11]}++;
  $admitted{$key}=[$a[5],$a[11]];push @seed,$a[8] if ++$n==1;
 }
 close $q;die "admission count" unless $n==5552;
}
my $json=JSON::PP->new->canonical->ascii;
sub save {my($name,$data)=@_;open my $f,'>',"$out/$name" or die $!;print $f $json->encode($data),"\n";close $f or die $!}
open my $f,'<',"$out/c.tsv" or die $!;my @history;
while(<$f>){chomp;my @a=split / /;my $key=join('_',@a[0..3]);my $r=delete $admitted{$key} or die 'missing exact admission';die 'output mismatch' unless $r->[0] eq join(',',@a);push @history,{id=>"TC_$key",record=>$_,frame_sha256=>$r->[1]}}
close $f;die 'history completeness' unless @history==16656&&!%admitted;
open my $g,'<',"$out/plan.txt" or die $!;my @plan;while(<$g>){chomp;push @plan,[map{0+$_}split / /]}close $g;die 'plan count' unless @plan==146;
open my $c,'<',"$out/final.tsv" or die $!;my @final;while(<$c>){chomp;my @a=split /\t/;die 'final row' unless @a==5;push @final,{case=>0+$a[0],lane=>0+$a[1],mirror=>0+$a[2],population=>[map{0+$_}split /,/,$a[3]],energy=>0+$a[4]}}close $c;die 'final count' unless @final==876;
save('population-graphs.json',\@plan);save('population-final.json',\@final);save('population-history.json',\@history);
open my $qa,'>',"$out/qa-fixture.tsv" or die $!;
for my $i(0..$#seed){print $qa "SEED\t$seed[$i]\nRULE\tTC_R$i\tTC_PERSIST$i\t$seed[$i]\n"}
print $qa "HYP\tBIO_COMMIT_REQUEST\nACTION\tBIO_COMMIT\tBIO_COMMIT_REQUEST\t0\nCHECKPOINT\tBIO_LOCAL\n";close $qa;
open my $last,'>',"$out/qa-last.txt" or die $!;print $last "$seed[-1]\n";close $last;
print "qualified_history_rows\t16656\ncomplete_final_populations\t876\n";
