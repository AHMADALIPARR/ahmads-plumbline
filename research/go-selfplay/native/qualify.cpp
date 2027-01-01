// SPDX-License-Identifier: AGPL-3.0-only
// Independent bounded board-game test oracle, not a production evaluator.
#include "go_board.hpp"
#include "mcts.hpp"
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdlib>
#include <iostream>
#include <map>
#include <set>
#include <stdexcept>
#include <string>
#include <vector>

using az::GoBoard;
static void require(bool ok, const char* why) {
    if (!ok) throw std::runtime_error(why);
}
// Exact position identities, independent bitmask flood fill, integer half-points.
// Pass is exempt from positional repetition. Empty dead removal ends the game.
struct Ref {
    int w, n, player=1, passes=0, ko=-1, komi2=1;
    unsigned black=0, white=0;
    std::set<std::pair<unsigned,unsigned>> history{{0,0}};
    explicit Ref(int width):w(width),n(width*width) {}
    unsigned all() const { return (1u<<n)-1; }
    unsigned adjacent(unsigned bits) const {
        unsigned r=0;
        for(int i=0;i<n;++i) if(bits&(1u<<i)) {
            if(i/w>0) r|=1u<<(i-w);
            if(i/w+1<w) r|=1u<<(i+w);
            if(i%w>0) r|=1u<<(i-1);
            if(i%w+1<w) r|=1u<<(i+1);
        }
        return r;
    }
    unsigned component(unsigned seed,unsigned allowed) const {
        for(;;) {
            unsigned next=seed|(adjacent(seed)&allowed);
            if(next==seed) return seed;
            seed=next;
        }
    }
    static int count(unsigned x) { int n=0; for(;x;x&=x-1) ++n; return n; }
    int at(int i) const {return (black&(1u<<i)) ? 1 : (white&(1u<<i)) ? -1 : 0;}
    bool terminal() const {return passes>=2;}
    // Return status independent of native reason ordering; leave receiver unchanged on reject.
    std::string step(int a, Ref& r, int& captured) const {
        r=*this; captured=0;
        if(terminal()) return "ended";
        if(a==n) {++r.passes; r.player=-player; r.ko=-1; return "ok";}
        if(a<0||a>=n) return "range";
        unsigned bit=1u<<a, mine=player==1?black:white, theirs=player==1?white:black;
        if((mine|theirs)&bit) return "occupied";
        if(a==ko) return "ko";
        mine|=bit;
        unsigned pending=theirs, removed=0;
        while(pending) {
            unsigned g=component(pending&(~pending+1u),theirs);
            pending&=~g;
            if(!(adjacent(g)&(all()&~(mine|theirs)))) removed|=g;
        }
        theirs&=~removed;
        unsigned own=component(bit,mine);
        unsigned libs=adjacent(own)&(all()&~(mine|theirs));
        if(!libs) return "suicide";
        r.black=player==1?mine:theirs; r.white=player==1?theirs:mine;
        if(history.count({r.black,r.white})) {r=*this;return "superko";}
        captured=count(removed);
        r.ko=-1;
        if(captured==1&&count(own)==1&&count(libs)==1)
            for(int i=0;i<n;++i) if(removed&(1u<<i)) r.ko=i;
        r.history.insert({r.black,r.white}); r.passes=0; r.player=-player;
        return "ok";
    }
    std::vector<int> legal() const {
        std::vector<int> a;
        for(int i=0;i<=n;++i) {Ref r=*this;int c; if(step(i,r,c)=="ok") a.push_back(i);}
        return a;
    }
    int score2() const {
        int b=count(black),wht=count(white);
        unsigned remaining=all()&~(black|white);
        while(remaining) {
            unsigned g=component(remaining&(~remaining+1u),remaining);
            remaining&=~g;
            unsigned edge=adjacent(g);
            if((edge&black)&&!(edge&white)) b+=count(g);
            if((edge&white)&&!(edge&black)) wht+=count(g);
        }
        return 2*(b-wht)-komi2;
    }
};
struct Counts {
    long long states=0,actions=0,accepted=0,cap=0,cap_report=0,ended=0;
    std::map<std::string,long long> rejected;
} counts;
static void same(const Ref& r,const GoBoard& b) {
    require(r.w==b.size()&&r.n==b.n(),"dimensions");
    require(r.player==int(b.to_play())&&r.passes==b.passes(),"turn/pass");
    require(r.ko==b.ko_point().value_or(-1),"ko point");
    for(int i=0;i<r.n;++i) require(r.at(i)==b.stone_at(i),"stone");
    require(float(r.score2())==2*b.outcome(),"area score");
}
static void audit(const Ref& r,GoBoard b,int depth) {
    ++counts.states; same(r,b);
    if(r.terminal()) {
        require(b.in_dead_removal_phase()&&b.legal_moves().empty(),"dead removal phase");
        b.remove_dead({}); require(b.is_terminal(),"terminal finalize");
        same(r,b); ++counts.ended; return;
    }
    require(!b.is_terminal()&&!b.in_dead_removal_phase(),"unexpected terminal");
    require(b.legal_moves()==r.legal(),"independent legal set");
    same(r,b);
    for(int a=-1;a<=r.n+1;++a) {
        ++counts.actions; Ref next=r; int cap=0;
        std::string verdict=r.step(a,next,cap);
        GoBoard copy=b; auto got=copy.play(a);
        require(got.ok==(verdict=="ok"),"action parity");
        if(!got.ok) {require(got.message==verdict,"reject reason");same(r,copy);++counts.rejected[verdict];continue;}
        ++counts.accepted; same(next,copy);
        if(cap>0) {++counts.cap; if(got.captured!=cap) ++counts.cap_report;}
        if(depth>0) audit(next,copy,depth-1);
        same(r,b);
    }
}
static long long nodes=0;
static int negamax(const Ref& r,int depth) {
    ++nodes;
    if(!depth||r.terminal()) return r.player*r.score2();
    int best=-10000;
    for(int a:r.legal()) {Ref next=r;int cap;require(r.step(a,next,cap)=="ok","exact successor");best=std::max(best,-negamax(next,depth-1));}
    return best;
}
static std::map<int,int> exact(const Ref& r,int depth) {
    std::map<int,int> scores; nodes=1;
    for(int a:r.legal()) {Ref next=r;int cap;require(r.step(a,next,cap)=="ok","exact root");scores[a]=-negamax(next,depth-1);}
    return scores;
}
static std::pair<Ref,GoBoard> position(int w,const std::vector<int>& moves) {
    Ref r(w);GoBoard b(w,0.5f);
    for(int a:moves) {Ref next=r;int cap;require(r.step(a,next,cap)=="ok","fixture illegal");require(b.play(a).ok,"native fixture");r=next;}
    same(r,b);return {r,b};
}
static int validate_policy(const std::vector<float>& p,const std::map<int,int>& scores,int n) {
    require(p.size()==size_t(n+1),"policy shape");
    double total=0; int arg=-1;
    for(int a=0;a<=n;++a) {
        require(std::isfinite(p[a])&&p[a]>=0,"finite nonnegative policy");
        if(!scores.count(a)) require(p[a]==0,"illegal policy mass");
        total+=p[a]; if(p[a]>0&&(arg<0||p[a]>p[arg])) arg=a;
    }
    require(std::abs(total-1)<1e-6&&arg>=0&&scores.count(arg),"positive normalized legal policy");
    return arg;
}
static bool find_repeat(const Ref& r,int depth,long long& budget,std::vector<int>& path,int& rejected) {
    if(--budget<0||r.terminal()) return false;
    for(int a=0;a<r.n;++a) {Ref next=r;int cap; if(r.step(a,next,cap)=="superko"){rejected=a;return true;}}
    if(!depth) return false;
    for(int a:r.legal()){Ref next=r;int cap;r.step(a,next,cap);path.push_back(a);
        if(find_repeat(next,depth-1,budget,path,rejected))return true;
        path.pop_back();if(budget<0)return false;}
    return false;
}
using Clock=std::chrono::steady_clock;
int main(int argc,char** argv) {
    try {
        bool timed=argc==2&&std::string(argv[1])=="--timed";
        require(argc==1||timed,"argument");
        if(!timed) {
            audit(Ref(2),GoBoard(2,0.5f),5);
            audit(Ref(3),GoBoard(3,0.5f),3);
            auto [kr,kb]=position(4,{1,5,4,2,9,7,16,10,6});
            require(kr.ko==5,"ko fixture");audit(kr,kb,0);
            require(kb.play(5).message=="ko","native ko rejection");
            std::cout<<"KO_FIXTURE\t1\n";
            long long limit=200000;std::vector<int> path;int forbidden=-1;
            bool found=find_repeat(Ref(2),12,limit,path,forbidden);
            if(!found){limit=200000;path.clear();found=find_repeat(Ref(3),10,limit,path,forbidden);
                if(found){auto [rr,bb]=position(3,path);audit(rr,bb,0);require(bb.play(forbidden).message=="superko","native superko");}}
            else {auto [rr,bb]=position(2,path);audit(rr,bb,0);require(bb.play(forbidden).message=="superko","native superko");}
            require(found,"superko fixture search cutoff");
            std::cout<<"SUPERKO_FIXTURE\t";for(int x:path)std::cout<<x<<",";std::cout<<"reject="<<forbidden<<"\n";
            std::cout<<"STATES\t"<<counts.states<<"\nACTION_COMPARISONS\t"<<counts.actions<<"\nACCEPTED\t"<<counts.accepted<<"\nCAPTURES\t"<<counts.cap<<"\nCAPTURE_REPORT_MISMATCH\t"<<counts.cap_report<<"\nFINALIZATIONS\t"<<counts.ended<<"\n";
            for(auto& [k,v]:counts.rejected) std::cout<<"REJECT_"<<k<<"\t"<<v<<"\n";
            require(counts.cap_report>0,"missing original capture report witness");
            // Original finalized board still accepts pass; keep this counterexample.
            GoBoard b(2,0.5f); b.play(4);b.play(4);b.remove_dead({});
            require(b.is_terminal()&&b.play(4).ok,"finalized pass witness changed");
            std::cout<<"FINALIZED_PASS_ACCEPTED\t1\n";
            GoBoard p(2,0.5f);p.play(4);p.play(4);
            require(!p.is_terminal()&&p.legal_moves().empty(),"phase witness");
            az::MCTS m(az::random_evaluator);
            auto zero=m.search(p,8,false);
            require(std::all_of(zero.begin(),zero.end(),[](float x){return x==0;}),"empty policy witness");
            std::cout<<"DEAD_PHASE_ZERO_POLICY\t1\n";
        }
        const std::vector<std::pair<int,std::vector<int>>> fixtures={
            {2,{}},{2,{0}},{2,{0,1}},{2,{0,1,2}},{2,{0,4}},{2,{4}},
            {3,{}},{3,{4}},{3,{0,4,1}},{3,{4,0,1,2}},{3,{0,1,3,4}},{3,{4,9}}
        };
        if(timed) std::cout<<"fixture\tmethod\tbudget\tsample\tns\n";
        else std::cout<<"fixture\twidth\thorizon\tlegal\texact_nodes\tbudget\teval_calls\tpositive_support\tbest_score2\tselected\tselected_score2\tgap2\n";
        int optimal=0,total=0,masked=0;
        for(size_t i=0;i<fixtures.size();++i) {
            auto [r,b]=position(fixtures[i].first,fixtures[i].second);
            int horizon=3;auto scores=exact(r,horizon); long long exact_nodes=nodes;
            int best=-10000;for(auto& [a,v]:scores) { (void)a;best=std::max(best,v);}
            if(timed) for(int rep=1;rep<=5;++rep) {
                auto t=Clock::now();auto again=exact(r,horizon);
                auto ns=std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-t).count();
                require(again==scores,"timed exact parity");
                std::cout<<i<<"\texact\t"<<horizon<<"\t"<<rep<<"\t"<<ns<<"\n";
            }
            for(int budget:{8,32,128}) {
                int evals=0;
                az::Evaluator policy=[&](const GoBoard& s){++evals;return az::random_evaluator(s);};
                az::MCTS m(policy);
                auto v=m.search(b,budget,false);
                int a=validate_policy(v,scores,r.n);
                int support=int(std::count_if(v.begin(),v.end(),[](float x){return x>0;}));
                require(evals<=budget+1,"evaluation budget");
                same(r,b); ++total;if(scores.at(a)==best)++optimal;
                if(!timed) std::cout<<i<<"\t"<<r.w<<"\t"<<horizon<<"\t"<<scores.size()<<"\t"<<exact_nodes<<"\t"<<budget<<"\t"<<evals<<"\t"<<support<<"\t"<<best<<"\t"<<a<<"\t"<<scores.at(a)<<"\t"<<best-scores.at(a)<<"\n";
                if(timed) for(int rep=1;rep<=5;++rep) {
                    az::MCTS fresh(az::random_evaluator);
                    auto t=Clock::now();auto again=fresh.search(b,budget,false);
                    auto ns=std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-t).count();
                    require(again==v,"timed search parity");
                    std::cout<<i<<"\tmcts\t"<<budget<<"\t"<<rep<<"\t"<<ns<<"\n";
                }
                // An evaluator deliberately prefers illegal actions; native masking
                // must exclude them, independently checked against the full history oracle.
                az::MCTS hostile([](const GoBoard& s){
                    std::vector<float> p(s.n()+1,1000.f);
                    for(int x:s.legal_moves()) p[x]=1.f;
                    return std::make_pair(p,0.f);
                });
                validate_policy(hostile.search(b,budget,false),scores,r.n); ++masked;
            }
        }
        if(!timed) std::cout<<"EXACT_HORIZON_OPTIMAL\t"<<optimal<<"/"<<total<<"\nILLEGAL_PRIOR_MASK\t"<<masked<<"/"<<total<<"\n";
        return 0;
    } catch(const std::exception& e) {std::cerr<<"FAIL: "<<e.what()<<"\n";return 1;}
}
