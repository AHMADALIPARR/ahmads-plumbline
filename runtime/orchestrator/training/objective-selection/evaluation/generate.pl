#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict; use warnings; use Digest::SHA qw(sha256);
my ($seed,$prior,$plan,$holdout)=@ARGV;
die "seed must be 1..32\n" unless defined $holdout && $seed =~ /\A[1-9][0-9]*\z/ && $seed<=32;
open my $in,'<',$prior or die $!; my @p;
while (<$in>) { chomp; my @f=split /\t/; die "prior row" unless @f==5 && $f[1]=~/\A\d+\z/ && $f[1]<=255 && $f[2]=~/\A00[01]{14}\z/; push @p,[$f[1],$f[2]] }
die "prior length" unless @p==34;
my $counter=0;
sub draw { my($n)=@_; die "range" unless $n>0; my $limit=4294967296-(4294967296 % $n); while(1){my $x=unpack('N',sha256("PLUMBLINE-OBJECTIVE-ROBUSTNESS-V1:$seed:".$counter++));return $x % $n if $x<$limit} }
open my $out,'>',$plan or die $!; my (%used,%rules);
for my $ep (0..47) {
  for my $i (0..7) {
    my($rule,$initial)=@{$p[draw(scalar @p)]};
    if ($i>0) { $rule=draw(256) if $i==1; do {$initial=sprintf('%016b',32768+draw(16384))} while $used{$initial}++; }
    $rules{$rule}=1;
    print $out join("\t",$ep,$rule,$initial,10000*(1+draw(5)),draw(100)),"\n";
  }
}
close $out or die $!;
open my $h,'>',$holdout or die $!;
for my $rule (sort {$a<=>$b} keys %rules) {
  my $x=draw(16384); my $y=draw(16383); $y++ if $y>=$x;
  print $h join("\t",$rule,sprintf('%016b',49152+$_)),"\n" for ($x,$y);
}
close $h or die $!;
