#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;use warnings;
my($out)=@ARGV;die 'usage: timing-summary.pl REPLAY' unless defined $out;
my(%cold,%rss,%n,%batch);
open my $f,'<',"$out/cold.timing" or die $!;
while(<$f>){chomp;my($seed,$lane,$ns,$mem)=split /\t/;$cold{$lane}+=$ns;$n{$lane}++;$rss{$lane}=$mem if $mem ne 'NA'&&(!defined $rss{$lane}||$mem>$rss{$lane});}close $f;
for(qw(RESTORE linear indexed)){die "incomplete cold $_" unless $n{$_}==32;}
print "lane\tmeasured_batches\tlearner_plus_restore_ms\tmax_learner_rss_kib\n";
for(qw(linear indexed)){printf "cold_%s\t32\t%.3f\t%d\n",$_,($cold{$_}+$cold{RESTORE})/1e6,$rss{$_};}
open $f,'<',"$out/resident.timing" or die $!;
while(<$f>){chomp;my($rep,$lane,$ns,$mem)=split /\t/;die 'duplicate lane' if exists $batch{$rep}{$lane};$batch{$rep}{$lane}=$ns;$rss{"r$lane"}=$mem if $mem ne 'NA'&&(!defined $rss{"r$lane"}||$mem>$rss{"r$lane"});}close $f;
for my $l(qw(B C I)){my @vals;for my $rep(1..3){die "missing $rep/$l" unless exists $batch{$rep}{$l}&&exists $batch{$rep}{RESTORE};push @vals,$batch{$rep}{$l}+($l eq 'B'?0:$batch{$rep}{RESTORE});}my @s=sort {$a<=>$b} @vals;my %name=(B=>'resident_cold',C=>'resident_linear',I=>'resident_indexed');printf "%s\t3\t%.3f\t%d\n",$name{$l},$s[1]/1e6,$rss{"r$l"};}
