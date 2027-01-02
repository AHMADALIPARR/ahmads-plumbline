#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;use warnings;use Digest::SHA qw(sha256);
my $id=0;
sub pattern {
 my($mode,$n,$steps,$cells)=@_;my @s=('-')x($n*$n);
 for(@$cells){my($r,$c)=@$_;die 'bounds' if $r<0||$r>=$n||$c<0||$c>=$n;$s[$r*$n+$c]='+'}
 print join(' ',++$id,$mode,$n,$steps,join('',@s)),"\n";
}
my @block=([3,3],[3,4],[4,3],[4,4]);my @blinker=([3,3],[3,4],[3,5]);
my @glider=([1,2],[2,3],[3,1],[3,2],[3,3]);
my @pulsar;for my $r(2,7,9,14){push @pulsar,map{[$r,$_]}(4,5,6,10,11,12)}
for my $c(2,7,9,14){push @pulsar,map{[$_,$c]}(4,5,6,10,11,12)}
for my $mode(0,1){
 pattern($mode,8,8,\@block);pattern($mode,8,8,\@blinker);pattern($mode,16,16,\@glider);
 pattern($mode,17,9,\@pulsar);pattern($mode,8,4,[[0,0]]);pattern($mode,8,4,[]);
 # Crossing fixture: same source placement on dead and periodic boundaries.
 pattern($mode,8,16,[[6,7],[7,0],[0,6],[0,7],[0,0]]);
 for my $seed(1..8){
  my $n=$seed%2?8:16;my @live;
  for my $i(0..$n*$n-1){my $x=unpack('N',sha256("TERNARY-LIFE-V1:$seed:$i"));push @live,[int($i/$n),$i%$n] if $x<1431655765}
  pattern($mode,$n,16,\@live);
 }
}
die 'case count' unless $id==30;
