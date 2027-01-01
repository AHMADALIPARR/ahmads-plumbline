// SPDX-License-Identifier: AGPL-3.0-only
// Bounded independent 2x2 reference; original source untouched.
#include "go_board.hpp"
#include "mcts.hpp"
#include <array>
#include <set>
#include <vector>
#include <iostream>
#include <algorithm>
#include <cmath>
#include <stdexcept>
#include <numeric>
using namespace az;
void require(bool b,const char* msg){if(!b)throw std::runtime_error(msg);}
constexpr unsigned all=15;
unsigned adj(unsigned m){return (((m&5)<<1)|((m&10)>>1)|((m&3)<<2)|((m&12)>>2))&all;}
unsigned group(unsigned seed,unsigned color){unsigned g=seed;for(;;){unsigned n=g|(adj(g)&color);if(n==g)return g;g=n;}}
unsigned count(unsigned x){unsigned n=0;while(x){n+=x&1;x>>=1;}return n;}
struct Ref {
 unsigned b=0,w=0;int side=1,passes=0;std::set<unsigned> seen{0};
 unsigned key()const{return b|(w<<4);}
 int at(int i)const{return (b&(1u<<i))?1:(w&(1u<<i))?-1:0;}
 bool step(int a,Ref& out,unsigned& captured)const{
  out=*this;captured=0;if(passes==2||a<0||a>4)return false;
  if(a==4){out.passes++;out.side=-side;return true;}
  unsigned bit=1u<<a;if((b|w)&bit)return false;
  unsigned own=(side==1?b:w)|bit,opp=side==1?w:b;
  unsigned remain=opp,dead=0;
  while(remain){unsigned g=group(remain&-remain,opp);remain&=~g;if(!(adj(g)&(all&~(own|opp))))dead|=g;}
  opp&=~dead;captured=count(dead);
  if(!(adj(group(bit,own))&(all&~(own|opp))))return false;
  if(side==1){out.b=own;out.w=opp;}else{out.b=opp;out.w=own;}
  if(seen.count(out.key()))return false;
  out.seen.insert(out.key());out.side=-side;out.passes=0;return true;
 }
 int score2()const{int s=int(count(b))-int(count(w));unsigned empty=all&~(b|w);while(empty){unsigned g=group(empty&-empty,empty);empty&=~g;bool B=adj(g)&b,W=adj(g)&w;if(B&&!W)s+=count(g);if(W&&!B)s-=count(g);}return 2*s-1;}
 std::vector<int> legal()const{std::vector<int> v;for(int a=0;a<=4;++a){Ref n;unsigned c;if(step(a,n,c))v.push_back(a);}return v;}
};
struct Counts{unsigned long states=0,active=0,pending=0,actions=0,captures=0,cap_bad=0,negative=0;};Counts counts;
void same(const GoBoard& g,const Ref& r){require(g.passes()==r.passes,"passes");require(int(g.to_play())==r.side,"side");for(int i=0;i<4;++i)require(g.stone_at(i)==r.at(i),"stone");require(g.outcome()*2==r.score2(),"score");require(g.in_dead_removal_phase()==(r.passes==2),"phase");}
void walk(GoBoard g,const Ref& r,int depth){++counts.states;same(g,r);if(r.passes==2){++counts.pending;require(g.legal_moves().empty(),"pending legal");for(int a=-1;a<=5;++a){auto c=g;auto z=c.play(a);require(!z.ok&&z.captured==0,"pending action");same(c,r);}g.remove_dead({});require(g.is_terminal()&&g.legal_moves().empty(),"finalized legal");for(int a=-1;a<=5;++a){auto c=g;auto z=c.play(a);require(!z.ok&&z.captured==0,"finalized action");require(c.is_terminal()&&c.passes()==r.passes&&int(c.to_play())==r.side&&c.outcome()*2==r.score2(),"terminal unchanged");for(int i=0;i<4;++i)require(c.stone_at(i)==r.at(i),"terminal stones");}return;}++counts.active;auto legal=g.legal_moves();require(legal==r.legal(),"legal mismatch");same(g,r);for(int a=-1;a<=5;++a){Ref n;unsigned cap;bool ok=r.step(a,n,cap);auto c=g;auto result=c.play(a);++counts.actions;require(ok==result.ok,"play legality");if(!ok){++counts.negative;same(c,r);continue;}same(c,n);if(cap){++counts.captures;}if(result.captured!=int(cap))++counts.cap_bad;if(depth>0)walk(c,n,depth-1);}}
int value(const Ref& r,int depth,unsigned long& nodes){++nodes;if(!depth||r.passes==2){int s=r.side*r.score2();return (s>0)-(s<0);}int best=-2;for(int a:r.legal()){Ref n;unsigned cap;require(r.step(a,n,cap),"reference step");best=std::max(best,-value(n,depth-1,nodes));}return best;}
struct Row {GoBoard g;Ref r;};
void roots(std::vector<Row>& rows,GoBoard g,Ref r,int depth){if(r.passes==2)return;rows.push_back({g,r});if(!depth)return;for(int a:r.legal()){Ref n;unsigned cap;require(r.step(a,n,cap),"root step");auto c=g;require(c.play(a).ok,"root play");roots(rows,c,n,depth-1);}}
int main(){
 GoBoard g(2,0.5f);Ref r;walk(g,r,6);require(counts.cap_bad==0,"capture accounting");
 std::cout<<"states="<<counts.states<<" active="<<counts.active<<" pending="<<counts.pending<<" actions="<<counts.actions<<" rejected="<<counts.negative<<" captures="<<counts.captures<<" capture_count_mismatches="<<counts.cap_bad<<"\n";
 std::vector<Row> positions;roots(positions,g,r,2);
 std::cout<<"search_roots="<<positions.size()<<"\n";
 unsigned long nodes=0;std::array<int,3> optimal{},regret{},legalChecks{},hostileChecks{};
 const int budgets[3]={8,32,128};
 for(auto& p:positions){auto legal=p.r.legal();std::array<int,5> vals{};int best=-2;for(int a:legal){Ref n;unsigned cap;require(p.r.step(a,n,cap),"minimax step");vals[a]=-value(n,3,nodes);best=std::max(best,vals[a]);}
  for(int k=0;k<3;++k){MCTS m(random_evaluator);auto pi=m.search(p.g,budgets[k]);require(pi.size()==5,"policy size");float sum=0;for(int i=0;i<5;++i){require(std::isfinite(pi[i])&&pi[i]>=0,"policy finite");if(std::find(legal.begin(),legal.end(),i)==legal.end())require(pi[i]==0,"illegal support");sum+=pi[i];}require(std::abs(sum-1)<1e-6,"normalization");++legalChecks[k];int a=int(std::max_element(pi.begin(),pi.end())-pi.begin());require(std::find(legal.begin(),legal.end(),a)!=legal.end(),"illegal argmax");optimal[k]+=vals[a]==best;regret[k]+=best-vals[a];same(p.g,p.r);
   MCTS biased([](const GoBoard& b){auto l=b.legal_moves();std::vector<float> prior(b.n()+1,1000.f);for(int a:l)prior[a]=1.f;return std::make_pair(prior,0.f);});auto q=biased.search(p.g,budgets[k]);float qsum=0;for(int i=0;i<5;++i){require(std::isfinite(q[i])&&q[i]>=0,"biased finite");if(std::find(legal.begin(),legal.end(),i)==legal.end())require(q[i]==0,"biased illegal support");qsum+=q[i];}require(std::abs(qsum-1)<1e-6,"biased normalization");++hostileChecks[k];same(p.g,p.r);
  }
 }
 std::cout<<"reference_minimax_nodes="<<nodes<<" horizon=4 plies cutoff=area-sign komi=0.5\n";
 for(int k=0;k<3;++k)std::cout<<"budget="<<budgets[k]<<" legal="<<legalChecks[k]<<" biased="<<hostileChecks[k]<<" horizon_optimal="<<optimal[k]<<" regret_sum="<<regret[k]<<"\n";
 auto terminal=g;require(terminal.play(4).ok&&terminal.play(4).ok,"passes");int pending_calls=0;MCTS observer([&](const GoBoard& b){if(b.in_dead_removal_phase())++pending_calls;return random_evaluator(b);});auto none=observer.search(terminal,8);require(none.size()==5&&std::all_of(none.begin(),none.end(),[](float x){return x==0.f;})&&pending_calls==0,"pending policy");auto direct=random_evaluator(terminal);require(direct.first==none&&direct.second==0.f,"empty evaluator");terminal.remove_dead({});require(terminal.is_terminal(),"terminal after clear");auto l=terminal.legal_moves();auto z=terminal.play(0);require(l.empty()&&!z.ok&&terminal.is_terminal(),"finalized rejection");auto final=observer.search(terminal,8);require(final==none&&pending_calls==0,"finalized policy");std::cout<<"pending_evaluator_calls="<<pending_calls<<" finalized_terminal_legal_actions="<<l.size()<<" finalized_terminal_play_accepted="<<z.ok<<"\n";
 GoBoard one(2,0.5f);require(one.play(0).ok&&one.play(4).ok,"scoring fixture");int calls=0;MCTS check([&](const GoBoard& b){require(!b.in_dead_removal_phase()&&!b.is_terminal(),"scored leaf evaluated");++calls;auto p=random_evaluator(b);p.first[b.pass_move()]=1.f;return p;});auto q=check.search(one,128);require(calls>0&&q.size()==5&&q[4]>0.f,"pass branch");std::cout<<"terminal_descendant_evaluator_guard=PASS\n";
}
