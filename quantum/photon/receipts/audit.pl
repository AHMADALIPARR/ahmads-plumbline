#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;use warnings;
use Math::BigRat;use Digest::SHA qw(sha256_hex);
# Evidence accounting, NOT a measurement of thermodynamic entropy or plasma stability.
die "usage: audit.pl REPOSITORY CERT.tsv DEVELOPMENT_BATCH_DIR...\n" unless @ARGV>=3;
my($repo,$certfile,@dirs)=@ARGV;
sub check {die "REJECT: $_[1]\n" unless $_[0]}
sub rows {my($p)=@_;open my $f,'<:raw',$p or die "REJECT: $p: $!\n";my @a;while(<$f>){chomp;push @a,[split /\t/,$_,-1]}close $f;return @a}
sub sha {my $p=shift;open my $f,'<:raw',$p or die $!;return Digest::SHA->new(256)->addfile($f)->hexdigest}
sub num {my $s=shift;check($s=~/\A-?\d+(?:\.\d+)?\z/,"non-decimal $s");return Math::BigRat->new($s)}
sub integer {my $s=shift;check($s=~/\A(?:0|[1-9]\d*)\z/,"invalid integer $s");return $s}
sub sum0 {Math::BigRat->new(0)}
sub dec {my $x=shift;return $x->as_float(16)->bstr}
my %cert;
for my $r(rows($certfile)){check(@$r==3,"certification shape");my ($run,$lo,$hi)=map {integer($_)} @$r;check($lo<=$hi,"certification interval");push @{$cert{$run}},[$lo,$hi]}
sub good {my($run,$lumi)=@_;return scalar grep {$_->[0]<=$lumi&&$lumi<=$_->[1]} @{$cert{$run}//[]}}
my(%index,%reserved,%dev,%seen,%files,%totals);
for my $kind(qw(CMS30554 CMS34121)){
 my $p=$kind eq 'CMS30554'?'evidence/photon/cms30554-index.tsv':'evidence/photon/validation/cms34121-index.tsv';
 my @r=rows("$repo/$p");shift @r;
 for(@r){check(@$_==3,"index shape");my($u,$crc,$bytes)=@$_;$u=~s{^root://eospublic.cern.ch//}{https://opendata.cern.ch/};
  check($u=~m{\Ahttps://opendata\.cern\.ch/eos/opendata/}&&$crc=~/\Aadler32:[0-9a-f]{8}\z/&&integer($bytes)>0,"source identity");
  check(!exists $index{$u},"duplicate file index");$index{$u}=[$kind,$crc,$bytes]}
}
for my $p(qw(batches.tsv development-extension.tsv)){
 my @r=rows("$repo/evidence/photon/validation/$p");shift @r;
 for(@r){my($ds,$split,$url)=@$_;$url=~s{^root://eospublic.cern.ch//}{https://opendata.cern.ch/};
  check(exists $index{$url}&&$index{$url}[0] eq $ds,"assignment index");
  if($split eq 'heldout'){$reserved{$url}=1}else{check($split eq 'development',"split");$dev{$url}=1}}
}
my %new;
if(defined $ENV{PHOTON_EXTENSION_MANIFEST}){
 for my $r(rows($ENV{PHOTON_EXTENSION_MANIFEST})){
  check(@$r==3,"extension source record");my($u,$crc,$size)=@$r;
  $u=~s{^root://eospublic.cern.ch//}{https://opendata.cern.ch/};
  check(!exists $reserved{$u}&&!exists $dev{$u}&&exists $index{$u}&&$index{$u}[1] eq $crc&&$index{$u}[2] eq $size,"extension assignment");
  check(!$new{$u}++,"duplicate extension");
 }
}

my $tiny=Math::BigRat->new('1/2000000000000');my $tol=Math::BigRat->new('1/1000000000');my $delta=Math::BigRat->new('1/50');
sub poly {my $x=shift;return $x*$x+$x-1}
# r satisfies r^2+r=1; the polynomial increases on [−0.02,1.02].
sub side {my $q=shift;return -1 if poly($q+$delta)<=0;return 1 if poly($q-$delta)>=0;return 0}
my @summary_header=qw(dataset split file tree_entries scanned certified_or_mc triggered paired selected file_bytes_read https_range_bytes);
my @event_header=qw(dataset split file entry run lumi event pt1_GeV eta1 phi1_rad energyErr1_GeV pt2_GeV eta2 phi2_rad energyErr2_GeV cut1 cut2 genWeight root_mass_GeV root_pt_ratio trigger85 iso1 iso2);
sub header {my($got,$exp)=@_;check(join("\t",@$got) eq join("\t",@$exp),"header mismatch")}
print "dataset\tfile\tscanned\tlumi_reject\ttrigger_reject\tpair_reject\tmass_reject\tselected\tentry_receipts\twhole_root_checksum\tselected_sha256\tprimary_hits\tboundary_ambiguous\n";
for my $dir(sort @dirs){
 my @s=rows("$dir/summary.tsv");check(@s==2,"summary arity");header($s[0],\@summary_header);
 my($ds,$split,$url,$tree,$scanned,$c,$t,$p,$n,$read,$range)=@{$s[1]};
 check(@{$s[1]}==11&&$split eq 'development'&&!$reserved{$url},"heldout/nondevelopment forbidden");
 check(exists $index{$url}&&$index{$url}[0] eq $ds,"unrecognized source");
 check($dev{$url}||$new{$url},"unfrozen extension");
 check(!$files{$url}++,"duplicated source");
 for($tree,$scanned,$c,$t,$p,$n,$read,$range){integer($_)}
 check($scanned==($tree<50000?$tree:50000)&&$scanned>0&&$scanned>=$c&&$c>=$t&&$t>=$p&&$p>=$n&&$range<=128*1024*1024,"count/budget invariant");
 check($ds ne 'CMS34121'||$c==$scanned,"MC certification count");
 my @drop=($scanned-$c,$c-$t,$t-$p,$p-$n,$n);
 check($drop[0]+$drop[1]+$drop[2]+$drop[3]+$drop[4]==$scanned,"count conservation");
 my @e=rows("$dir/events.tsv");header(shift @e,\@event_header);check(@e==$n,"selected count mismatch");
 my(%selected,$hits,$ambig);$hits=$ambig=0;
 my $stats=($totals{$ds}//={scanned=>0,selected=>0,cert=>0,triggered=>0,paired=>0,range=>0,hits=>0,ambiguous=>0,positive=>sum0(),negative=>sum0(),signed=>sum0(),target=>sum0(),sq=>sum0(),receipt_files=>0,files=>0});
 $stats->{scanned}+=$scanned;$stats->{selected}+=$n;$stats->{cert}+=$c;$stats->{triggered}+=$t;$stats->{paired}+=$p;$stats->{range}+=$range;$stats->{files}++;
 for my $r(@e){
  check(@$r==23&&$r->[0] eq $ds&&$r->[1] eq $split&&$r->[2] eq $url,"selected source mismatch");
  my($entry,$run,$lumi,$event)=map {integer($_)} @$r[3..6];
  check($entry<$scanned&&!exists $selected{$entry},"selected entry duplicate/bound");
  my $key=join(':',$ds,$run,$lumi,$event);check(!$seen{$key}++,"duplicate selected event identity");
  check($ds ne 'CMS30554'||good($run,$lumi),"uncertified selected collision");
  my ($pt1,$eta1,$phi1,$err1,$pt2,$eta2,$phi2,$err2,$cut1,$cut2,$w,$m,$ratio)=map {num($_)} @$r[7..19];
  check($pt1>=$pt2&&$pt2>=75&&abs($eta1)<Math::BigRat->new('2.5')&&abs($eta2)<Math::BigRat->new('2.5'),"photon selection");
  for my $eta($eta1,$eta2){check(!(abs($eta)>Math::BigRat->new('1.4442')&&abs($eta)<Math::BigRat->new('1.566')),"ECAL gap")}
  check($err1>=0&&$err2>=0&&$cut1>=2&&$cut2>=2&&$m>=150&&$m<500&&$w!=0&&($ds ne 'CMS30554'||$w==1),"mass/ID/weight contract");
  my $q=$pt2/$pt1;check(abs($q-$ratio)<=$tol,"ratio disagreement");
  # Fixed decimal export rounding enclosure, not detector uncertainty.
  my ($lo,$hi)=(($pt2-$tiny)/($pt1+$tiny),($pt2+$tiny)/($pt1-$tiny));
  my ($cl,$ch)=(side($lo),side($hi));
  if($cl!=$ch){$ambig++}elsif($cl==0){$hits++;$stats->{target}+=$w}
  $stats->{signed}+=$w;$stats->{sq}+=$w*$w;
  if($w>0){$stats->{positive}+=$w}else{$stats->{negative}-=$w}
  $selected{$entry}=[$run,$lumi,$event,$r->[18]];
 }
 my $receipt='UNAVAILABLE_HISTORICAL_SELECTED_ONLY';
 if(-f "$dir/receipts.tsv"){
  my @r=rows("$dir/receipts.tsv");header(shift @r,[qw(entry run lumi event certified trigger passing_photons mass_GeV result)]);
  check(@r==$scanned,"receipt count");my (%ids,%counts);
  for my $i(0..$#r){
   my($entry,$run,$lumi,$event,$certed,$trigger,$photons,$mass,$status)=@{$r[$i]};
   check(@{$r[$i]}==9&&integer($entry)==$i,"receipt order");integer($run);integer($lumi);integer($event);
   check(!$ids{join(':',$run,$lumi,$event)}++,"duplicate scanned ID");
   my $cert_ok=$ds eq 'CMS34121'||good($run,$lumi);check($certed eq ($cert_ok?'1':'0'),"receipt lumi mask");
   my $want;
   if(!$cert_ok){check($trigger eq 'NA'&&$photons eq 'NA'&&$mass eq 'NA',"unread lumi fields");$want='LUMI_REJECT'}
   elsif($trigger eq '0'){check($photons eq 'NA'&&$mass eq 'NA',"unread trigger fields");$want='TRIGGER_REJECT'}
   else{
    check($trigger eq '1',"trigger code");
    if(integer($photons)<2){check($mass eq 'NA',"unread pair mass");$want='PAIR_REJECT'}
    elsif($mass eq 'NA'||num($mass)<150||num($mass)>=500){$want='MASS_REJECT'}
    else{$want='SELECTED'}
   }
   check($want eq $status,"receipt classification");
   if($status eq 'SELECTED'){my $x=delete $selected{$entry};check(defined $x&&join(':',@$x) eq join(':',$run,$lumi,$event,$mass),"selected receipt binding")}
   else{check(!exists $selected{$entry},"rejected entry selected")}
   $counts{$status}++;
  }
  for my $i(0..4){my @labels=qw(LUMI_REJECT TRIGGER_REJECT PAIR_REJECT MASS_REJECT SELECTED);check(($counts{$labels[$i]}//0)==$drop[$i],"receipt class conservation")}
  check(!%selected,"missing selected receipts");$receipt='PASS_ALL_'.$scanned;$stats->{receipt_files}++;
 }else{check($dev{$url},"new acquisition missing full entry receipts")}
 # HTTPS range reads validate the transport ranges, not full-file Adler-32.
 my $crc_status='PUBLISHED_METADATA_ONLY';
 $stats->{hits}+=$hits;$stats->{ambiguous}+=$ambig;
 print join("\t",$ds,$url,$scanned,@drop,$receipt,$crc_status,sha("$dir/events.tsv"),$hits,$ambig),"\n";
}
for my $ds(sort keys %totals){
 my $s=$totals{$ds};check($s->{signed}==$s->{positive}-$s->{negative},"signed weight conservation");
 check($s->{scanned}>=$s->{cert}&&$s->{cert}>=$s->{triggered}&&$s->{triggered}>=$s->{paired}&&$s->{paired}>=$s->{selected},"collective count reconciliation");
 print join("\t",'TOTAL',$ds,map {$_.'='.$s->{$_}} qw(files scanned cert triggered paired selected hits ambiguous receipt_files range)),"\n";
 print join("\t",'SIGNED_WEIGHTS',$ds,'exact_sum='.$s->{signed}->bstr,'positive='.$s->{positive}->bstr,'negative_abs='.$s->{negative}->bstr,'target_sum='.$s->{target}->bstr,'target_fraction='.($s->{signed}!=0?dec($s->{target}/$s->{signed}):'UNAVAILABLE'),'effective_n='.($s->{sq}!=0?dec($s->{signed}*$s->{signed}/$s->{sq}):'UNAVAILABLE')),"\n";
}
print "COLLECTIVE_GATE\tPASS_SELECTED_DEVELOPMENT_ID_UNIQUENESS_AND_COUNT_RECONCILIATION\n";
print "PHYSICAL_ENTROPY\tNOT_MEASURED\nPHYSICAL_PLASMA\tNOT_MEASURED\nPHYSICAL_SIGNIFICANCE\tWITHHELD_FULL_BACKGROUND_AND_NUISANCE_MODEL\nHOLDOUT\tNOT_ACCESSED\n";
