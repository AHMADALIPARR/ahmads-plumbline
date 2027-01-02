#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;use warnings;
my($plan,$trace,$out)=@ARGV;die "usage" unless defined $out;
open my $p,'<',$plan or die $!;my %case;my $count=0;
while(<$p>){chomp;my @a=split / /;my($id,$n,$j,$e,$s)=splice @a,0,5;die "plan" unless $id==++$count;my @x=splice @a,0,$n;my @m=splice @a,0,$n;my @b=splice @a,0,$n;my @edges=splice @a,0,2*$e;my @order=splice @a,0,$s;die "plan shape" unless @a==$s; $case{$id}=[$n,$j,$s,join(',',@x),\@m,\@b,\@edges,\@order,\@a]}
close $p;die 'case count' unless $count==146;
sub negate {join(',',map{0-$_}split /,/,shift)}
sub mirror_mask {my $v=shift;return ($v&1)*4+($v&2)+int(($v&4)/4)}
sub energy {my($c,$lane,$flip,$x)=@_;my @x=split /,/,$x;my($n,$j,undef,undef,$m,$b,$edges)=@$c;my $z=0;for my $i (0..$n-1){$z+=(16-2*$m->[$i])*$x[$i]**2-4*(1-2*$flip)*$b->[$i]*$x[$i]}if($lane==2){for(my $i=0;$i<@$edges;$i+=2){$z-=$j*$x[$edges->[$i]]*$x[$edges->[$i+1]]}}return $z}
open my $f,'<',$trace or die $!;my(%normal,%last,%final,%stats,%mirrors,%j0);
my $rows=0;my $checks=0;my $sync;
open my $finalout,'>',"$out/final.tsv" or die $!;
while(<$f>){
 chomp;my @a=split / /;die "trace shape" unless @a==14;
 my($id,$lane,$flip,$step,$site,$u,$mask,$status,$old,$new,$before,$after,$pre,$post)=@a;
 die "id" unless exists $case{$id}&&$lane>=0&&$lane<=2&&($flip==0||$flip==1);
 my $c=$case{$id};my($n,$j,$s,$x,undef,undef,undef,$order,$draw) = @$c;
 die "schedule" unless $step>=0&&$step<$s&&$site==$order->[$step]&&$u==($flip?5-$draw->[$step]:$draw->[$step]);
 my $chain=join(':',$id,$lane,$flip);my $k=join(':',$id,$lane,$step);
 my @a0=split /,/,$pre;my @a1=split /,/,$post;
 die "trit" unless @a0==$n&&@a1==$n&&!grep {$_!~/\A(?:-1|0|1)\z/} (@a0,@a1);
 if($step==0){die "duplicate initial or invalid initial" if exists $last{$chain}||$pre ne ($flip?negate($x):$x)}
 else{die "chain mismatch" unless exists $last{$chain}&&$last{$chain}[0]+1==$step&&$last{$chain}[1] eq $pre}
 die "site update" unless $old==$a0[$site]&&$new==$a1[$site];$a0[$site]=$new;die "nonlocal change" unless join(',',@a0) eq $post;
 die "energy mismatch" unless energy($c,$lane,$flip,$pre)==$before&&energy($c,$lane,$flip,$post)==$after&&$after<=$before;
 my @es;for my $q(-1..1){my @candidate=split /,/,$pre;$candidate[$site]=$q;push @es,energy($c,$lane,$flip,join(',',@candidate))}
 my $min=(sort{$a<=>$b}@es)[0];my @mn=grep {$es[$_+1]==$min}(-1..1);my $expected_mask=0;$expected_mask+=2**($_+1) for @mn;
 my $expected_status=@mn==1?1:$lane==0?0:2;my $expected_new=$expected_status?$mn[$u%@mn]:$old;
 die "policy" unless $mask==$expected_mask&&$status==$expected_status&&$new==$expected_new;
 if(!$flip){
  die 'duplicate row' if exists $normal{$k};$normal{$k}=\@a;
  my $s0=$stats{$lane}//={};
  $s0->{rows}++;$s0->{changes}++ if $old!=$new;$s0->{ties}++ if @mn!=1;
  $s0->{holds}++ if $status==0;$s0->{nonminimum}++ if $status==0&&!grep {$_==$old}@mn;
  $s0->{decreases}++ if $after<$before;$s0->{drop}+=$before-$after;
  if($lane==1&&$j==0){$j0{"$id:$step"}=join(' ',@a[3..13])}
  if($lane==2&&$j==0){die 'zero coupling mismatch' unless delete($j0{"$id:$step"}) eq join(' ',@a[3..13]);$s0->{zero_parity}++}
 }else{
  my $r=delete $normal{$k} or die 'missing original mirror';
  die 'inversion mismatch' unless $u==5-$r->[5]&&$mask==mirror_mask($r->[6])&&$status==$r->[7]&&$old==-$r->[8]&&$new==-$r->[9]&&$before==$r->[10]&&$after==$r->[11]&&$pre eq negate($r->[12])&&$post eq negate($r->[13]);
  $checks++;
 }
 $last{$chain}=[$step,$post];$rows++;
 if($step==$s-1){print $finalout join("\t",$id,$lane,$flip,$post,$after),"\n";$final{$chain}=$post;
   if(!$flip){my $s0=$stats{$lane};$s0->{neutral}+=scalar grep {$_==0}@a1;$s0->{cells}+=@a1}}
}
close $f;close $finalout;
die 'incomplete history' unless $rows==16656&&$checks*2==$rows&&!%normal&&!%j0&&keys(%final)==146*6;
my($p1,$p2)=(0,0);for my $id(1..146){$p1++ if $final{"$id:0:0"} ne $final{"$id:1:0"};$p2++ if $final{"$id:1:0"} ne $final{"$id:2:0"}}
open my $q,'>',"$out/summary.tsv" or die $!;
print $q join("\t",qw(lane transitions state_changes ties abstentions nonminimum_holds strict_decreases total_energy_drop final_neutral final_cells zero_coupling_parity)),"\n";
for my $l(0..2){my $s=$stats{$l};print $q join("\t",$l,map{$s->{$_}//0}qw(rows changes ties holds nonminimum decreases drop neutral cells zero_parity)),"\n"}close $q;
open my $r,'>',"$out/qualification.tsv" or die $!;
print $r "population_cases\t146\nhistory_transitions\t$rows\nmirrored_steps\t$checks\nfinal_populations\t876\nenergy_increases\t0\nP1_P0_final_differences\t$p1/146\nP2_P1_final_differences\t$p2/146\n";close $r;
