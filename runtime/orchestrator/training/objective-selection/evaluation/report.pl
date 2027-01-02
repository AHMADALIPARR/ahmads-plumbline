#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict; use warnings;
my($root)=@ARGV; die "usage: report.pl OUTPUT\n" unless defined $root;
sub rows {my($p)=@_;open my $f,'<',$p or die "$p: $!";my @r;while(<$f>){chomp;push @r,[split /\t/,$_,-1]}close $f;return @r}
sub openout {my($name)=@_;open my $f,">","$root/$name" or die $!;return $f}
sub emit {my($f,@v)=@_;print $f join("\t",@v),"\n" or die $!}
sub entries {my($p)=@_;my @r=rows($p);my %seen;for(@r){die "bad row $p" unless @$_==3 && $_->[0]=~/\A\d+\z/ && $_->[0]<=255 && $_->[1]=~/\A11[01]{14}\z/ && $_->[2]=~/\A[01?]{16}\z/ && !$seen{join(':',@$_[0,1])}++}return @r}
my @lanes=qw(uniform fixed knowledge);
my $seedout=openout('seed-metrics.tsv');
emit($seedout,qw(seed lane selected new redundant_prior abstained budget_spent refill final_budget valid_decisions correct_cells wrong_cells abstained_cells heldout_trajectories));
my $traj=openout('trajectory-metrics.tsv');emit($traj,qw(seed trajectory lane correct wrong abstained));
my $timing=openout('timings.tsv');emit($timing,qw(seed pass measurement ns));
my(@all,%diff,%tw,%total,%seenplan);
my $sign=sub{$_[0]>0?'wins':$_[0]<0?'losses':'ties'};
for my $seed (1..32) {
 my $s=sprintf('%02d',$seed); my $a="$root/first-$s";my $b="$root/fresh-$s";
 system('cmp',"$a/canonical.sha256","$b/canonical.sha256")==0 or die "canonical $seed";
 my @manifest=rows("$a/canonical.sha256");die 'manifest count' unless @manifest==25;
 my @plan=rows("$a/objective-plan.tsv");die 'plan count' unless @plan==384;
 my $ph=join("\n",map {join("\t",@$_)} @plan);die 'duplicate plan' if $seenplan{$ph}++;
 my @prior=rows("$a/prior/recalled.tsv");my %train=map {join(':',@$_[1,2])=>1} (@prior,@plan);
 my @ref=entries("$a/holdout-ref.tsv");my $n=@ref; die 'empty reference' unless $n;
 for(@ref){die "leakage or nonbinary reference" if $train{join(':',@$_[0,1])} || $_->[2]=~/\?/}
 my @metrics=rows("$a/metrics.tsv");shift @metrics;die 'lane count' unless @metrics==3;
 my %per;
 for my $i (0..2) {
  my $lane=$lanes[$i];my @m=@{$metrics[$i]};die 'lane metrics' unless @m==12 && $m[0] eq $lane && $m[5]>0 && $m[8]==48;
  my @pred=entries("$a/$lane/restore/predictions.tsv");die 'count mismatch' unless @pred==$n;
  my ($c,$w,$u)=(0,0,0);
  for my $j (0..$#ref){
   my($r,$p)=($ref[$j],$pred[$j]);die 'key mismatch' unless $r->[0] eq $p->[0] && $r->[1] eq $p->[1];
   my($cc,$ww,$uu)=(0,0,0);
   for my $k (0..15){my $x=substr($p->[2],$k,1);if($x eq '?'){$uu++}elsif($x eq substr($r->[2],$k,1)){$cc++}else{$ww++}}
   $c+=$cc;$w+=$ww;$u+=$uu;$per{$lane}[$j]=$cc;
   emit($traj,$seed,$j+1,$lane,$cc,$ww,$uu);
  }
  die 'integrity mismatch' unless $c==$m[9] && $w==$m[10] && $u==$m[11] && $c+$w+$u==16*$n;
  emit($seedout,$seed,@m,$n);for my $k (1..11){$total{$lane}[$k]+=$m[$k]}
  $total{$lane}[12]+=$n;
  $per{"$lane-coverage"}=100*$c/(16*$n);
  $per{"$lane-yield"}=1000*$c/$m[5];
  $per{"$lane-discovery"}=1000*$m[2]/$m[5];
 }
 for my $other(qw(uniform fixed)){
  for my $metric(qw(coverage yield discovery)){
   push @{$diff{"$other:$metric"}},$per{"knowledge-$metric"}-$per{"$other-$metric"};
  }
  for my $j (0..$#ref){$tw{$other}{$sign->($per{knowledge}[$j]-$per{$other}[$j])}++}
 }
 for my $pass(qw(first fresh)){
  my @t=rows("$root/$pass-$s/timing.tsv");die 'timing rows' unless @t==7;
  for(@t){die 'timing invalid' unless @$_==2 && $_->[1]=~/\A[0-9]+\z/ && $_->[1]>0;emit($timing,$seed,$pass,@$_)}
 }
}
close $_ or die $! for ($seedout,$traj,$timing);
my $agg=openout('aggregate.tsv');emit($agg,qw(lane selected new redundant_prior abstained budget_spent refill final_budget valid_decisions correct_cells wrong_cells abstained_cells trajectories coverage_pct correct_per_1000));
for my $lane (@lanes){my @m=@{$total{$lane}};emit($agg,$lane,@m[1..12],sprintf('%.6f',100*$m[9]/(16*$m[12])),sprintf('%.6f',1000*$m[9]/$m[5]))}
close $agg or die $!;
my $pair=openout('paired.tsv');emit($pair,qw(contrast metric seeds mean_delta se ci95_low ci95_high seed_wins seed_ties seed_losses worst_seed worst_delta best_seed best_delta));
my $tr=openout('paired-trajectories.tsv');emit($tr,qw(contrast wins ties losses));
for my $other (qw(uniform fixed)){
 for my $metric(qw(coverage yield discovery)){
  my @v=@{$diff{"$other:$metric"}}; die "seed count" unless @v==32;
  my $mean=0;$mean+=$_ for @v;$mean/=32;my $ss=0;$ss+=($_-$mean)**2 for @v;
  my $se=sqrt($ss/(31*32));my %counts; $counts{$sign->($_)}++ for @v;
  my ($lo,$hi)=(0,0); for my $j (1..$#v){$lo=$j if $v[$j]<$v[$lo];$hi=$j if $v[$j]>$v[$hi]}
  emit($pair,"knowledge-$other",$metric,32,map({sprintf('%.9f',$_)} ($mean,$se,$mean-2.039513446*$se,$mean+2.039513446*$se)),map({$counts{$_}//0} qw(wins ties losses)),$lo+1,sprintf("%.9f",$v[$lo]),$hi+1,sprintf("%.9f",$v[$hi]));
 }
 emit($tr,"knowledge-$other",map({$tw{$other}{$_}//0} qw(wins ties losses)));
}
close $_ or die $! for ($pair,$tr);
