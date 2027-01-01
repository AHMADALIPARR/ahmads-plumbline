# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 AHMADALIPARR
use strict;use warnings;
use Test::More;
use FindBin qw($Bin);use lib "$Bin/../lib";
use QLambda::Multiway qw(successors frontier);
use JSON::PP;
my $j=JSON::PP->new->canonical;
sub words {my($n)=@_;return [[]] unless $n;return [map {my $w=$_;map {[@$w,$_]} 1..3} @{words($n-1)}]}
sub key {join '',@{$_[0]}}
sub graph {
    my($w)=@_;return {vertices=>{map {("p$_","Site$_")} 0..@$w},edges=>{map {("edge$_",{type=>"g".$w->[$_],ends=>["p$_","p".($_+1)]})} 0..$#$w}};
}
sub readword {
    my($g)=@_;my %value;
    for my $e(values %{$g->{edges}}) {my($i)=$e->{ends}[0]=~/\Ap(\d+)\z/;die 'bad path' unless defined $i && $e->{ends}[1] eq "p".($i+1) && !exists $value{$i};$value{$i}=substr($e->{type},1)}
    join '',map {$value{$_}} sort {$a<=>$b} keys %value;
}
sub rules {
    my($n)=@_;my @r;
    for my $p (0..$n-1) {
        my @pairs=([1,3],[3,1]);
        for my $a(1..3){for my $b(1..3){push @pairs,[$a,$b,$a] if abs($a-$b)==1}}
        for my $lhs(@pairs){
            my $k=@$lhs;next if $p+$k>$n;
            my @rhs=$k==2?reverse(@$lhs):($lhs->[1],$lhs->[0],$lhs->[1]);
            push @r,{id=>"r$p:".join('',@$lhs),vars=>{map {("x$_","Site".($p+$_))} 0..$k},fresh=>{},
                     lhs=>[map {{name=>"e$_",type=>"g".$lhs->[$_],mode=>'consume',ends=>["x$_","x".($_+1)]}} 0..$k-1],
                     rhs=>[map {{type=>"g".$rhs[$_],ends=>["x$_","x".($_+1)]}} 0..$k-1]};
        }
    }
    return \@r;
}
# Independent pairwise relation and union find; no frontier reuse here.
sub adjacent {
    my($a,$b)=@_;my @d=grep {$a->[$_]!=$b->[$_]} 0..$#$a;
    if(@d==2){my($i,$k)=@d;return $k==$i+1&&$a->[$i]==$b->[$k]&&$a->[$k]==$b->[$i]&&abs($a->[$i]-$a->[$k])>=2}
    if(@d==3){my($i,$k,$l)=@d;return $k==$i+1&&$l==$k+1&&$a->[$i]==$a->[$l]&&$b->[$i]==$b->[$l]&&$a->[$i]==$b->[$k]&&$b->[$i]==$a->[$k]&&abs($a->[$i]-$a->[$k])==1}
    return 0;
}
sub root {my($p,$i)=@_;$i=$p->[$i] while $p->[$i]!=$i;return $i}
my($neighbors,$classes,$edges,$components,$complete)=(0,0,0,0,0);
for my $n(0..5) {
    my $ws=words($n);my $rs=rules($n);my @p=0..$#$ws;my @adj=map {[]} @$ws;
    for my $i(0..$#$ws){for my $k($i+1..$#$ws){next unless adjacent($ws->[$i],$ws->[$k]);$p[root(\@p,$i)]=root(\@p,$k);push @{$adj[$i]},$k;push @{$adj[$k]},$i;$edges++}}
    my %group;push @{$group{root(\@p,$_)}},key($ws->[$_]) for 0..$#$ws;$components+=keys %group;
    for my $i(0..$#$ws) {
        my $g=graph($ws->[$i]);my $ss=successors($g,$rs);
        my @got=sort map {readword($_->{graph})} @$ss;my @want=sort map {key($ws->[$_])} @{$adj[$i]};
        die 'neighbor mismatch '.key($ws->[$i]) unless $j->encode(\@got) eq $j->encode(\@want);$neighbors++;
        my $f=frontier($g,$rs,{depth=>244,occurrences=>244,transitions=>5000,matches=>2000000});
        die 'cut '.join(',',@{$f->{cut}}) unless $f->{complete};$complete++;
        @got=sort map {readword($_->{graph})} values %{$f->{representatives}};
        @want=sort @{$group{root(\@p,$i)}};
        die 'class mismatch '.key($ws->[$i]) unless $j->encode(\@got) eq $j->encode(\@want);$classes++;
    }
}
is($neighbors,364,'MW-10 all original-domain neighbor sets via typed graph matching');
is($classes,364,'MW-10 all original-domain reachable classes via quotient frontier');
is($complete,364,'MW-10 exhaustive classes, no truncation');
is($edges,210,'MW-10 independent undirected edge count');
is($components,168,'MW-10 independent component count');
done_testing;
