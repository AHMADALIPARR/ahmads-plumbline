#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
use strict;use warnings;use JSON::PP;
my($out)=@ARGV;die 'output' unless defined $out;
my (%expected,%frames,%digests,%ends,@seeds,@trace,@plan);
sub rows {my $p=shift;open my $f,'<',$p or die $!;my @r;while(<$f>){chomp;push @r,$_}close $f;return @r}
for my $kind(qw(truth local)){
 my $i=0;for my $row(rows("$out/$kind.c")){my @a=split / /,$row;my $key=$kind eq 'truth'?'T_'.(++$i):'L_'.$a[0];$expected{$key}=join(',',@a)}
}
for my $row(rows("$out/trajectory.c")){
 my($id,$mode,$n,$gen,$str)=split / /,$row;push @trace,$row;$ends{$id}=$row;next if $gen==0;
 for my $r(0..$n-1){my $key="TR_${id}_${gen}_${r}";$expected{$key}=join(',',$id,$mode,$n,$gen,$r,map{$_ eq '+'?1:-1}split //,substr($str,$r*$n,$n))}
}
die 'expected count' unless keys(%expected)==5069&&@trace==416&&keys(%ends)==30;
for my $kind(qw(truth local trajectory)){
 my $n=0;for my $row(rows("$out/admission-$kind/admitted/qualified.tsv")){
  my @a=split /\t/,$row;die 'bad admission' unless @a==12&&$a[0] eq 'SYMBOLIC_TRANSFER'&&$a[2] eq 'INT'&&$a[3] eq 'TERNARY_LIFE'&&$a[4] eq "I_$a[8]"&&$a[9] eq 'LIFE_C99'&&$a[11]=~/\A[0-9a-f]{64}\z/;
  my $key=$a[8];die 'not an exact observation' unless exists $expected{$key}&&delete($expected{$key}) eq $a[5]&&!$digests{$a[11]}++;
  $frames{$key}={output=>$a[5],frame_sha256=>$a[11]};push @seeds,$key if ++$n==1;
 }
 die 'shard count' unless $n==($kind eq 'truth'?27:$kind eq 'local'?512:4530);
}
die 'unbound records' if %expected;
my @grammar=rows("$out/grammar.sexp");@plan=rows("$out/plan.txt");die 'bad grammar/plan' unless @grammar==1&&@plan==30;
my $j=JSON::PP->new->canonical->ascii;
sub save{my($name,$v)=@_;open my $f,'>',"$out/$name" or die $!;print $f $j->encode($v),"\n";close $f or die $!}
save('grammar-and-plans.json',{grammar=>$grammar[0],plans=>\@plan});
save('final-populations.json',[map{$ends{$_}}sort{$a<=>$b}keys %ends]);
save('history.json',{snapshots=>\@trace,frames=>\%frames});
open my $q,'>',"$out/qa-fixture.tsv" or die $!;
# QA5 active seed and rule names use uppercase existing syntax.
for my $i(0..$#seeds){my $s=$seeds[$i];print $q "SEED\t$s\nRULE\tLIFE_R$i\tLIFE_PERSIST$i\t$s\n"}
print $q "HYP\tBIO_COMMIT_REQUEST\nACTION\tBIO_COMMIT\tBIO_COMMIT_REQUEST\t0\nCHECKPOINT\tBIO_LOCAL\n";close $q;
open my $last,'>',"$out/qa-last.txt" or die $!;print $last "$seeds[-1]\n";close $last;
print "qualified_exact_frames\t5069\nrestorable_snapshots\t416\nrestorable_final_populations\t30\n";
