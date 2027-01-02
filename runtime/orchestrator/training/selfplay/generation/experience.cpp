// SPDX-License-Identifier: AGPL-3.0-only
// AZ-005: synthetic board-game experience only. No training or authority.
#include "go_board.hpp"
#include "mcts.hpp"
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <numeric>
#include <random>
#include <set>
#include <stdexcept>
#include <string>
#include <vector>
using az::GoBoard;
static void require(bool ok,const char* why){if(!ok)throw std::runtime_error(why);}
static int sign(int n){return (n>0)-(n<0);}
struct Ref {
    int w,n,komi2,side=1,passes=0,ko=-1;
    unsigned b=0,c=0;
    std::set<std::pair<unsigned,unsigned>> seen{{0,0}};
    Ref(int width,int k):w(width),n(width*width),komi2(k){}
    unsigned all()const{return (1u<<n)-1;}
    unsigned adj(unsigned mask)const{unsigned r=0;for(int i=0;i<n;++i)if(mask&(1u<<i)){
        if(i/w)r|=1u<<(i-w);
        if(i/w+1<w)r|=1u<<(i+w);
        if(i%w)r|=1u<<(i-1);
        if(i%w+1<w)r|=1u<<(i+1);
    }return r;}
    unsigned group(unsigned x,unsigned allowed)const{for(;;){unsigned y=x|(adj(x)&allowed);if(y==x)return x;x=y;}}
    static int count(unsigned x){int r=0;for(;x;x&=x-1)++r;return r;}
    bool step(int a,Ref& next,int& cap)const{
        next=*this;cap=0;if(passes>=2||a<0||a>n)return false;
        if(a==n){++next.passes;next.ko=-1;next.side=-side;return true;}
        unsigned bit=1u<<a;if((b|c)&bit||a==ko)return false;
        unsigned own=(side==1?b:c)|bit,opp=side==1?c:b,remaining=opp,dead=0;
        while(remaining){unsigned g=group(remaining&-remaining,opp);remaining&=~g;if(!(adj(g)&(all()&~(own|opp))))dead|=g;}
        opp&=~dead;unsigned g=group(bit,own),libs=adj(g)&(all()&~(own|opp));if(!libs)return false;
        next.b=side==1?own:opp;next.c=side==1?opp:own;
        if(seen.count({next.b,next.c}))return false;
        cap=count(dead);next.ko=-1;if(cap==1&&count(g)==1&&count(libs)==1)for(int i=0;i<n;++i)if(dead&(1u<<i))next.ko=i;
        next.seen.insert({next.b,next.c});next.passes=0;next.side=-side;return true;
    }
    std::vector<int> mask()const{std::vector<int> r(n+1);for(int a=0;a<=n;++a){Ref q=*this;int k;r[a]=step(a,q,k);}return r;}
    std::string board()const{std::string r;for(int i=0;i<n;++i)r+=(b&(1u<<i))?'B':(c&(1u<<i))?'W':'.';return r;}
    int score2()const{int x=count(b)-count(c);unsigned e=all()&~(b|c);while(e){unsigned g=group(e&-e,e);e&=~g;bool B=adj(g)&b,C=adj(g)&c;if(B&&!C)x+=count(g);if(C&&!B)x-=count(g);}return 2*x-komi2;}
};
static std::string board(const GoBoard& b){std::string r;for(int i=0;i<b.n();++i)r+=b.stone_at(i)==1?'B':b.stone_at(i)==-1?'W':'.';return r;}
static std::vector<int> mask(const GoBoard& b){std::vector<int> r(b.n()+1);for(int a:b.legal_moves()){require(a>=0&&a<=b.n()&&!r[a],"native mask");r[a]=1;}return r;}
struct Row {std::string pre,post;int side,passes,ko,action,captures,z=2;std::vector<int> legal,visits;};
struct Game {int id,w,k,budget,limit;uint32_t seed;std::vector<Row> rows;bool finished=false;int score2=0;};
// Exact unbiased bounded draw from the specified MT19937 word stream.
static int draw(std::mt19937& rng,int n){uint64_t bound=(uint64_t(1)<<32)/n*n,x;do{x=rng();}while(x>=bound);return int(x%n);}
static int select(const std::vector<int>& v,int ticket){for(size_t a=0;a<v.size();++a){ticket-=v[a];if(ticket<0)return int(a);}throw std::runtime_error("empty distribution");}
static Game generate(Game g){GoBoard b(g.w,float(g.k)/2);std::mt19937 rng(g.seed);
    for(int t=0;t<g.limit&&!b.in_dead_removal_phase();++t){
        Row r{};r.pre=board(b);r.side=int(b.to_play());r.passes=b.passes();r.ko=b.ko_point().value_or(-1);r.legal=mask(b);
        az::MCTS m([](const GoBoard& s){require(!s.is_terminal()&&!s.in_dead_removal_phase(),"terminal evaluator invoked");return az::random_evaluator(s);});
        auto p=m.search(b,g.budget,false);require(p.size()==r.legal.size(),"policy length");
        for(size_t i=0;i<p.size();++i){require(std::isfinite(p[i])&&p[i]>=0&&p[i]<=1,"policy range");int n=int(std::lround(p[i]*g.budget));require(p[i]==float(n)/g.budget,"visit reconstruction");r.visits.push_back(n);}
        require(std::accumulate(r.visits.begin(),r.visits.end(),0)==g.budget,"visit budget");
        r.action=select(r.visits,draw(rng,g.budget));require(r.legal.at(r.action),"selected illegal");auto v=b.play(r.action);require(v.ok,"native rejected selected move");r.captures=v.captured;r.post=board(b);g.rows.push_back(r);
    }
    g.finished=b.in_dead_removal_phase();if(g.finished){b.remove_dead({});require(b.is_terminal()&&b.legal_moves().empty(),"finalize");g.score2=int(2*b.outcome());for(auto& r:g.rows)r.z=r.side*sign(g.score2);}return g;
}
static void verify(const Game& g){Ref r(g.w,g.k);std::mt19937 rng(g.seed);require(g.rows.size()<=size_t(g.limit),"limit");
    for(const auto& s:g.rows){require(r.passes<2&&s.pre==r.board()&&s.side==r.side&&s.passes==r.passes&&s.ko==r.ko,"pre-state/history");require(s.legal==r.mask()&&s.visits.size()==s.legal.size(),"legal mask");
        int sum=0;for(size_t a=0;a<s.visits.size();++a){int v=s.visits[a];require(v>=0&&v<=g.budget&&(!v||s.legal[a]),"policy support");sum+=v;}require(sum==g.budget,"policy sum");require(s.action==select(s.visits,draw(rng,g.budget)),"seeded selection");
        Ref next=r;int cap;require(r.step(s.action,next,cap)&&cap==s.captures&&next.board()==s.post,"successor/capture");r=next;
    }
    require(g.finished==(r.passes==2),"termination");require(g.finished?g.score2==r.score2():g.rows.size()==size_t(g.limit)&&g.score2==0,"terminal score/cap");
    for(const auto& s:g.rows)require(s.z==(g.finished?s.side*sign(r.score2()):2),"value perspective");
}
static std::string csv(const std::vector<int>& v){std::string s;for(int x:v){if(!s.empty())s+=',';s+=std::to_string(x);}return s;}
int main(int argc,char** argv){try{require(argc==2,"output path required");std::ofstream f(argv[1]);require(bool(f),"output open");
    f<<"game\twidth\tkomi2\tbudget\tlimit\tseed\tply\tpre\tside\tpasses\tko\tlegal\tvisits\taction\tcaptures\tpost\tstatus\tscore2\tz\n";
    int id=0,finished=0,truncated=0,rows=0,eligible=0,quarantine=0,captures=0,passes=0,draws=0,black=0,white=0;std::vector<Game> games;
    for(int w:{2,3})for(int budget:{8,32,128})for(int k:{0,1})for(uint32_t seed:{7u,42u,97u})games.push_back(generate(Game{++id,w,k,budget,w==2?64:128,seed,{}}));
    for(int w:{2,3})games.push_back(generate(Game{++id,w,1,8,1,11,{}}));
    for(const auto& g:games){verify(g);if(g.finished){++finished;eligible+=g.rows.size();draws+=g.score2==0;black+=g.score2>0;white+=g.score2<0;}else{++truncated;quarantine+=g.rows.size();}
        int t=0;for(const auto& s:g.rows){++rows;captures+=s.captures;passes+=s.action==g.w*g.w;f<<g.id<<'\t'<<g.w<<'\t'<<g.k<<'\t'<<g.budget<<'\t'<<g.limit<<'\t'<<g.seed<<'\t'<<t++<<'\t'<<s.pre<<'\t'<<s.side<<'\t'<<s.passes<<'\t'<<s.ko<<'\t'<<csv(s.legal)<<'\t'<<csv(s.visits)<<'\t'<<s.action<<'\t'<<s.captures<<'\t'<<s.post<<'\t'<<(g.finished?"COMPLETE":"TRUNCATED")<<'\t'<<(g.finished?std::to_string(g.score2):"NA")<<'\t'<<(g.finished?std::to_string(s.z):"NA")<<'\n';}}
    f.close();require(bool(f),"output write");int negatives=0;auto reject=[&](Game g){try{verify(g);}catch(const std::runtime_error&){++negatives;return;}throw std::runtime_error("tamper accepted");};
    auto it=std::find_if(games.begin(),games.end(),[](const Game& g){return g.finished;});require(it!=games.end(),"no completed games");auto full=*it;
    auto x=full;x.rows[0].z=2;reject(x);x=full;x.rows[0].visits[0]++;reject(x);x=full;x.rows[0].post="invalid";reject(x);x=full;x.rows[0].side=-x.rows[0].side;reject(x);x=full;x.rows.pop_back();reject(x);x=full;x.rows[0].action=-1;reject(x);x=full;x.score2++;reject(x);x=games.back();x.rows[0].z=0;reject(x);x=games.back();x.finished=true;reject(x);
    std::cout<<"games\t"<<games.size()<<"\ncomplete\t"<<finished<<"\ntruncated\t"<<truncated<<"\nrows\t"<<rows<<"\ncomplete_rows\t"<<eligible<<"\nquarantined_rows\t"<<quarantine<<"\ncaptured_stones\t"<<captures<<"\npasses\t"<<passes<<"\nblack_wins\t"<<black<<"\nwhite_wins\t"<<white<<"\ndraws\t"<<draws<<"\nnegative_controls\t"<<negatives<<"\nstatus\tUNADMITTED\n";
    return 0;}catch(const std::exception& e){std::cerr<<e.what()<<'\n';return 1;}}
