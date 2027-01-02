#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;use warnings;
my($base,$out)=@ARGV;die 'usage: summary.pl BASELINE REPLAY' unless defined $out;
my @lanes=(['frozen_cold',$base.'/aggregate.tsv','B'],['frozen_qa5',$base.'/aggregate.tsv','C'],['indexed_cold',$out.'/cold-indexed.tsv','C'],['resident_linear',$out.'/resident-linear.tsv','C'],['resident_indexed',$out.'/resident-indexed.tsv','C']);
my %measure;
print "lane\tcohort\tidentified\tcost\tlookup_units\tverification_units\tcache_hits\n";
for my $l(@lanes){my($name,$file,$letter)=@$l;open my $f,'<',$file or die $!;my %v;while(<$f>){chomp;my($lane,$cohort,$m,$n)=split /\t/;next unless $lane eq $letter;$v{$cohort}{$m}=$n;}close $f;
 for my $c(qw(known unseen transfer control)){my $row=$v{$c} or die "missing $c";print join("\t",$name,$c,map {$row->{$_}//0} qw(IDENTIFIED cost lookup_units verification_units cache_hits)),"\n";}
 my @metrics=qw(IDENTIFIED cost lookup_units verification_units cache_hits);my @sum;for my $m(@metrics){my $sum=0;for(values %v){$sum+=$_->{$m}//0;}push @sum,$sum;}print join("\t",$name,'total',@sum),"\n";
}
