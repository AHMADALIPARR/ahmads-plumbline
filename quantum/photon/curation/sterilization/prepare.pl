#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;use warnings;use Digest::SHA qw(sha256_hex);
my($repo,$out,@dirs)=@ARGV;die "usage: prepare.pl REPO NEW_OUTDIR BATCH..." unless @ARGV>=3;mkdir $out or die $!;
sub rows{my $p=shift;open my $f,'<:raw',$p or die $!;my @a;while(<$f>){chomp;push @a,$_}close $f;@a}
sub sha{my $p=shift;open my $f,'<:raw',$p or die $!;Digest::SHA->new(256)->addfile($f)->hexdigest}
sub check{die "REJECT: $_[1]\n" unless $_[0]}
my (%idx,%reserved,%allowed);
for my $ds(qw(CMS30554 CMS34121)){
 my $p=$ds eq 'CMS30554'?'evidence/photon/cms30554-index.tsv':'evidence/photon/validation/cms34121-index.tsv';
 my @r=rows("$repo/$p");shift @r;
 for(@r){my($u,$a,$n)=split /\t/;$u=~s{^root://eospublic.cern.ch//}{https://opendata.cern.ch/};$idx{$u}=[$ds,$a,$n]}
}
for my $p(qw(batches.tsv development-extension.tsv)){
 my @r=rows("$repo/evidence/photon/validation/$p");shift @r;
 for(@r){my($ds,$split,$u,$ad,$n)=split /\t/;$u=~s{^root://eospublic.cern.ch//}{https://opendata.cern.ch/};check(exists $idx{$u}&&join("\t",@{$idx{$u}}) eq join("\t",$ds,$ad,$n),'index mismatch');if($split eq 'heldout'){$reserved{$u}=1}else{$allowed{$u}=1}}
}
# The previously frozen additional file is explicit, not selected by outcome.
my $new='https://opendata.cern.ch/eos/opendata/cms/Run2016H/DoubleEG/NANOAOD/UL2016_MiniAODv2_NanoAODv9-v1/260000/03134293-A338-1B48-B693-08C3F6B6CEE8.root';
check(exists $idx{$new}&&!$reserved{$new}&&!$allowed{$new},'extension identity');$allowed{$new}=1;
open my $s,'>',"$out/sources.tsv" or die $!;open my $r,'>',"$out/reference.tsv" or die $!;open my $c,'>',"$out/candidates.tsv" or die $!;
my %seen;
for my $b(sort @dirs){
 my @sum=rows("$b/summary.tsv");check(@sum==2,'summary arity');my($ds,$split,$u,$tree,$n,$cert,$trig,$pair,$sel,$read,$range)=split /\t/,$sum[1];
 check($split eq 'development'&&$allowed{$u}&&!$reserved{$u}&&!$seen{$u}++&&$idx{$u}[0] eq $ds,'dataset assignment');
 my $doi=$ds eq 'CMS30554'?'10.7483/OPENDATA.CMS.NNTS.OX28':'10.7483/OPENDATA.CMS.TXRO.K16E';
 my @events=rows("$b/events.tsv");shift @events;my @h=rows("$b/haskell.tsv");shift @h;my @cpp=rows("$b/cpp.tsv");shift @cpp;
 check(@events==$sel&&@h==$sel&&@cpp==$sel,'row counts');
 my $receipt='NA';if(-f "$b/receipts.tsv"){$receipt=sha("$b/receipts.tsv");check($u eq $new,'unexpected receipt file');open my $outf,'>:raw',"$out/receipts.tsv" or die $!;open my $in,'<:raw',"$b/receipts.tsv" or die $!;while(read($in,my $buf,65536)){print $outf $buf}close $outf;close $in}
 print $s join("\t",$ds,$doi,$u,@{$idx{$u}}[1,2],$tree,$n,$cert,$trig,$pair,$sel,$range,sha("$b/events.tsv"),sha("$b/haskell.tsv"),sha("$b/cpp.tsv"),$receipt),"\n";
 for my $i(0..$#events){
  my @a=split /\t/,$events[$i],-1;my @h=split /\t/,$h[$i],-1;my @p=split /\t/,$cpp[$i],-1;
  check(@a==23&&@h==12&&@p==7&&$a[0] eq $ds&&$a[1] eq $split&&$a[2] eq $u&&$a[4] eq $h[0]&&$a[6] eq $h[1]&&$h[0] eq $p[0]&&$h[1] eq $p[1],'native identity');
  print $c $events[$i],"\n";
  print $r join("\t",@a[0,2,3,4,5,6],sha256_hex($events[$i]),@h[2,8,9,10,11],@p[2,3,4,5,6]),"\n";
 }
}
check(keys(%seen)==11,'missing source');close $s;close $r;close $c;
