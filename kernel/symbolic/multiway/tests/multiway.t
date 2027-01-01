# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 AHMADALIPARR
use strict; use warnings;
use Test::More;
use FindBin qw($Bin); use lib "$Bin/../lib";
use QLambda::Multiway qw(canonical successors explore predecessors independent);
use JSON::PP;
my $j=JSON::PP->new->canonical;
sub E {+{type=>$_[0],ends=>[@_[1..$#_]]}}
sub L {+{name=>$_[0],mode=>$_[1],type=>$_[2],ends=>[@_[3..$#_]]}}
sub G {+{vertices=>$_[0],edges=>$_[1]}}
sub R {my($id,$from,$to)=@_;+{id=>$id,vars=>{x=>'Cell'},fresh=>{},lhs=>[L('a','consume',$from,'x')],rhs=>[E($to,'x')]}}
sub id {canonical($_[0])->{id}}
sub copy {$j->decode($j->encode($_[0]))}
sub relabel {
    my($g,$map)=@_;my(%v,%e);$v{$map->{$_}}=$g->{vertices}{$_} for keys %{$g->{vertices}};
    my $i=0;for my $k(sort keys %{$g->{edges}}){my $p=$g->{edges}{$k};$e{"renamed:".++$i}=E($p->{type},map {$map->{$_}} @{$p->{ends}})}
    G(\%v,\%e)
}
sub error_like {my($cb,$re,$name)=@_;eval{$cb->();1};like($@,$re,$name)}
my $g=G({a=>'Cell',b=>'Cell',c=>'Signal'},{one=>E('Link','a','b','c'),two=>E('Link','b','a','c'),wrong=>E('Link','a','c','b'),loop=>E('Link','a','a','c')});
my $r={id=>'bind',vars=>{x=>'Cell',y=>'Cell',z=>'Signal'},fresh=>{},lhs=>[L('p','consume','Link',qw(x y z))],rhs=>[E('Pair',qw(y x))]};
my $s=successors($g,[$r]);
is(scalar @$s,2,'MW-01 typed ordered hyperedges, injective distinct vertices');
is_deeply([sort map {$_->{event}{edge_bindings}{p}} @$s],[qw(one two)],'MW-01 wrong type and repeated endpoint excluded');
my $loop={id=>'loop',vars=>{x=>'Cell',z=>'Signal'},fresh=>{},lhs=>[L('p','consume','Link',qw(x x z))],rhs=>[]};
is_deeply([map {$_->{event}{edge_bindings}{p}} @{successors($g,[$loop])}],['loop'],'MW-01 repeated variable consistency');
my $parallel=G({a=>'Cell'},{a1=>E('A','a'),a2=>E('A','a')});
my $double={id=>'double',vars=>{x=>'Cell'},fresh=>{},lhs=>[L('p','consume','A','x'),L('q','read','A','x')],rhs=>[]};
is(scalar @{successors($parallel,[$double])},2,'MW-01 distinct edge identities, parallel multiplicity');
my $growth={id=>'growth',vars=>{x=>'Cell'},fresh=>{y=>'Cell'},lhs=>[L('p','consume','A','x')],rhs=>[E('Link','x','y'),E('B','y')]};
my $grow=successors($parallel,[$growth]);
is(scalar @$grow,2,'MW-02 fresh creation from each concrete match');
isnt($grow->[0]{event}{created_vertices}[0],$grow->[1]{event}{created_vertices}[0],'MW-02 fresh IDs differ across matches');
for my $x (@$grow) {
    my $v=$x->{event}{created_vertices}[0];
    ok(!exists($parallel->{vertices}{$v}) && $x->{graph}{vertices}{$v} eq 'Cell','MW-02 new typed vertex');
    is(scalar(keys %{$x->{graph}{vertices}}),2,'MW-02 vertex count');
    is(scalar(keys %{$x->{graph}{edges}}),3,'MW-02 consumed 1 and produced 2');
    ok(!exists($x->{graph}{edges}{$x->{event}{consumed}[0]}),'MW-02 consumed identity absent');
    my @new=@{$x->{event}{created_edges}};
    is($x->{graph}{edges}{$new[0]}{ends}[1],$v,'MW-02 output incidence');
}
is_deeply(successors($parallel,[$growth]),$grow,'MW-02 deterministic IDs on repeat');
is(id($g),id(relabel($g,{a=>'r',b=>'s',c=>'t'})),'MW-03 rename retains exact canonical state');
isnt(id(G({a=>'Cell',b=>'Signal'},{k=>E('Link','a','b')})),id(G({a=>'Cell',b=>'Signal'},{k=>E('Link','b','a')})),'MW-03 ordered pins not quotiented');
isnt(id(G({a=>'Cell'},{k=>E('A','a')})),id($parallel),'MW-03 parallel edge multiplicity retained');
isnt(id(G({a=>'Cell'},{})),id(G({a=>'Cell',b=>'Cell'},{})),'MW-03 isolated vertices retained');
isnt(id(G({a=>'Cell'},{})),id(G({a=>'Signal'},{})),'MW-03 vertex type retained');
# Exhaustive directed simple loop-allowing three-vertex graphs. Compare
# quotient to independent bit-mask minimum over the six fixed permutations.
my @perm=([0,1,2],[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]);
my (%forward,%back);my ($iso_ok,$rename_ok)=(1,1);
for my $m (0..511) {
    my %es;for my $u (0..2) {for my $v (0..2) {my $k=3*$u+$v;$es{"e$k"}=E('D',"v$u","v$v") if ($m>>$k)&1}}
    my $h=G({map {("v$_",'Cell')} 0..2},\%es);my $hi=id($h);
    my @images; for my $p (@perm) {
        my $b=0; for my $u (0..2) {for my $v (0..2) { $b |= 1<<(3*$p->[$u]+$p->[$v]) if ($m>>(3*$u+$v))&1 }}
        push @images,$b;
        $rename_ok &&= id(relabel($h,{map {("v$_","x".$p->[$_])} 0..2})) eq $hi;
    }
    my $least=(sort {$a<=>$b} @images)[0];
    $iso_ok&&= !exists($forward{$least})||$forward{$least} eq $hi;
    $iso_ok&&= !exists($back{$hi})||$back{$hi}==$least;
    $forward{$least}=$hi; $back{$hi}=$least;
}
ok($rename_ok,'MW-03 all 3072 renaming comparisons');
ok($iso_ok,'MW-04 all 512 candidates agree with independent bitmask isomorphism classes');
is(scalar(keys %back),104,'MW-04 directed graph classes (including loops)');
my $seed=G({a=>'Cell',b=>'Cell'},{left=>E('A','a'),right=>E('A','b')});
my $flip=R('flip','A','B');
my $d=explore($seed,[$flip],{depth=>3});
ok($d->{complete},'MW-04 finite exploration complete');
is(scalar(keys %{$d->{states}}),3,'MW-04 canonical state quotient');
is(scalar(keys %{$d->{occurrences}}),5,'MW-05 two distinct convergent histories retained');
is(scalar @{$d->{transitions}},4,'MW-05 all directed occurrence transitions');
is(scalar(keys %{$d->{events}}),2,'MW-05 stable logical event IDs across schedules');
my @last=sort {$a->{id} cmp $b->{id}} grep {$_->{depth}==2} values %{$d->{occurrences}};
is($last[0]{state},$last[1]{state},'MW-05 convergent state identity');
isnt($last[0]{id},$last[1]{id},'MW-05 distinct occurrence identity');
is(scalar @{predecessors($d,$last[0]{state})},2,'MW-08 both predecessor histories retained');
is(scalar @{predecessors($d,'absent')},0,'MW-08 unsupported predecessor absent');
is_deeply($last[0]{causes},[],'MW-06 independent schedule order creates no dependency');
is_deeply($last[1]{causes},[],'MW-06 reverse schedule also independent');
my $initial=successors($seed,[$flip]);
ok(independent($initial->[0]{event},$initial->[1]{event}),'MW-06 disjoint consumption independent');
my @end;
for my $x (@$initial) { my $y=successors($x->{graph},[$flip]);push @end,$y->[0]{graph}; }
is_deeply($end[0],$end[1],'MW-06 independent schedules produce exact same concrete graph');
my $same=G({a=>'Cell'},{once=>E('A','a')});
my $fork=successors($same,[R('ab','A','B'),R('ac','A','C')]);
is(scalar @$fork,2,'MW-07 overlapping candidates both available');
ok(!independent($fork->[0]{event},$fork->[1]{event}),'MW-07 shared consumed edge conflict');
isnt(id($fork->[0]{graph}),id($fork->[1]{graph}),'MW-07 distinct outcomes retained');
my $chain=explore($same,[R('ab','A','B'),R('bc','B','C')],{depth=>3});
my ($one)=grep {$_->{depth}==1} values %{$chain->{occurrences}};
my ($two)=grep {$_->{depth}==2} values %{$chain->{occurrences}};
is_deeply($two->{causes},[$one->{event}],'MW-06 producer-consumer causal dependency');
my $w=G({a=>'Cell'},{a=>E('A','a'),marker=>E('Marker','a')});
my $read={id=>'observe',vars=>{x=>'Cell'},fresh=>{},lhs=>[L('a','consume','A','x'),L('m','read','Marker','x')],rhs=>[E('B','x')]};
my $kill=R('removeMarker','Marker','Done');
my $rs=successors($w,[$read,$kill]);
ok(!independent($rs->[0]{event},$rs->[1]{event}),'MW-07 read/consume conflict');
my $history=explore($w,[$read,$kill],{depth=>3});
my ($observed)=grep {$_->{depth}==1 && $history->{events}{$_->{event}}{rule} eq 'observe'} values %{$history->{occurrences}};
my ($removed)=grep {defined $_->{parent} && $_->{parent} eq $observed->{id}} values %{$history->{occurrences}};
is_deeply($removed->{causes},[$observed->{event}],'MW-07 consume after read causal dependency');
my $fresh_chain=explore($same,[$growth,R('bc','B','C')],{depth=>3});
my ($creator)=grep {$_->{depth}==1} values %{$fresh_chain->{occurrences}};
my ($user)=grep {$_->{depth}==2} values %{$fresh_chain->{occurrences}};
is_deeply($user->{causes},[$creator->{event}],'MW-06 fresh edge and vertex producer is causal');
for my $x ([{depth=>0},'depth'],[{transitions=>0},'transitions'],[{occurrences=>1},'occurrences'],[{matches=>0},'matches']) {
    my $f=explore($seed,[$flip],$x->[0]);ok(!$f->{complete},"MW-09 incomplete $x->[1]");ok(grep({$_ eq $x->[1]} @{$f->{cut}}),"MW-09 explicit $x->[1]");
}
my $gv=explore($same,[$growth],{vertices=>1});
ok(!$gv->{complete} && grep({$_ eq 'vertices'} @{$gv->{cut}}),'MW-09 vertex budget');
my $ge=explore($same,[$growth],{edges=>1});
ok(!$ge->{complete} && grep({$_ eq 'edges'} @{$ge->{cut}}),'MW-09 edge budget');
error_like(sub{canonical($seed,{labelings=>1})},qr/LIMIT:labelings/,'MW-09 labeling budget (root rejected)');
error_like(sub{canonical(G({a=>'Cell'},{z=>E('A','b')}))},qr/INVALID: dangling/,'MW-01 dangling endpoint rejected');
error_like(sub{successors($seed,[$flip,$flip])},qr/INVALID: duplicate rule/,'MW-01 duplicate rule ID rejected');
my $bad=copy($flip);$bad->{lhs}[0]{mode}='read';
error_like(sub{successors($seed,[$bad])},qr/INVALID: at least one consumed/,'MW-09 read-only creating rules excluded');
$bad=copy($flip);$bad->{rhs}[0]{ends}=['missing'];
error_like(sub{successors($seed,[$bad])},qr/INVALID: unbound right/,'MW-01 unbound RHS variable rejected');
is($j->encode(explore($seed,[$flip],{depth=>3})),$j->encode($d),'MW-05 deterministic canonical replay');
is(scalar @{$d->{convergence}},2,'MW-05 canonical convergence records both depth-one and final witnesses');
is($d->{resources}{consumed_edges},4,'MW-09 consumed-edge accounting across observed transitions');
is($d->{resources}{created_edges},4,'MW-09 produced-edge accounting across observed transitions');
is($d->{resources}{match_attempts},$d->{match_attempts},'MW-09 exact enumeration counter');
my %replay=($d->{root}=>copy($d->{initial_graph}));
for my $t (@{$d->{transitions}}) {
    my $p=copy($replay{$t->{from}}); my $e=$d->{events}{$t->{event}};
    for my $k (keys %{$e->{removed_edges}}) { is_deeply(delete($p->{edges}{$k}),$e->{removed_edges}{$k},'MW-05 consumed token snapshot replay') }
    $p->{vertices}{$_}=$e->{added_vertices}{$_} for keys %{$e->{added_vertices}};
    $p->{edges}{$_}=copy($e->{added_edges}{$_}) for keys %{$e->{added_edges}};
    is(id($p),$t->{target_state},'MW-05 forward replay from event and original graph');
    $replay{$t->{to}}=$p;
}
is_deeply([map {$_->{event}{rule}} @{successors($same,[R('z1','A','C'),R('a1','A','B')])}],[qw(z1 a1)],'MW-01 preserve supplied rule order');
ok(!independent($creator->{event} ? $fresh_chain->{events}{$creator->{event}} : {},$fresh_chain->{events}{$user->{event}}),'MW-06 producer/consumer records are not independent');
my $quot=QLambda::Multiway::frontier($seed,[$flip],{depth=>3});
is($quot->{scope},'quotient-frontier-not-causal-history','MW-04 quotient explicitly distinguishes event history');
is($quot->{resources}{states},3,'MW-04 quotient state count');
is($quot->{resources}{accepted_transitions},3,'MW-04 expand each canonical state representative once');
is(scalar @{$quot->{convergence}},1,'MW-04 retain multiple transitions into quotient state');
done_testing;
