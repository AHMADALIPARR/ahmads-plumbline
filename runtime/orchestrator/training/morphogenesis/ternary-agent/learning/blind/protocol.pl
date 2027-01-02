#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;use warnings;
my ($mode,$seed,$out,$truth)=@ARGV;
die "arguments" unless defined $truth && $seed =~ /\A[0-9]+\z/;
open my $o,'>', $out or die $!;open my $t,'>',$truth or die $!;
my $rng=$seed;
sub draw {my($n)=@_;my $lim=int(4294967296/$n)*$n;do{$rng=(1664525*$rng+1013904223)%4294967296}while $rng >=$lim;return $rng%$n}
sub shuffle {my @a=@_;for(my $i=$#a;$i>0;$i--){my $j=draw($i+1);@a[$i,$j]=@a[$j,$i]}return @a}
sub cls {my($f,$x)=@_;return $x if $f eq 'B';return int($x/9)+int($x/3)%3+$x%3 if $f eq 'T';my $n=0;$n+=($x>>$_)&1 for 1..8;return 9*($x&1)+$n}
sub radix {$_[0] eq 'T'?3:2}
sub nc {$_[0] eq 'B'?8:$_[0] eq 'T'?7:18}
sub nr {$_[0] eq 'B'?8:$_[0] eq 'T'?27:512}
sub semantic {my($f,$r)=@_;return join('',map{my $i=$_;int($r/(radix($f)**$i))%radix($f)}0..nc($f)-1)}
my @trainB=(0,30,54,60,90,110,150,255);
my @trainT=(0,1,7,81,364,729,1093,2186);
my %known=map{$_=>1}(map("B:$_",@trainB),map("T:$_",@trainT));
my $lifesign=join('',map{my $n=$_%9;($_>=9&&$n==2)||$n==3?1:0}0..17);
my $life=0; $life+=substr($lifesign,$_,1)*(2**$_) for 0..17;
my @tasks;
if($mode eq 'train') { @tasks=(map(['B',$_,'known','complete'],@trainB),map(['T',$_,'known','complete'],@trainT)); }
elsif($mode eq 'test'){
 @tasks=(map(['B',$_,$known{"B:$_"}?'known':'unseen','complete'],0..255),map(['T',$_,$known{"T:$_"}?'known':'unseen','complete'],0..2186),['L',$life,'transfer','complete']);
 for my $f(qw(B T L)){my $r=$f eq 'L'?$life:draw(radix($f)**nc($f));push @tasks,map([$f,$r,'control',$_],qw(partial contradiction low))}
 @tasks=shuffle(@tasks);
}else{die "mode"}
my $seq=0;
for my $task(@tasks){
 my($f,$r,$split,$kind)=@$task;my $signature=semantic($f,$r);my @x=shuffle(0..nr($f)-1);
 my @obs;
 my $drop=draw(nc($f));
 for(@x){my $c=cls($f,$_);next if $kind eq 'partial'&&$c==$drop;push @obs,[$_,substr($signature,$c,1)]}
 if($kind eq 'contradiction'){my($x,$y)=@{$obs[0]};push @obs,[$x,($y+1)%radix($f)]}
 my $id=sprintf("Q%06d",++$seq);my $budget=$kind eq 'low'?1:1000000;
 print $o join("\t",$id,$f,$budget,scalar(@obs),map{join(':',@$_)} @obs),"\n";
 # answer key only in evaluator file, never opened by learner.
 my $status=$kind eq 'partial'?'UNDERDETERMINED':$kind eq 'contradiction'?'CONTRADICTION':$kind eq 'low'?'UNKNOWN':'IDENTIFIED';
 print $t join("\t",$id,$f,$split,$kind,$signature,$status,$budget),"\n";
}
