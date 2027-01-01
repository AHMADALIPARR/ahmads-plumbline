#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 AHMADALIPARR
use strict;use warnings;
use FindBin qw($Bin);
use lib "$Bin/../lib";
use QLambda::Multiway qw(explore frontier);
use JSON::PP;
my $j=JSON::PP->new->canonical->ascii->max_depth(64);
sub reject { print STDERR "$_[0]\n"; exit $_[1] }
reject('usage: perl bin/multiway.pl explore|frontier < canonical-input.json',2)
    unless @ARGV==1 && $ARGV[0]=~/\A(?:explore|frontier)\z/;
binmode STDIN,':raw';binmode STDOUT,':raw';
my $raw='';
while (length($raw)<=65536) {
    my $n=read(STDIN,my $buf,4096);
    reject('read error',2) unless defined $n;last if !$n;$raw.=$buf;
}
reject('input exceeds 65536 bytes',2) if length($raw)>65536;
$raw=~s/\n\z//;
my $obj=eval {$j->decode($raw)};
reject('invalid or noncanonical JSON',2) if $@ || ref($obj) ne 'HASH' || $j->encode($obj) ne $raw;
reject('expected exactly budget, graph, rules',2) unless join(',',sort keys %$obj) eq 'budget,graph,rules';
reject('explicit budget required',2) unless ref($obj->{budget}) eq 'HASH';
my $result=eval {$ARGV[0] eq 'explore'
    ? explore($obj->{graph},$obj->{rules},$obj->{budget})
    : frontier($obj->{graph},$obj->{rules},$obj->{budget})};
if ($@) { my $err=$@;chomp $err;reject($err,$err=~/^LIMIT:/?3:2) }
print $j->encode({schema=>'plumbline-multiway-v1',status=>'UNADMITTED',result=>$result}),"\n";
exit($result->{complete}?0:3);
