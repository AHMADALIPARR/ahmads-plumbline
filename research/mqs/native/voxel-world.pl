% SPDX-License-Identifier: MPL-2.0
% Pure symbolic port of the original Mercury voxel_world.m discrete actions.
% The fixed S-expression token grammar is data only; no call/1 on user terms.
% All transitions are isolated simulation proposals, never ATS/World Tick commits.
:- module(mqs_voxel_world,[parse_action/2,apply_action/4,simulation_tick/4,world_valid/1,put_voxel/4,remove_voxel/3,voxel_at/3,radius_voxels/4]).

parse_action(Tokens,Action) :-
    ground(Tokens), is_list(Tokens), length(Tokens,N), N =< 12,
    phrase(action(Action),Tokens).
action(move(I,coord(X,Y,Z))) --> ['(',move,I,'(',X,Y,Z,')',')'], {id(I), integer(X),integer(Y),integer(Z)}.
action(stop(I)) --> ['(',stop,I,')'], {id(I)}.
action(turn(I,D)) --> ['(',turn,I,D,')'], {id(I),direction(D)}.
action(interact(I,O)) --> ['(',interact,I,O,')'], {id(I),id(O)}.
action(wait(I)) --> ['(',wait,I,')'], {id(I)}.
id(I):-integer(I),I>0.
direction(D):-memberchk(D,[north,south,east,west,up,down]).
coordinate(coord(X,Y,Z)):-integer(X),integer(Y),integer(Z).
inside(coord(X,Y,Z),bounds(A,B,C,D,E,F)):- X>=A,X=<B,Y>=C,Y=<D,Z>=E,Z=<F.
bounds_valid(bounds(A,B,C,D,E,F)):-all_ints([A,B,C,D,E,F]),A=<B,C=<D,E=<F.
voxel(V):-memberchk(V,[air,solid,floor,water,obstacle,resource(oxygen),resource(power),resource(food)]).
blocked(solid).
blocked(obstacle).
entity_valid(B,entity(I,P,vel(DX,DY,DZ),D,S,Dest)):-
  id(I),coordinate(P),inside(P,B),all_ints([DX,DY,DZ]),direction(D),
  memberchk(S,[idle,walking,interacting,stopped]),(Dest==none;coordinate(Dest),inside(Dest,B)).
object_valid(B,object(I,P,V,S)):-id(I),coordinate(P),inside(P,B),voxel(V),memberchk(S,[available,occupied,depleted]).
voxel_valid(B,v(P,V)):-coordinate(P),inside(P,B),voxel(V).
unique(X):-sort(X,S),length(X,N),length(S,N).
world_valid(W):-
 ground(W), W=world(B,V,E,O,T),bounds_valid(B),integer(T),T>=0,
 is_list(V),is_list(E),is_list(O),length(V,NV),NV=<4096,length(E,NE),NE=<256,length(O,NO),NO=<256,
 all_vox(B,V),all_entities(B,E),all_objects(B,O),
 findall(P,m_member(v(P,_),V),VP),unique(VP),
 findall(I,m_member(entity(I,_,_,_,_,_),E),EI),unique(EI),
 findall(P,m_member(entity(_,P,_,_,_,_),E),EP),unique(EP),
 findall(I,m_member(object(I,_,_,_),O),OI),unique(OI),
 findall(P,m_member(object(_,P,_,_),O),OP),unique(OP),
 \+ (m_member(P,EP),memberchk(P,OP)),
 \+ (m_member(P,EP),m_member(v(P,Vt),V),blocked(Vt)).
voxel_at(world(_,V,_,_,_),P,T):- (memberchk(v(P,T0),V)->T=T0;T=air).
% Rust sparse-voxel logical map port: replacement is not insertion; order canonical.
put_voxel(W,P,T,Out):-world_valid(W),W=world(B,V,E,O,S),coordinate(P),inside(P,B),voxel(T),
 (memberchk(entity(_,P,_,_,_,_),E),blocked(T)->fail;true),
 exclude_at(V,P,Rest),
 (T==air->New=Rest;sort([v(P,T)|Rest],New)),
 Out=world(B,New,E,O,S),world_valid(Out).
remove_voxel(W,P,Out):-put_voxel(W,P,air,Out).
exclude_at([],_,[]).
exclude_at([v(P,_)|Xs],P,Ys):-!,exclude_at(Xs,P,Ys).
exclude_at([X|Xs],P,[X|Ys]):-exclude_at(Xs,P,Ys).
dist2(coord(X,Y,Z),coord(A,B,C),R):-R is (X-A)^2+(Y-B)^2+(Z-C)^2.
radius_voxels(W,P,R,Vs):-world_valid(W),coordinate(P),integer(R),R>=0,
 W=world(_,V,_,_,_),R2 is R*R,
 findall(v(Q,T),(m_member(v(Q,T),V),dist2(P,Q,D),D=<R2),Raw),sort(Raw,Vs).

