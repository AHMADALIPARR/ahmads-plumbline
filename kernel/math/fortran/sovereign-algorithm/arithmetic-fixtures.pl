#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;use warnings;use Math::BigInt;
my($inputs,$oracle)=@ARGV;open my $i,'>',$inputs or die $!;open my $o,'>',$oracle or die $!;
my $seed=3927;
sub draw{$seed=(1664525*$seed+1013904223)%4294967296;return $seed}
sub emit{
 my($op,$g,$e,$m,$h)=map { "$_" } @_;
 print $i "$op $g $e $m $h\n";
 my ($status,$r)=(0,Math::BigInt->new(0));
 if($op eq 'E'){
   if($e<0||$m<1||$h<1){$status=1}
   else{$r=Math::BigInt->new($g)->bmodpow($e,$m)}
 }else{
   if($m<2){$status=1}else{my $x=Math::BigInt->new($g);$r=$x->bmodinv($m);if($r->is_nan){$status=2;$r=0}}
 }
 print $o "$status $r\n";
}
for my $k(0..4095){
 my $g=Math::BigInt->new(draw())->blsft(31)->badd(draw()%2147483648);
 $g->bneg if $k%2;
 my $e=draw()%65536;my $m=Math::BigInt->new(draw())->blsft(31)->badd(draw()%2147483648)->badd(1);
 $m=1 if $k%127==0;my $h=(1,2,3,4,8,16,64,65,128,9223372036854775807)[$k%10];
 emit('E',$g,$e,$m,$h);
 emit('I',$g,0,$m,1);
}
emit('E',5,13,100,4);emit('E',5,127,100,128);
emit('E',-9223372036854775808,9223372036854775807,9223372036854775807,9223372036854775807);
emit('E',0,0,1,1);emit('E',2,-1,19,1);emit('E',2,2,0,1);emit('E',2,2,19,0);
emit('I',3,0,10,1);emit('I',2,0,10,1);emit('I',-3,0,10,1);emit('I',-9223372036854775808,0,9223372036854775807,1);
