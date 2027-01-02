#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;
use warnings;
use Affine qw(eliminate);
# Candidate y must be a unique minimizer of affine E(t)=-4*b*t.
# All t in [-1,1] satisfy E(t)>=E(y); no other endpoint/trit is equal.
sub valid_energy {
  my ($b,$y)=@_;
  return 0 unless ($b==1||$b==-1) && ($y==1||$y==-1);
  my $universal=eliminate('forall','or',[[1,1,'lt'],[1,-1,'gt'],[-4*$b,4*$b*$y,'ge']]);
  # Strict comparison to the two other discrete states (and the affine
  # global bound above) establishes uniqueness on balanced trits.
  return $universal->[0] && -4*$b*$y < 0 && -4*$b*$y < 4*$b*$y;
}
my $key=0;
while (<>) {
  chomp;
  die "noncanonical row" unless /\A(\d+) (-1|1) ([0-8]) (-?\d+) (-1|1) (1|4) (-1|1)\z/;
  my ($k,$c,$n,$raw,$b,$mask,$y)=($1,$2,$3,$4,$5,$6,$7);
  die "bad ordered key" unless $k==$key++ && $k<512;
  my $actual_n=0; $actual_n+=($k>>$_)&1 for 1..8;
  my $actual_c=2*($k&1)-1;
  die "bad state" unless $c==$actual_c && $n==$actual_n && $raw==2-(2*$n-6+($c+1)/2)**2 && $raw*$b>0 && $mask==($y==1?4:1);
  die "nonminimum accepted" unless valid_energy($b,$y);
  die "opposite incorrectly admitted" if valid_energy($b,-$y);
  print "$k $c $n $raw $b $mask $y\n";
}
die "incomplete table" unless $key==512;
