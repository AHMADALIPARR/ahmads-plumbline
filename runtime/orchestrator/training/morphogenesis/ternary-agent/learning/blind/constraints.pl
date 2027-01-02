#!/usr/bin/env perl
# Use qualified C3 affine equality to derive admissible digit intersections.
use strict;use warnings;use Affine qw(eliminate);
for my $base(2,3){for my $y(0..$base-1){
 my $mask=0;
 for my $d(0..$base-1){
  my $r=eliminate('exists','and',[[1,-$d,'eq'],[1,-$y,'eq'],[1,0,'ge'],[1,1-$base,'le']]);
  $mask|=1<<$d if $r->[0];
 }
 die "incorrect affine mask" unless $mask==(1<<$y);
 print "$base $y $mask\n";
}}
