# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 AHMADALIPARR
package QLambda::Multiway;
use strict;
use warnings;
use Exporter 'import';
use JSON::PP ();
use Digest::SHA qw(sha256_hex);
our @EXPORT_OK = qw(canonical successors explore frontier predecessors independent defaults);
my $JSON = JSON::PP->new->canonical->ascii;
sub enc { $JSON->encode($_[0]) }
sub clone { $JSON->decode(enc($_[0])) }
sub digest { sha256_hex(enc($_[0])) }
sub require_ok { die "INVALID: $_[1]\n" unless $_[0] }
sub limit { die "LIMIT:$_[0]\n" }
sub name_ok { defined($_[0]) && !ref($_[0]) && $_[0] =~ /\A[A-Za-z0-9_.:-]{1,160}\z/ }
sub keys_ok {
    my ($h,@keys)=@_; return 0 unless ref($h) eq 'HASH';
    return join("\0",sort keys %$h) eq join("\0",sort @keys);
}
sub defaults {
    return { depth=>5, occurrences=>1000, transitions=>999, matches=>100000,
             vertices=>8, edges=>24, labelings=>50000 };
}
sub budget {
    my ($given)=@_; $given={} unless defined($given);
    require_ok(ref($given) eq 'HASH','budget object');
    my $b=defaults();
    for my $k (keys %$given) {
        require_ok(exists($b->{$k}) && defined($given->{$k}) &&
                   !ref($given->{$k}) && "$given->{$k}" =~ /\A[0-9]{1,8}\z/,
                   "budget field $k");
        $b->{$k}=0+$given->{$k};
    }
    require_ok($b->{occurrences}>=1 && $b->{labelings}>=1,'root and labeling budget');
    return $b;
}
sub graph_ok {
    my ($g)=@_;
    require_ok(keys_ok($g,qw(vertices edges)) && ref($g->{vertices}) eq 'HASH'
             && ref($g->{edges}) eq 'HASH','graph shape');
    for my $v (keys %{$g->{vertices}}) {
        require_ok(name_ok($v) && name_ok($g->{vertices}{$v}),'vertex identity/type');
    }
    for my $id (keys %{$g->{edges}}) {
        my $e=$g->{edges}{$id};
        require_ok(name_ok($id) && keys_ok($e,qw(type ends)) && name_ok($e->{type})
                   && ref($e->{ends}) eq 'ARRAY' && @{$e->{ends}}>0,'hyperedge');
        for my $v (@{$e->{ends}}) {
            require_ok(name_ok($v) && exists($g->{vertices}{$v}),'dangling endpoint');
        }
    }
}
sub size_ok {
    my ($g,$b)=@_;
    limit('vertices') if keys(%{$g->{vertices}})>$b->{vertices};
    limit('edges') if keys(%{$g->{edges}})>$b->{edges};
}
sub rule_ok {
    my ($r)=@_;
    require_ok(keys_ok($r,qw(id vars fresh lhs rhs)) && name_ok($r->{id})
               && ref($r->{vars}) eq 'HASH' && ref($r->{fresh}) eq 'HASH'
               && ref($r->{lhs}) eq 'ARRAY' && ref($r->{rhs}) eq 'ARRAY','rule shape');
    for my $v (keys %{$r->{vars}},keys %{$r->{fresh}}) {
        require_ok(name_ok($v),'variable name');
        require_ok(!(exists($r->{vars}{$v}) && exists($r->{fresh}{$v})),'fresh variable overlap');
        require_ok(name_ok($r->{vars}{$v}//$r->{fresh}{$v}),'variable type');
    }
    my (%names,%bound,%usedfresh); my $consumes=0;
    for my $e (@{$r->{lhs}}) {
        require_ok(keys_ok($e,qw(name type ends mode)) && name_ok($e->{name})
                   && !$names{$e->{name}}++ && name_ok($e->{type})
                   && ($e->{mode}//'') =~ /\A(?:read|consume)\z/
                   && ref($e->{ends}) eq 'ARRAY' && @{$e->{ends}}>0,'left pattern');
        $consumes++ if $e->{mode} eq 'consume';
        for my $v (@{$e->{ends}}) {
            require_ok(name_ok($v) && exists($r->{vars}{$v}),'unbound left endpoint');
            $bound{$v}=1;
        }
    }
    require_ok($consumes>0,'at least one consumed edge');
    require_ok(keys(%bound)==keys(%{$r->{vars}}),'all variables bound');
    for my $e (@{$r->{rhs}}) {
        require_ok(keys_ok($e,qw(type ends)) && name_ok($e->{type})
                   && ref($e->{ends}) eq 'ARRAY' && @{$e->{ends}}>0,'right template');
        for my $v (@{$e->{ends}}) {
            require_ok(name_ok($v) && (exists($r->{vars}{$v}) || exists($r->{fresh}{$v})),'unbound right endpoint');
            $usedfresh{$v}=1 if exists $r->{fresh}{$v};
        }
    }
    require_ok(keys(%usedfresh)==keys(%{$r->{fresh}}),'unused fresh vertex');
}
sub rules_ok {
    my ($rs)=@_; require_ok(ref($rs) eq 'ARRAY','rule list'); my %ids;
    for my $r (@$rs) { rule_ok($r); require_ok(!$ids{$r->{id}}++,'duplicate rule id') }
}
# Enumerate type-preserving vertex bijections, preserving ordered incidence,
# edge multiplicity and isolated vertices. Compare full canonical encodings.
sub canon_internal {
    my ($g,$b)=@_; size_ok($g,$b);
    my %groups;
    push @{$groups{$g->{vertices}{$_}}},$_ for sort keys %{$g->{vertices}};
    my @types=sort keys %groups; my @sequence=map { ($_) x @{$groups{$_}} } @types;
    my ($best,$count); my %label;
    my $walk; $walk=sub {
        my ($depth,$remaining)=@_;
        if ($depth==@sequence) {
            limit('labelings') if ++$count>$b->{labelings};
            my @edges=sort map {enc([$_->{type},map {$label{$_}} @{$_->{ends}}])} values %{$g->{edges}};
            my $key=enc([\@sequence,\@edges]);
            $best=$key if !defined($best) || $key lt $best; return;
        }
        my $type=$sequence[$depth];
        for my $v (@{$groups{$type}}) {
            next if exists $label{$v};
            $label{$v}=$depth; $walk->($depth+1,$remaining-1); delete $label{$v};
        }
    };
    my $ok=eval {$walk->(0,scalar @sequence);1}; my $err=$@; undef $walk; die $err unless $ok;
    return {id=>sha256_hex($best),key=>$best,labelings=>$count};
}
sub canonical {
    my ($g,$given)=@_; graph_ok($g); return canon_internal($g,budget($given));
}
# Positive simultaneous pattern matching. Different variables and pattern
# edge names bind injectively; repeated variables must agree. Order matters.
sub match_all {
    my ($g,$r,$b,$work)=@_; my @out; my @ids=sort keys %{$g->{edges}};
    my $walk; $walk=sub {
        my ($i,$vs,$es,$used)=@_;
        if ($i==@{$r->{lhs}}) { push @out,[$vs,$es]; return }
        my $p=$r->{lhs}[$i];
        for my $id (@ids) {
            limit('matches') if $$work>=$b->{matches}; ++$$work;
            next if $used->{$id}; my $e=$g->{edges}{$id};
            next unless $p->{type} eq $e->{type} && @{$p->{ends}}==@{$e->{ends}};
            my %v=%$vs; my %rev=reverse %v; my $ok=1;
            for my $k (0..$#{$p->{ends}}) {
                my ($x,$y)=($p->{ends}[$k],$e->{ends}[$k]);
                if ($r->{vars}{$x} ne $g->{vertices}{$y}
                    || (exists($v{$x}) && $v{$x} ne $y)
                    || (exists($rev{$y}) && $rev{$y} ne $x)) {$ok=0;last}
                $v{$x}=$y; $rev{$y}=$x;
            }
            next unless $ok;
            $walk->($i+1,\%v,{%$es,$p->{name}=>$id},{%$used,$id=>1});
        }
    };
    my $ok=eval {$walk->(0,{},{},{});1}; my $err=$@; undef $walk; die $err unless $ok;
    return \@out;
}
sub materialize {
    my ($g,$r,$match)=@_; my ($v,$e)=@$match;
    my $id=digest(['qlam-event-v1',$r,$v,$e]);
    my $out=clone($g); my %vout=%$v;
    my @consumed=sort map {$e->{$_->{name}}} grep {$_->{mode} eq 'consume'} @{$r->{lhs}};
    my @read=sort map {$e->{$_->{name}}} grep {$_->{mode} eq 'read'} @{$r->{lhs}};
    delete $out->{edges}{$_} for @consumed;
    my (@newv,@newe);
    my $n=0;
    for my $x (sort keys %{$r->{fresh}}) {
        my $fresh="v:$id:".$n++;
        require_ok(!exists($g->{vertices}{$fresh}),'fresh vertex collision');
        $vout{$x}=$fresh; $out->{vertices}{$fresh}=$r->{fresh}{$x}; push @newv,$fresh;
    }
    for my $k (0..$#{$r->{rhs}}) {
        my $t=$r->{rhs}[$k]; my $fresh="e:$id:$k";
        require_ok(!exists($g->{edges}{$fresh}),'fresh edge collision');
        $out->{edges}{$fresh}={type=>$t->{type},ends=>[map {$vout{$_}} @{$t->{ends}}]};
        push @newe,$fresh;
    }
    my $event={id=>$id,rule=>$r->{id},vertex_bindings=>$v,edge_bindings=>$e,
               reads=>[sort values %$v],read_edges=>\@read,consumed=>\@consumed,
               created_vertices=>\@newv,created_edges=>\@newe,
               removed_edges=>{map {($_,clone($g->{edges}{$_}))} @consumed},
               added_vertices=>{map {($_,$out->{vertices}{$_})} @newv},
               added_edges=>{map {($_,clone($out->{edges}{$_}))} @newe}};
    return {graph=>$out,event=>$event};
}
sub succ_internal {
    my ($g,$rs,$bounds,$work)=@_; my @out;
    for my $r (@$rs) {
        push @out,map {materialize($g,$r,$_)} @{match_all($g,$r,$bounds,$work)};
    }
    return \@out;
}
sub successors {
    my ($g,$rs,$given)=@_; graph_ok($g); rules_ok($rs);
    my $b=budget($given); size_ok($g,$b); my $work=0;
    my $out=succ_internal($g,$rs,$b,\$work);
    size_ok($_->{graph},$b) for @$out;
    return $out;
}
# Read/read overlap is independent. Consuming an edge read or consumed by
# another event is a conflict. Fresh IDs are deterministic functions of the
# match, so equal event IDs cannot count as independent.
sub independent {
    my ($a,$b)=@_;
    return 0 if $a->{id} eq $b->{id};
    my %ac=map {$_=>1} @{$a->{consumed}};
    my %bc=map {$_=>1} @{$b->{consumed}};
    return 0 if grep {$ac{$_}} (@{$b->{consumed}},@{$b->{read_edges}});
    return 0 if grep {$bc{$_}} @{$a->{read_edges}};
    my %av=map {$_=>1} @{$a->{created_vertices}};
    my %bv=map {$_=>1} @{$b->{created_vertices}};
    my %ae=map {$_=>1} @{$a->{created_edges}};
    my %be=map {$_=>1} @{$b->{created_edges}};
    return 0 if grep {$av{$_}} (@{$b->{created_vertices}},@{$b->{reads}});
    return 0 if grep {$bv{$_}} @{$a->{reads}};
    return 0 if grep {$ae{$_}} (@{$b->{created_edges}},@{$b->{read_edges}},@{$b->{consumed}});
    return 0 if grep {$be{$_}} (@{$a->{read_edges}},@{$a->{consumed}});
    return 1;
}
sub causal {
    my ($hist,$e)=@_;
    my $p=clone($hist->{producer}); my $r=clone($hist->{readers}); my %deps;
    my @read=((map {"v:$_"} @{$e->{reads}}), (map {"e:$_"} @{$e->{read_edges}}));
    my @consume=map {"e:$_"} @{$e->{consumed}};
    for my $k (@read,@consume) { $deps{$p->{$k}}=1 if defined $p->{$k} }
    for my $k (@consume) { $deps{$_}=1 for keys %{$r->{$k}//{}}; delete $r->{$k} }
    $r->{$_}{$e->{id}}=1 for @read;
    for my $k ((map {"v:$_"} @{$e->{created_vertices}}),(map {"e:$_"} @{$e->{created_edges}})) {
        require_ok(!exists($p->{$k}),'recreated historical token');
        $p->{$k}=$e->{id};
    }
    return ({producer=>$p,readers=>$r},[sort keys %deps]);
}
sub register_state {
    my ($states,$c)=@_;
    if (exists $states->{$c->{id}}) { require_ok($states->{$c->{id}} eq $c->{key},'state digest collision') }
    else { $states->{$c->{id}}=$c->{key} }
}
# The original positiveWordClass frontier is generalized here. Canonical
# states are interned, but concrete path occurrences remain separate, so
# deduplication cannot erase either incoming event or its causal context.
sub explore {
    my ($g,$rs,$given)=@_; graph_ok($g); rules_ok($rs); my $b=budget($given);
    my $c=canon_internal($g,$b); my $root=digest(['qlam-root-v1',$g]);
    my %states; register_state(\%states,$c);
    my %occ=($root=>{id=>$root,state=>$c->{id},depth=>0,parent=>undef,event=>undef,causes=>[]});
    my %initial = (map {("v:$_",undef)} keys %{$g->{vertices}});
    $initial{"e:$_"}=undef for keys %{$g->{edges}};
    my %events; my @transitions; my @queue=([$root,clone($g),{producer=>\%initial,readers=>{}}]);
    my %cut; my $work=0; my $next=0;
    while ($next<@queue) {
        my ($oid,$graph,$hist)=@{$queue[$next++]}; my $o=$occ{$oid};
        if ($o->{depth}>=$b->{depth}) { $cut{depth}=1; next }
        my $xs=eval {succ_internal($graph,$rs,$b,\$work)};
        if (!$xs) { if ($@ =~ /^LIMIT:([a-z]+)/) {$cut{$1}=1;last} die $@ }
        for my $x (@$xs) {
            if (@transitions >= $b->{transitions}) {$cut{transitions}=1;last}
            if (keys(%occ) >= $b->{occurrences}) {$cut{occurrences}=1;last}
            my $sc=eval {canon_internal($x->{graph},$b)};
            if (!$sc) { if ($@ =~ /^LIMIT:([a-z]+)/) {$cut{$1}=1;next} die $@ }
            my $e=$x->{event}; my $eid=$e->{id};
            my ($h,$parents)=causal($hist,$e);
            require_ok(!grep({$_ eq $eid} @$parents),'self causal edge');
            # Event identity is independent of source state and traversal order.
            if (exists $events{$eid}) { require_ok(enc($events{$eid}) eq enc($e),'event digest collision') }
            else { $events{$eid}=$e }
            register_state(\%states,$sc);
            my $to=digest(['qlam-occurrence-v1',$oid,$eid]);
            require_ok(!exists($occ{$to}),'duplicate occurrence');
            $occ{$to}={id=>$to,state=>$sc->{id},depth=>$o->{depth}+1,parent=>$oid,event=>$eid,causes=>$parents};
            push @transitions,{from=>$oid,to=>$to,event=>$eid,source_state=>$o->{state},target_state=>$sc->{id}};
            push @queue,[$to,$x->{graph},$h];
        }
        last if $cut{occurrences} || $cut{transitions};
    }
    my %incoming; push @{$incoming{$_->{target_state}}},$_ for @transitions;
    my @convergence=map {{state=>$_,incoming=>$incoming{$_}}} grep {@{$incoming{$_}}>1} sort keys %incoming;
    my ($consumed,$produced,$fresh,$maxdepth)=(0,0,0,0);
    for my $t (@transitions) { my $e=$events{$t->{event}};
        $consumed+=@{$e->{consumed}}; $produced+=@{$e->{created_edges}}; $fresh+=@{$e->{created_vertices}};
        my $d=$occ{$t->{to}}{depth}; $maxdepth=$d if $d>$maxdepth; }
    return {scope=>"causal-occurrence-frontier",budget=>$b,rule_set_digest=>digest($rs),root=>$root,initial_graph=>clone($g),states=>\%states,occurrences=>\%occ,events=>\%events,
            transitions=>\@transitions,convergence=>\@convergence,complete=>keys(%cut)?0:1,
            cut=>[sort keys %cut],match_attempts=>$work,
            resources=>{accepted_transitions=>scalar(@transitions),occurrences=>scalar(keys %occ),states=>scalar(keys %states),
                        unique_events=>scalar(keys %events),consumed_edges=>$consumed,created_edges=>$produced,
                        created_vertices=>$fresh,max_depth=>$maxdepth,match_attempts=>$work}};
}
# Observed reverse histories only; never infer a universal inverse.
sub predecessors {
    my ($result,$state)=@_;
    return [grep {$_->{target_state} eq $state} @{$result->{transitions}}];
}
# Braid-style visited frontier: canonical representatives are expanded once.
# Edge records are transitions from concrete representatives only, NOT a causal
# replay. Use explore() when individual occurrence histories are required.
sub frontier {
    my ($g,$rs,$given)=@_; graph_ok($g); rules_ok($rs); my $b=budget($given);
    my $c=canon_internal($g,$b); my %states; register_state(\%states,$c);
    my %representatives=($c->{id}=>{graph=>clone($g),depth=>0});
    my @queue=($c->{id}); my (@edges,%cut); my ($next,$work)=(0,0);
    while ($next<@queue) {
        my $sid=$queue[$next++]; my $o=$representatives{$sid};
        if ($o->{depth}>=$b->{depth}) {$cut{depth}=1;next}
        my $xs=eval {succ_internal($o->{graph},$rs,$b,\$work)};
        if (!$xs) {if ($@ =~ /^LIMIT:([a-z]+)/) {$cut{$1}=1;last} die $@}
        for my $x (@$xs) {
            if (@edges >= $b->{transitions}) {$cut{transitions}=1;last}
            my $sc=eval {canon_internal($x->{graph},$b)};
            if (!$sc) {if ($@ =~ /^LIMIT:([a-z]+)/) {$cut{$1}=1;next} die $@}
            if (!exists($representatives{$sc->{id}})) {
                if (keys(%representatives)>=$b->{occurrences}) {$cut{occurrences}=1;last}
                $representatives{$sc->{id}}={graph=>$x->{graph},depth=>$o->{depth}+1};
                push @queue,$sc->{id};
            }
            register_state(\%states,$sc);
            push @edges,{source_state=>$sid,target_state=>$sc->{id},event=>$x->{event}};
        }
        last if $cut{transitions} || $cut{occurrences};
    }
    my %incoming; push @{$incoming{$_->{target_state}}},$_ for @edges;
    my @convergence=map {{state=>$_,incoming=>$incoming{$_}}} grep {@{$incoming{$_}}>1} sort keys %incoming;
    return {budget=>$b,rule_set_digest=>digest($rs),root=>$c->{id},states=>\%states,representatives=>\%representatives,
            transitions=>\@edges,convergence=>\@convergence,complete=>keys(%cut)?0:1,cut=>[sort keys %cut],
            resources=>{states=>scalar(keys %states),accepted_transitions=>scalar(@edges),match_attempts=>$work},
            match_attempts=>$work,scope=>'quotient-frontier-not-causal-history'};
}
1;
