#!/usr/bin/env perl
use strict;use warnings;
# Evaluator-only conversion into the existing exact-observation admission.
my($key,$result,$outref,$outcand,$rs,$cs)=@ARGV;
open my $k,'<',$key or die $!;open my $l,'<',$result or die $!;open my $r,'>',$outref or die $!;open my $c,'>',$outcand or die $!;
my $n=0;
while(my $line=<$k>){chomp $line;my($id,$f,$split,$kind,$truth,$st)=split /\t/,$line;
 my $row=<$l>;die "missing learner row" unless defined $row;chomp $row;
 my($i,$rf,$status,$sig)=split /\t/,$row;
 die "identity" unless $id eq $i&&$f eq $rf;
 next unless $kind eq 'complete';
 die "certificate mismatch" unless $status eq 'IDENTIFIED'&&$st eq $status&&$sig eq $truth;
 my $len=length($truth);my $op="BLIND_RULE_$f";my $sym="RULE_$id";
 print $r join("\t",'SYMBOLIC_TRANSFER',$len,'INT',$op,$id,join(',',split //,$truth),'EXACT',0,$sym,'BLIND_ORACLE',$rs),"\n";
 print $c join("\t",'SYMBOLIC_TRANSFER',$len,'INT',$op,$id,join(',',split //,$sig),'EXACT',0,$sym,'BLIND_NATIVE',$cs),"\n";
 $n++;
}
die "extra learner row" if <$l>;
print "$n\n";
