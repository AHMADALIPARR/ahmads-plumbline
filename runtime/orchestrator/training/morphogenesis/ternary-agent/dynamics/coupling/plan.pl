#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;use warnings;use Digest::SHA qw(sha256);
# Stable counter-domain draws; rejection sampling is exact for small bounds.
my ($seed,$counter,$id)=(0,0,0);
sub draw {my($n)=@_;my $lim=4294967296-4294967296%$n;while(1){my $r=unpack('N',sha256("TERNARY-AGENT-002:$seed:".$counter++));return $r%$n if $r<$lim}}
sub row {
 my($n,$j,$x,$m,$b,$edges)=@_;my @updates;my @draws;
 for my $s (0..3){my @order=(0..$n-1);for(my $i=$n-1;$i>0;$i--){my $k=draw($i+1);@order[$i,$k]=@order[$k,$i]}push @updates,@order}
 push @draws,draw(6) for @updates;
 print join(' ',++$id,$n,$j,scalar(@$edges),scalar(@updates),@$x,@$m,@$b,map({@$_} @$edges),@updates,@draws),"\n";
}
# Explicit synchronous failure fixture also included in sequential controls.
row(2,8,[1,-1],[8,8],[1,-1],[[0,1]]);
for my $s (1..16){
 for my $graph(0..3){
  $seed=4*$s+$graph;$counter=0;my $n=(4,5,6,8)[$graph];my @edges;
  for my $i(0..$n-1){for my $k($i+1..$n-1){
   push @edges,[$i,$k] if ($graph==0&&$k==$i+1)||($graph==1&&($k==$i+1||($i==0&&$k==$n-1)))||$graph==2||($graph==3&&$i%2==0&&$k==$i+1);
  }}
  my @x=map{draw(3)-1}1..$n;
  my @m=map{(7,8,9,12,-16,32)[draw(6)]}1..$n;
  my @b=map{(0,0,0,-1,1)[draw(5)]}1..$n;
  my $j=(-8,-4,0,4,8)[draw(5)];row($n,$j,\@x,\@m,\@b,\@edges);
 }
}
# Complete width-four state space with unbiased local double minima.
for my $k(0..80){
 $seed=1000+$k;$counter=0;my $z=$k;my @x;for(1..4){push @x,$z%3-1;$z=int($z/3)}
 row(4,8,\@x,[(16)x4],[(0)x4],[[0,1],[0,3],[1,2],[2,3]]);
}
die "plan size" unless $id==146;
