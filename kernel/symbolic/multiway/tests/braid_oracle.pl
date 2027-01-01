# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 AHMADALIPARR
use strict; use warnings; use JSON::PP;
my $json=JSON::PP->new->canonical;
sub words {my ($n)=@_; return [[]] unless $n; return [map {my $w=$_;map {[@$w,$_]} 1..3} @{words($n-1)}]}
sub key {join '',@{$_[0]}}
if (@ARGV==1 && $ARGV[0] eq '--generate') {
    for my $n (0..5) { for my $w (@{words($n)}) {
        my $s='{'.join(',',@$w).'}'; print "Print[{$s,braidNeighbors[$s],positiveWordClass[$s]}];\n";
    }}
    exit 0;
}
die "usage: $0 output\n" unless @ARGV==1;
open my $f,'<',$ARGV[0] or die $!; my %rows;
while (<$f>) {
    tr/{}/[]/; my $r=$json->decode($_); my $k=key($r->[0]);
    die "duplicate row" if exists $rows{$k}; $rows{$k}=$r;
}
sub adjacent {
    my ($a,$b)=@_; my @d=grep {$a->[$_]!=$b->[$_]} 0..$#$a;
    if (@d==2) {my ($i,$j)=@d;return $j==$i+1 && $a->[$i]==$b->[$j] && $a->[$j]==$b->[$i] && abs($a->[$i]-$a->[$j])>=2}
    if (@d==3) {my ($i,$j,$k)=@d;return $j==$i+1 && $k==$j+1 && $a->[$i]==$a->[$k] && $b->[$i]==$b->[$k] && $a->[$i]==$b->[$j] && $b->[$i]==$a->[$j] && abs($a->[$i]-$a->[$j])==1}
    return 0;
}
sub root {my ($p,$i)=@_; $i=$p->[$i] while $p->[$i]!=$i; return $i}
my ($states,$edges,$classes,$diamonds,$max)=(0,0,0,0,0);
for my $n (0..5) {
    my $ws=words($n); my @p=0..$#$ws; my @adj=map {[]} @$ws;
    for my $i (0..$#$ws) {for my $j ($i+1..$#$ws) {
        next unless adjacent($ws->[$i],$ws->[$j]);
        $p[root(\@p,$i)]=root(\@p,$j); push @{$adj[$i]},$j;push @{$adj[$j]},$i;$edges++;
    }}
    my %groups; push @{$groups{root(\@p,$_)}},key($ws->[$_]) for 0..$#$ws;
    $classes+=keys %groups;
    for my $i (0..$#$ws) {
        my $k=key($ws->[$i]);my $r=$rows{$k} or die "missing row $k";
        my @got=sort map {key($_)} @{$r->[1]};my @want=sort map {key($ws->[$_])} @{$adj[$i]};
        die "neighbor mismatch $k" unless $json->encode(\@got) eq $json->encode(\@want);
        @got=sort map {key($_)} @{$r->[2]}; @want=sort @{$groups{root(\@p,$i)}};
        die "class mismatch $k" unless $json->encode(\@got) eq $json->encode(\@want);
        $max=@got if @got>$max; $states++;
        my %via;for my $j (@{$adj[$i]}) { $via{$_}++ for grep {$_!=$i} @{$adj[$j]} }
        $diamonds+=grep {$_>=2} values %via;
    }
}
die "row count mismatch" unless keys(%rows)==$states;
print $json->encode({states=>$states,neighbor_comparisons=>$states,class_comparisons=>$states,unique_components=>$classes,undirected_edges=>$edges,max_class_size=>$max,two_step_convergence=>$diamonds}),"\n";
