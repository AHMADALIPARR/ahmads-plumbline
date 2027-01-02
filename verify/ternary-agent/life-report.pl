#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;use warnings;
my($out)=@ARGV;die 'output required' unless defined $out;
open my $f,'<',"$out/truth.c" or die $!;my $i=0;
while(<$f>){chomp;my($s,$a,$b)=(int($i/9)-1,int($i/3)%3-1,$i%3-1);my $y=$s==-1?$a:$s==1?$b:$a==$b?$a:0;die "truth row" unless $_ eq join(' ',$s,$a,$b,$y);$i++}close $f;die 'truth length' unless $i==27;
open $f,'<',"$out/local.c" or die $!;my($live,$dead,$lo,$hi)=(0,0,3,-120);$i=0;
while(<$f>){chomp;my $x=$i&1?1:-1;my $n=scalar grep {($i>>$_)&1} 1..8;my $c=($x+1)/2;my $raw=2-(2*$n-6+$c)**2;my $sign=$raw>0?1:-1;my $truth=$n==3||($n==2&&$x==1)?1:-1;die 'local' unless $_ eq join(' ',$i,$x,$n,$raw,$sign,$sign==1?4:1,$truth)&&$sign==$truth;
 if($truth==1){$live++}else{$dead++}$lo=$raw if $raw<$lo;$hi=$raw if $raw>$hi;$i++}
close $f;die 'local count' unless $i==512&&$live==140&&$dead==372&&$lo==-119&&$hi==2;
open my $p,'<',"$out/plan.txt" or die $!;my %plan;my $id=0;
while(<$p>){chomp;my @a=split / /;die 'plan' unless @a==5&&$a[0]==++$id&&$a[1]==($id>15?1:0)&&length($a[4])==$a[2]**2;$plan{$id}=\@a}
close $p;die 'plans' unless $id==30;
for my $k(1..15){die 'paired plan mismatch' unless join(' ',@{$plan{$k}}[2..4]) eq join(' ',@{$plan{$k+15}}[2..4])}
open $f,'<',"$out/trajectory.c" or die $!;my %states;my($rows,$cells,$updates,$evolved)=(0,0,0,0);
while(<$f>){chomp;my @a=split / /;my($k,$mode,$n,$gen,$x)=@a;die 'snapshot' unless @a==5&&exists $plan{$k}&&$mode==$plan{$k}[1]&&$n==$plan{$k}[2]&&$gen>=0&&$gen<=$plan{$k}[3]&&length($x)==$n*$n&&$x=~/\A[+-]+\z/&&!exists $states{$k}[$gen];
 if($gen==0){die 'initial' unless $x eq $plan{$k}[4]}else{die 'gap' unless exists $states{$k}[$gen-1];$updates++;$evolved+=$n*$n}
 $states{$k}[$gen]=$x;$rows++;$cells+=$n*$n;
}
close $f;die 'snapshot completeness' unless keys(%states)==30&&$rows==416&&$updates==386&&$cells==63764&&$evolved==59474;
for my $k(1..30){die 'missing trailing generation' unless @{$states{$k}}==$plan{$k}[3]+1}
sub shift_1 {my($s,$n)=@_;my @x=split //,$s;my @y=('-')x($n*$n);for my $r(0..$n-1){for my $c(0..$n-1){$y[(($r+1)%$n)*$n+(($c+1)%$n)]=$x[$r*$n+$c]}}join('',@y)}
for my $off(0,15){
 my($block,$blink,$glider,$pulsar,$single,$empty)=map{$states{$_+$off}}1..6;
 for(@$block){die 'block' unless $_ eq $block->[0]}
 die 'blinker' unless $blink->[0] eq $blink->[2]&&$blink->[0] ne $blink->[1];
 die 'glider' unless $glider->[4] eq shift_1($glider->[0],16);
 die 'pulsar' unless $pulsar->[3] eq $pulsar->[0]&&$pulsar->[1] ne $pulsar->[0];
 die 'extinction' unless $single->[1]=~/\A-+\z/;
 for(@$empty){die 'empty' unless /\A-+\z/}
}
die 'periodic control must diverge' unless grep {$states{7}[$_] ne $states{22}[$_]} 1..16;
print "selector_truth_table\t27/27\nclassical_neighborhoods\t512/512\nsign_reduction\t512/512\nunique_normalized_minima\t512/512\nclassical_alive_outputs\t140\nclassical_dead_outputs\t372\nraw_bias_min\t-119\nraw_bias_max\t2\npaired_population_plans\t30\nmatched_generation_snapshots\t416\nmatched_snapshot_cells\t63764\nevolved_generations\t386\nevolved_cells\t59474\npattern_controls\t13/13\n";
