# SPDX-License-Identifier: MIT
# Independent bounded affine reference for C3 virtual substitution.
package Affine;
use strict;
use warnings;
use Math::BigRat;
use Exporter 'import';
our @EXPORT_OK = qw(eliminate);
sub rat {
    my ($x)=@_;
    die "invalid rational\n" unless defined($x) && !ref($x) && $x =~ /\A-?(?:0|[1-9][0-9]{0,63})(?:\/[1-9][0-9]{0,63})?\z/;
    return Math::BigRat->new($x);
}
sub holds {
    my ($s,$r)=@_;
    return $s==0 if $r eq 'eq';
    return $s!=0 if $r eq 'ne';
    return $s<0 if $r eq 'lt';
    return $s<=0 if $r eq 'le';
    return $s>0 if $r eq 'gt';
    return $s>=0 if $r eq 'ge';
    die "invalid relation\n";
}
# Formula is one of AND/OR over 1..8 atoms, each [a,b,rel] means ax+b rel 0.
# Return truth and exact cell samples; no claim of general multivariate QE.
sub eliminate {
    my ($quant,$join,$atoms)=@_;
    die "invalid quantifier\n" unless defined($quant) && ($quant eq 'exists'||$quant eq 'forall');
    die "invalid join\n" unless defined($join) && ($join eq 'and'||$join eq 'or');
    die "invalid atom count\n" unless ref($atoms) eq 'ARRAY' && @$atoms>=1 && @$atoms<=8;
    my @parsed;
    my %roots;
    for my $atom (@$atoms) {
        die "invalid atom\n" unless ref($atom) eq 'ARRAY' && @$atom==3;
        my ($a,$b,$rel)=@$atom;
        die "invalid relation\n" unless defined($rel) && !ref($rel) && $rel =~ /\A(?:eq|ne|lt|le|gt|ge)\z/;
        ($a,$b)=(rat($a),rat($b));
        push @parsed,[$a,$b,$rel];
        if (!$a->is_zero) {
            my $root=-$b/$a;
            $roots{$root->bstr}=$root;
        }
    }
    my @r=sort {$a<=>$b} values %roots;
    my @samples;
    if (@r) {
        push @samples,$r[0]-1;
        for my $i (0..$#r) {
            push @samples,$r[$i];
            push @samples,($r[$i]+$r[$i+1])/2 if $i<$#r;
        }
        push @samples,$r[-1]+1;
    } else { @samples=(Math::BigRat->new(0)) }
    my @cells;
    my $yes=0;
    for my $x (@samples) {
        my $n=0;
        for my $atom (@parsed) {
            my ($a,$b,$rel)=@$atom;
            my $s=($a*$x+$b)<=>0;
            $n++ if holds($s,$rel);
        }
        my $valid=$join eq 'and' ? $n==@parsed : $n>0;
        $yes++ if $valid;
        push @cells,[$x->bstr,$valid?1:0];
    }
    return [$quant eq 'exists' ? ($yes>0?1:0) : ($yes==@samples?1:0),\@cells];
}
1;
