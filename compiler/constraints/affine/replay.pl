#!/usr/bin/env perl
use strict;
use warnings;
use FindBin;
use lib $FindBin::Bin;
use Affine qw(eliminate);
my @rel=qw(eq ne lt le gt ge);
my @atoms;
for my $a (-1..1) { for my $b (-1..1) { push @atoms,[$a,$b,$_] for @rel } }
for my $i (0..$#atoms) { for my $j (0..$#atoms) {
    for my $join (qw(and or)) { for my $quant (qw(exists forall)) {
        my $r=eliminate($quant,$join,[$atoms[$i],$atoms[$j]]);
        print join("\t",$i,$j,$join,$quant,$r->[0]),"\n";
    }}
}}
# Strict open interval omitted by boundary-only substitution.
die "open interval" unless eliminate('exists','and',[[1,0,'gt'],[1,-1,'lt']])->[0]==1;
die "empty interval" unless eliminate('exists','and',[[1,0,'gt'],[1,0,'lt']])->[0]==0;
die "fractional interval" unless eliminate('exists','and',[[3,-1,'gt'],[7,-3,'lt']])->[0]==1;
die "universal tautology" unless eliminate('forall','or',[[1,0,'lt'],[1,0,'ge']])->[0]==1;
die "constant false" unless eliminate('exists','and',[[0,0,'ne']])->[0]==0;
die "constant true" unless eliminate('forall','and',[[0,1,'gt']])->[0]==1;
my @bad=(
 ['some','and',[[1,0,'eq']]],
 ['exists','xor',[[1,0,'eq']]],
 ['exists','and',[]],
 ['exists','and',[[1,0,'bad']]],
 ['exists','and',[['1/0',0,'eq']]],
 ['exists','and',[[1,0]]],
 ['exists','and',[( [1,0,'eq'] ) x 9]]
);
for (@bad) { my $ok=eval { eliminate(@$_); 1 }; die "bad input accepted" if $ok }
