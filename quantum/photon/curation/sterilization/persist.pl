#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;use warnings;use JSON::PP;use MIME::Base64;use Digest::SHA qw(sha256_hex);
my($base,$out)=@ARGV;die "usage: persist.pl OUT MEMORY" unless @ARGV==2;
sub readf{open my $f,"<:raw",$_[0] or die $!;local $/;<$f>}
sub writef{open my $f,">:raw",$_[0] or die $!;print $f $_[1];close $f}
my $j=JSON::PP->new->canonical->ascii;my $bin=readf("$base/admitted/observations.bin");my $typed=readf("$base/admitted/typed-records.tsv");my $qualified=readf("$base/admitted/qualified.tsv");
my @q=split /\n/,$qualified;my($meas)=grep{/^1\t/}@q;my($sim)=grep{/^2\t/}@q;die "missing types" unless $meas&&$sim;
my @ids=map {"PHOTON_".uc((split /\t/,$_)[-1])}($meas,$sim);
writef("$out/graph.json",$j->encode({typed_records=>$typed,qualification=>"DEVELOPMENT_KINEMATICS_ONLY"})."\n");
writef("$out/controller.json",$j->encode({sha256=>sha256_hex($bin),binary=>encode_base64($bin,"")})."\n");
writef("$out/lineage.json",$j->encode({qualified=>$qualified,measured_count=>46,simulated_count=>2318,full_receipt_count=>50000,historical_rejection_ids=>"UNAVAILABLE",source_manifest=>sha256_hex(readf("$base/input/sources.tsv")),policy=>sha256_hex(readf("$base/input/policy.tsv"))})."\n");
my $f="";for my $i(0..1){$f.="SEED\t$ids[$i]\nRULE\tPHOTON_RULE_$i\tPHOTON_KINEMATICS_$i\t$ids[$i]\n"}
$f.="HYP\tBIO_COMMIT_REQUEST\nACTION\tBIO_COMMIT\tBIO_COMMIT_REQUEST\t0\nCHECKPOINT\tBIO_LOCAL\n";
writef("$out/qa-fixture.tsv",$f);writef("$out/last.txt","$ids[-1]\n");
