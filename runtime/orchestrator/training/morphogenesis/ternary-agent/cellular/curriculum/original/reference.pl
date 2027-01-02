#!/usr/bin/env perl
use strict;
use warnings;
use integer;
# Standalone reference; not a repository qualification or hardware claim.
sub T { my ($s,$a,$b)=@_; return $s == -1 ? $a : $s == 1 ? $b : $a == $b ? $a : 0; }
sub digits { my ($v,$k,$n)=@_; my @d; for (1..$n) { unshift @d,$v%$k; $v/=$k; } return @d; }
# Leaves are balanced Boolean constants; nodes select one bit position.
# Identical subtrees are eliminated; interned nodes are shared.
sub compile_table {
    my ($table,$arity,$intern)=@_;
    my $build; $build=sub {
        my ($offset,$size,$bit)=@_;
        return $table->[$offset] ? 1 : -1 if $size==1;
        my $a=$build->($offset,$size/2,$bit+1);
        my $b=$build->($offset+$size/2,$size/2,$bit+1);
        return $a if $a==$b;
        my $key=join(',', $bit,$a,$b);
        return $intern->{ids}{$key} //= do { push @{$intern->{nodes}},[$bit,$a,$b]; $#{$intern->{nodes}}+2 };
    };
    my $root=$build->(0,1<<$arity,0); undef $build; return $root;
}
sub run_expr {
    my ($root,$bits,$nodes)=@_; return $root if $root == -1 || $root == 1;
    my ($i,$a,$b)=@{$nodes->[$root-2]};
    # On Boolean rails, selecting one branch is equivalent to eager T.
    return T($bits->[$i], $bits->[$i]==-1 ? run_expr($a,$bits,$nodes) : -1,
        $bits->[$i]==1 ? run_expr($b,$bits,$nodes) : -1);
}
sub rails { return [map {$_ ? 1 : -1} digits($_[0],2,$_[1])]; }
sub check { die "FAIL: $_[1]\n" unless $_[0]; }
my ($binary,$ternary,$illegal,$reversible,$monotone)=(0,0,0,0,0);
for my $rule (0..255) {
    my @table=map { ($rule >> $_)&1 } 0..7;
    my $pool={nodes=>[],ids=>{}};
    my $r=compile_table(\@table,3,$pool);
    for my $i (0..7) { check(run_expr($r,rails($i,3),$pool->{nodes})==2*$table[$i]-1,"binary $rule $i"); ++$binary; }
}
my @cases=map { [digits($_,4,3)] } 0..63;
my @valid=map { my ($a,$b,$c)=@$_; ($a<3 && $b<3 && $c<3)?1:0 } @cases;
my @bits=map { rails($_,6) } 0..63;
for my $rule (0..2186) {
    my @d=reverse digits($rule,3,7);
    my (@hi,@lo);
    for my $i (0..63) { my $v=$valid[$i] ? $d[$cases[$i][0]+$cases[$i][1]+$cases[$i][2]] : 0; push @hi,($v>>1)&1; push @lo,$v&1; }
    my $pool={nodes=>[],ids=>{}};
    my @roots=map { compile_table($_,6,$pool) } (\@valid,\@hi,\@lo);
    for my $i (0..63) {
        my $v=run_expr($roots[0],$bits[$i],$pool->{nodes});
        check($v==2*$valid[$i]-1,"valid $rule $i");
        if (!$valid[$i]) { ++$illegal; next; }
        my $out=(run_expr($roots[1],$bits[$i],$pool->{nodes})+1)+(run_expr($roots[2],$bits[$i],$pool->{nodes})+1)/2;
        check($out==$d[$cases[$i][0]+$cases[$i][1]+$cases[$i][2]],"ternary $rule $i"); ++$ternary;
    }
}
sub leq { $_[0]==0 || $_[0]==$_[1] }
for my $i (0..26) { my @a=map {$_-1} digits($i,3,3); for my $j (0..26) { my @b=map {$_-1} digits($j,3,3); next unless leq($a[0],$b[0]) && leq($a[1],$b[1]) && leq($a[2],$b[2]); check(leq(T(@a),T(@b)),"information order"); ++$monotone; } }
# Reversibility on the paired state, not first-order dynamics.
my @f=(sub {($_[0]+$_[2])%3},sub {($_[0]+$_[1]+$_[2])%3},sub {(2*$_[0]+$_[1]+$_[2])%3},sub { (0,1,2,1,0,2,1)[$_[0]+$_[1]+$_[2]] });
for my $f (@f) { for my $p (0..26) { my @p=digits($p,3,3); for my $c (0..26) { my @c=digits($c,3,3); my @v=map {$f->($c[($_+2)%3],$c[$_],$c[($_+1)%3])} 0..2; my @n=map {($v[$_]-$p[$_]+3)%3} 0..2; my @back=map {($v[$_]-$n[$_]+3)%3} 0..2; check("@p" eq "@back","reverse"); ++$reversible; } } }
print "binary=$binary\nternary_totalistic=$ternary\nillegal_encodings=$illegal\ninformation_order=$monotone\npaired_reversible=$reversible\n";
