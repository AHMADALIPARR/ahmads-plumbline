#!/usr/bin/env perl
# Independent evaluator: ground-truth keys never supplied to learners.
use strict;use warnings;
my($seed,$input,$key,@lanes)=@ARGV;
die "expected three lanes or training" unless @lanes==3||@lanes==1;
sub rows {my($p)=@_;open my $f,'<',$p or die $!;my @a;while(<$f>){chomp;push @a,[split /\t/]}return \@a}
my $obs=rows($input);my $keys=rows($key);my @rs=map {rows($_)} @lanes;
die "count mismatch" unless @$obs==@$keys && !grep {@$_!=@$keys} @rs;
my %tot;
sub add {my($lane,$cohort,$metric,$v)=@_;$tot{"$lane\t$cohort\t$metric"}+=$v}
for my $i(0..$#$keys){
 my($id,$f,$cohort,$kind,$signature,$truth,$budget)=@{$keys->[$i]};
 my($oid,$of,$ob,$n,@pairs)=@{$obs->[$i]};
 die "input mismatch" unless $id eq $oid&&$f eq $of&&$budget==$ob&&$n==@pairs;
 my $rad=$f eq 'T'?3:2;my $nc=$f eq 'B'?8:$f eq 'T'?7:18;
 my %values;my $conflict=0;my $rawcount=$f eq 'B'?8:$f eq 'T'?27:512;
 for(@pairs){my($x,$y)=split /:/;die "invalid raw" unless $x>=0&&$x<$rawcount&&$y>=0&&$y<$rad;my $class;
   if($f eq 'B'){$class=$x}elsif($f eq 'T'){my $z=$x; $class=0;for(1..3){$class+=$z%3;$z=int($z/3)}}else{my $s=0;$s+=substr(unpack("B32",pack("N",$x>>1)),$_,1) for 0..31;$class=9*($x%2)+$s}
   $conflict=1 if exists $values{$class}&&$values{$class}!=$y;
   $values{$class}=$y;
   die "unexplained truth drift" if $kind ne 'contradiction'&&substr($signature,$class,1)!=$y;
 }
 my $space=$conflict?0:$rad**($nc-keys %values);
 my $expected=$kind eq 'low'?'UNKNOWN':$space==0?'CONTRADICTION':$space==1?'IDENTIFIED':'UNDERDETERMINED';
 die "key disagreement" if $expected ne $truth;
 my @cost;my @st;
 for my $l(0..$#rs){
  my ($rid,$rf,$status,$sig,$c,$probes,$cmp,$compile,$verify,$lookups,$hit,$size,$vspace)=@{$rs[$l][$i]};
  my $label=@rs==1?'P':('A','B','C')[$l];
  die "bad identity" unless $rid eq $id&&$rf eq $f;
  die "budget violation" unless $c>=0&&$c<=$budget;
  die "false certainty" if $status ne 'UNKNOWN'&&$status ne $expected;
  die "incorrect semantic signature" if $status eq 'IDENTIFIED'&&($sig ne $signature||!$size||$vspace!=1);
  die "non-identified leaked result" if $status ne 'IDENTIFIED'&&$sig ne '-';
  die "cache leak" if $hit&&($label ne 'C'||$cohort ne 'known'||$kind ne 'complete');
  die "wrong exact version space" if $label ne 'A'&&$status ne 'UNKNOWN'&&$vspace!=$space;
  die "incomplete B/C" if $label ne 'A'&&$status eq 'UNKNOWN'&&$kind ne 'low';
  add($label,$cohort,'tasks',1);add($label,$cohort,$status,1);add($label,$cohort,'cost',$c);
  add($label,$cohort,'candidate_probes',$probes);add($label,$cohort,'comparisons',$cmp);add($label,$cohort,'compile_visits',$compile);add($label,$cohort,'verification_units',$verify);add($label,$cohort,'lookup_units',$lookups);add($label,$cohort,'cache_hits',$hit);add($label,$cohort,'dag_nodes',$size);
  push @st,$status;push @cost,$c;
 }
 if(@rs==3&&$expected eq 'IDENTIFIED'){
  if($st[0] eq 'IDENTIFIED'&&$st[1] eq 'IDENTIFIED'&&$st[2] eq 'IDENTIFIED'){
    add($_,$cohort,'matched_ABC_cost',$cost[ord($_)-65]) for qw(A B C);
    add($_,$cohort,'matched_ABC_identified',1) for qw(A B C);
  }
  if($st[1] eq 'IDENTIFIED'&&$st[2] eq 'IDENTIFIED'){add('B',$cohort,'matched_BC_cost',$cost[1]);add('C',$cohort,'matched_BC_cost',$cost[2]);}
 }
}
for(sort keys %tot){print join("\t",$seed,$_,$tot{$_}),"\n"}
