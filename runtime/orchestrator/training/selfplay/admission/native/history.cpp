// SPDX-License-Identifier: AGPL-3.0-only
#include "go_board.hpp"
#include <algorithm>
#include <iostream>
#include <stdexcept>
#include <vector>
using az::GoBoard;
static void need(bool yes) { if (!yes) throw std::runtime_error("history/terminal witness"); }
static GoBoard path(const std::vector<int>& steps) { GoBoard b(2,0.5f); for(int a:steps) need(b.play(a).ok); return b; }
int main() { try {
 auto a=path({0,1,2,4,3,1}), b=path({4,1});
 for(int i=0;i<4;++i) need(a.stone_at(i)==b.stone_at(i));
 need(a.to_play()==b.to_play() && a.ko_point()==b.ko_point() && a.passes()==b.passes());
 auto x=a.legal_moves(),y=b.legal_moves(); std::sort(x.begin(),x.end());std::sort(y.begin(),y.end());
 need(x==std::vector<int>({2,3,4}) && y==std::vector<int>({0,2,3,4}));need(!a.play(0).ok && b.play(0).ok);
 auto cap=path({4}), end=path({4,4});need(!cap.in_dead_removal_phase()&&!cap.is_terminal());need(end.in_dead_removal_phase());end.remove_dead({});need(end.is_terminal()&&end.legal_moves().empty()&&end.outcome()==-0.5f);
 std::cout<<"native_history_witness\t1/1\nnative_cap_terminal_fork\t1/1\n";return 0;
 } catch(const std::exception& e){std::cerr<<e.what()<<'\n';return 1;} }
