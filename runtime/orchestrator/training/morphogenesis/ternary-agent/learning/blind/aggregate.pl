#!/usr/bin/env perl
use strict;use warnings;
my %sum;my %by;
while(<>){chomp;my($s,$lane,$cohort,$m,$n)=split /\t/;
 $sum{"$lane\t$cohort\t$m"}+=$n;
 $by{$s}{$lane}{$cohort}{$m}=$n;
}
for(sort keys %sum){print "$_\t$sum{$_}\n"}
for my $c(qw(known unseen transfer)){
 my($wins,$ties,$loss)=(0,0,0);
 for my $s(sort keys %by){my $b=$by{$s}{B}{$c}{matched_BC_cost};my $p=$by{$s}{C}{$c}{matched_BC_cost};die "missing paired cost" unless defined $b&&defined $p;
  $p<$b?$wins++:$p==$b?$ties++:$loss++;
 }
 print "C_vs_B\t$c\twins_ties_losses\t$wins,$ties,$loss\n";
}
