// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
#include <algorithm>
#include <array>
#include <cmath>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

struct Photon { long double pt, eta, phi; };
using Four = std::array<long double,4>;
static Four four(Photon p) {
    return {p.pt*std::cosh(p.eta), p.pt*std::cos(p.phi),
            p.pt*std::sin(p.phi), p.pt*std::sinh(p.eta)};
}
static long double mass(Photon a, Photon b) {
    auto x=four(a), y=four(b);
    for (std::size_t k=0;k<4;++k) x[k]+=y[k];
    auto q=x[0]*x[0]-x[1]*x[1]-x[2]*x[2]-x[3]*x[3];
    if (!std::isfinite(q) || q < -1e-14L*x[0]*x[0])
        throw std::runtime_error("invalid mass squared");
    return std::sqrt(std::max(0.L,q));
}
static bool close(long double a,long double b) {
    return std::fabs(a-b)<=1e-9L*std::max({1.L,std::fabs(a),std::fabs(b)});
}
static bool controls() {
    Photon a{50,0,0}, b{50,0,std::acos(-1.L)}, c{30,.4L,.7L}, d{60,-.2L,-2};
    auto r=[](Photon p){p.phi+=.75L;return p;};
    auto t=[](Photon p){p.eta+=1;return p;};
    auto s=[](Photon p){p.pt*=2;return p;};
    return close(mass(a,b),100)&&close(mass(a,a),0)&&close(mass(c,d),mass(d,c))
        &&close(mass(c,d),mass(r(c),r(d)))&&close(mass(c,d),mass(t(c),t(d)))
        &&close(2*mass(c,d),mass(s(c),s(d)));
}
static bool id(const std::string& s) {
    return !s.empty()&&std::all_of(s.begin(),s.end(),[](char c){return c>='0'&&c<='9';});
}
static long double number(const std::string& s) {
    if(s.empty()) throw std::runtime_error("empty number");
    std::size_t first=s[0]=='-'?1:0, dot=s.find('.',first);
    if(!id(s.substr(first,dot==std::string::npos?dot:dot-first)) ||
       (dot!=std::string::npos&&!id(s.substr(dot+1)))) throw std::runtime_error("invalid decimal");
    std::size_t end=0; auto x=std::stold(s,&end);
    if(end!=s.size()||!std::isfinite(x)) throw std::runtime_error("invalid finite decimal");
    return x;
}
int main(int argc,char** argv) {
    try {
        if(argc!=2||!controls()) throw std::runtime_error("usage: photon-cpp FILE.csv; controls required");
        std::ifstream in(argv[1]);
        std::string line;
        if(!std::getline(in,line)||line!="Run,Event,pt1,eta1,phi1,pt2,eta2,phi2,M")
            throw std::runtime_error("invalid header");
        std::set<std::pair<std::string,std::string>> ids;
        std::cout<<"run\tevent\tmass_GeV\tenergy1_GeV\tenergy2_GeV\tcos_opening\tenergy_ratio_min_over_max\n"<<std::fixed<<std::setprecision(12);
        while(std::getline(in,line)) {
            std::vector<std::string> cols; std::stringstream ss(line); std::string v;
            while(std::getline(ss,v,',')) cols.push_back(v);
            if(cols.size()!=9||line.back()==','||!id(cols[0])||!id(cols[1])
               ||!ids.emplace(cols[0],cols[1]).second) throw std::runtime_error("invalid or duplicate event");
            Photon a{number(cols[2]),number(cols[3]),number(cols[4])};
            Photon b{number(cols[5]),number(cols[6]),number(cols[7])};
            if(a.pt<=0||b.pt<=0||std::fabs(a.eta)>10||std::fabs(b.eta)>10
               ||std::fabs(a.phi)>4||std::fabs(b.phi)>4||number(cols[8])<0)
                throw std::runtime_error("out-of-domain photon record");
            auto x=four(a), y=four(b);
            auto cosOpening=(x[1]*y[1]+x[2]*y[2]+x[3]*y[3])/(x[0]*y[0]);
            auto ratio=std::min(x[0],y[0])/std::max(x[0],y[0]);
            if (!std::isfinite(cosOpening) || std::fabs(cosOpening)>1+1e-12L || ratio<=0 || ratio>1)
                throw std::runtime_error("invalid observables");
            std::cout<<cols[0]<<'\t'<<cols[1]<<'\t'<<mass(a,b)<<'\t'<<x[0]<<'\t'<<y[0]<<'\t'<<cosOpening<<'\t'<<ratio<<'\n';
        }
        if(ids.empty()) throw std::runtime_error("empty dataset");
    } catch(const std::exception& e) { std::cerr<<e.what()<<'\n'; return 1; }
    return 0;
}