get_entity(world(_,_,Es,_,_),I,E):-memberchk(entity(I,P,V,D,S,A),Es),E=entity(I,P,V,D,S,A).
get_object(world(_,_,_,Os,_),I,O):-memberchk(object(I,P,T,S),Os),O=object(I,P,T,S).
replace_entity(world(B,V,E,O,T),entity(I,P,Vel,D,S,A),world(B,V,Es,O,T)):-
 m_select(entity(I,_,_,_,_,_),E,R),sort([entity(I,P,Vel,D,S,A)|R],Es).
replace_object(world(B,V,E,O,T),object(I,P,C,S),world(B,V,E,Os,T)):-
 m_select(object(I,_,_,_),O,R),sort([object(I,P,C,S)|R],Os).
collision(W,I,P,C):-W=world(_,_,E,O,_),
 (voxel_at(W,P,V),blocked(V)->C=voxel_collision;
  m_member(entity(J,P,_,_,_,_),E),J\=I->C=entity_collision(J);
  m_member(object(J,P,_,_),O)->C=object_collision(J)).
delta(coord(X,Y,Z),coord(A,B,C),vel(DX,DY,DZ)):-DX is A-X,DY is B-Y,DZ is C-Z.
adjacent(coord(X,Y,Z),coord(A,B,C)):-1 is abs(X-A)+abs(Y-B)+abs(Z-C).
apply_action(A,W,Out,Events):-
 ground(A),world_valid(W),
 once(step(A,W,Out,Events)),world_valid(Out).
step(move(I,P),W,Out,Events):-id(I),coordinate(P),W=world(B,_,_,_,_),!,
 (get_entity(W,I,entity(I,Old,_,D,_,_))->
    (\+inside(P,B)->Out=W,Events=[rejected(I,out_of_bounds(P))];
      collision(W,I,P,C)->Out=W,Events=[collision(I,P,C)];
      delta(Old,P,V),replace_entity(W,entity(I,P,V,D,walking,P),Out),Events=[entity_moved(I,Old,P)])
 ; Out=W,Events=[rejected(I,entity_not_found(I))]).
step(stop(I),W,Out,Events):-id(I),!,
 (get_entity(W,I,entity(I,P,_,D,_,_))->replace_entity(W,entity(I,P,vel(0,0,0),D,stopped,none),Out),Events=[entity_stopped(I,P)];
  Out=W,Events=[rejected(I,entity_not_found(I))]).
step(turn(I,D),W,Out,Events):-id(I),direction(D),!,
 (get_entity(W,I,entity(I,P,V,_,S,A))->replace_entity(W,entity(I,P,V,D,S,A),Out),Events=[];
  Out=W,Events=[rejected(I,entity_not_found(I))]).
step(interact(I,O),W,Out,Events):-id(I),id(O),!,
 (\+get_entity(W,I,_)->Out=W,Events=[rejected(I,entity_not_found(I))];
  \+get_object(W,O,_)->Out=W,Events=[rejected(I,object_not_found(O))];
  get_entity(W,I,entity(I,P,_,_,_,_)),get_object(W,O,object(O,Q,V,S)),
  (adjacent(P,Q),S==available->replace_object(W,object(O,Q,V,occupied),Out),
    Events=[interaction_started(I,O),object_state_changed(O,occupied),interaction_completed(I,O)];
   Out=W,Events=[rejected(I,interaction_failed(O))])).
step(wait(I),W,W,[]):-id(I),!. % historical wait is a no-op.
step(_,W,W,[rejected(invalid_action)]).
simulation_tick(Actions,W,Out,[tick_completed(N)|Events]):-
 ground(Actions),is_list(Actions),length(Actions,L),L=<256,world_valid(W),
 steps(Actions,W,Mid,Events),Mid=world(B,V,E,O,T),N is T+1,Out=world(B,V,E,O,N).
steps([],W,W,[]).
steps([A|As],W,Out,Events):-apply_action(A,W,Next,E),steps(As,Next,Out,Rest),m_append(E,Rest,Events).
% Minimal closed recursion; no package autoload is required.
all_ints([]).
all_ints([X|Xs]):-integer(X),all_ints(Xs).
all_vox(_,[]).
all_vox(B,[V|Vs]):-voxel_valid(B,V),all_vox(B,Vs).
all_entities(_,[]).
all_entities(B,[E|Es]):-entity_valid(B,E),all_entities(B,Es).
all_objects(_,[]).
all_objects(B,[O|Os]):-object_valid(B,O),all_objects(B,Os).
m_member(X,[X|_]).
m_member(X,[_|Xs]):-m_member(X,Xs).
m_select(X,[X|Xs],Xs).
m_select(X,[Y|Xs],[Y|Ys]):-m_select(X,Xs,Ys).
m_append([],Xs,Xs).
m_append([X|Xs],Ys,[X|Zs]):-m_append(Xs,Ys,Zs).
