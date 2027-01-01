#!/usr/bin/env perl
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Fixed-rule experiment adapter; all actual rewrites use the existing multiway module.
use strict;use warnings;
use FindBin qw($Bin);
use lib "$Bin/../../../../kernel/symbolic/multiway/lib";
use QLambda::Multiway qw(successors canonical explore);
use JSON::PP;
use Digest::SHA qw(sha256_hex);
my $j=JSON::PP->new->canonical->ascii;
sub enc {$j->encode($_[0])}
sub clone {$j->decode(enc($_[0]))}
sub readraw {my($p)=@_; open my $f,'<:raw',$p or die "$p: $!";local $/;my $s=<$f>;close $f;return $s}
sub write_new {my($p,$s)=@_;die "existing $p" if -e $p;open my $f,'>:raw',$p or die "$p: $!";print $f $s;close $f or die "$p: $!"}
sub verify {die "$_[1]\n" unless $_[0]}
sub sym {verify(defined($_[0])&&$_[0]=~/\A[A-Za-z][A-Za-z0-9_]*\z/,'canonical SMP symbol');'(sym '.enc($_[0]).')'}
sub app {my($h,@a)=@_;'(app '.sym($h).(@a?' '.join(' ',@a):'').')'}
sub list {'(list'.(@_?' '.join(' ',@_):'').')'}
# Serialize the restricted graph-rule schema to the EXISTING tagged SMP AST;
# compare with the original Go codec's canonical readback, not an evaluator.
sub genome_expr {
    my($rs)=@_;
    app('Genome',map {my $r=$_;
        app('Rule',sym($r->{id}),
          list(map {app('Var',sym($_),sym($r->{vars}{$_}))} sort keys %{$r->{vars}}),
          list(map {app('Fresh',sym($_),sym($r->{fresh}{$_}))} sort keys %{$r->{fresh}}),
          list(map {app('LHS',sym($_->{name}),sym($_->{mode}),sym($_->{type}),list(map {sym($_)} @{$_->{ends}}))} @{$r->{lhs}}),
          list(map {app('RHS',sym($_->{type}),list(map {sym($_)} @{$_->{ends}}))} @{$r->{rhs}}))
    } @$rs)
}
sub integer {
    my($s)=@_;verify(defined($s)&&$s=~/\A(?:0|[1-9][0-9]{0,2})\z/,'bounded nonnegative integer');0+$s
}
# Independently examine actual incidence, not just a populated counter.
sub inspect_chain {
    my($g)=@_;my(%next,%seen);my($tips,$tip,$bonds)=(0,undef,0);
    for my $v(values %{$g->{vertices}}){verify($v eq 'Cell','unexpected vertex type')}
    for my $e(values %{$g->{edges}}){
        if($e->{type} eq 'Tip'){verify(@{$e->{ends}}==1,'tip shape');++$tips;$tip=$e->{ends}[0]}
        elsif($e->{type} eq 'Bond'){my($x,$y)=@{$e->{ends}};verify(@{$e->{ends}}==2 && !exists($next{$x}),'branch or invalid bond');$next{$x}=$y;++$bonds}
        else{die "unexpected edge type"}
    }
    verify($tips==1,'one tip');my $v='root';my $count=0;
    while(1){
        verify(exists($g->{vertices}{$v}) && !$seen{$v}++,'chain cycle/dangling endpoint');
        ++$count;last unless exists $next{$v};$v=$next{$v};
    }
    verify($v eq $tip && $count==keys(%{$g->{vertices}}) && $bonds==$count-1,'disconnected structure');
    return ($count,$bonds,$tips);
}
verify(@ARGV==4,'usage organism.pl RULES_JSON GO_CANONICAL_GENOME ENVIRONMENT NEW_OUTPUT');
my($rulefile,$canonical,$env,$out)=@ARGV;
my $rs=$j->decode(readraw($rulefile));my $str=genome_expr($rs);
verify(readraw($canonical) eq "$str\n",'SMP projection mismatch');
my $genome=sha256_hex("$str\n");
my @env=split /\n/,readraw($env);my @init=split /\t/,shift @env,-1;
verify(@init==2 && $init[0] eq 'INITIAL','initial balance');
my $balance=integer($init[1]);my $initial=$balance;my $received=0;my $spent=0;
verify(@env>0 && @env<=8,'bounded environment length');
mkdir $out or die "$out: $!";
my $g={vertices=>{root=>'Cell'},edges=>{tip0=>{type=>'Tip',ends=>['root']}}};
my $base=clone($g);my @lineage;my @ledger;my @trace;
my $bounds={depth=>6,occurrences=>64,transitions=>63,matches=>10000,vertices=>8,edges=>16,labelings=>50000};
write_new("$out/graph-0.json",enc($g)."\n");
for my $i(1..@env){
    my @f=split /\t/,$env[$i-1],-1;verify(@f==2&&integer($f[0])==$i,'simulation tick order');
    my $supply=integer($f[1]);my $old=clone($g);my $before=$balance;$balance+=$supply;$received+=$supply;
    my $candidates=successors($g,$rs,$bounds);
    my ($charged,$chosen)=(0,undef);
    for my $x (@$candidates){
        my $e=$x->{event};
        my $cost=1+scalar(@{$e->{created_vertices}})+scalar(@{$e->{created_edges}});
        next if $cost>$balance;
        $charged=$cost;$chosen=$x;last; # explicit deterministic fixed-rule policy
    }
    if($chosen){$g=$chosen->{graph};$balance-=$charged;$spent+=$charged;push @lineage,$chosen->{event}{id}}
    my $persist=0;for my $k(keys %{$old->{edges}}){
        next unless $old->{edges}{$k}{type} eq 'Bond';
        verify(exists($g->{edges}{$k}) && enc($old->{edges}{$k}) eq enc($g->{edges}{$k}),'lost inherited bond');
        ++$persist;
    }
    verify($initial+$received==$spent+$balance,'resource conservation');
    my($v,$b,$t)=inspect_chain($g);
    my $row=[$i,$before,$supply,$charged,$balance,$v,$b,$t,$persist,defined($chosen)?1:0,$spent];
    push @ledger,$row;
    my $state=canonical($g,$bounds)->{id};
    my $rec={simulation_tick=>$i,world_tick=>undef,state=>$state,genome=>$genome,balance=>$balance,
             supplied=>$supply,spent_total=>$spent,cost=>$charged,candidates=>scalar(@$candidates),
             selected=>defined($chosen)?$chosen->{event}:undef,lineage=>[@lineage],authority=>'UNADMITTED'};
    push @trace,$rec;
    write_new("$out/graph-$i.json",enc($g)."\n");
    write_new("$out/controller-$i.json",enc($rec)."\n");
}
# Reuse the existing occurrence frontier to read back the selected lineage;
# causal parents come from actual consumed/produced tokens, not tick order.
my $history=explore($base,$rs,{%$bounds,depth=>scalar(@lineage)+1});
my $parent=$history->{root};my @causal;
for my $eid(@lineage){
    my @next=grep {$_->{from} eq $parent && $_->{event} eq $eid} @{$history->{transitions}};
    verify(@next==1,'selected event missing from occurrence replay');
    $parent=$next[0]{to};
    push @causal,{event=>$eid,occurrence=>$parent,causes=>$history->{occurrences}{$parent}{causes}};
}
verify($history->{occurrences}{$parent}{state} eq canonical($g,$bounds)->{id},'lineage final graph mismatch');
write_new("$out/lineage.json",enc(\@causal)."\n");
write_new("$out/trace.json",enc(\@trace)."\n");
write_new("$out/ledger.tsv",join('',map {join("\t",@$_)."\n"} @ledger));
print "SIMULATION_TICKS=",scalar(@ledger),"\nSELECTED_EVENTS=",scalar(@lineage),"\nWORLD_TICKS_COMMITTED=0\n";
