// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
#include "kernel.hpp"
#include <cstdlib>
#include <iostream>
#include <string>
int main(int argc,char **argv){
    if(argc==2&&std::string(argv[1])=="gf-table"){std::cout<<dream::gf_table()<<"\n";return 0;}
    if(argc==2&&std::string(argv[1])=="count"){std::cout<<dream::scenario_count()<<"\n";return 0;}
    if(argc==2&&std::string(argv[1])=="authority"){auto v=dream::authority_probe();std::cout<<v<<"\n";return v==1?0:1;}
    if(argc==3){
       std::string k=argv[1];char *end=nullptr;auto n=std::strtoll(argv[2],&end,10);if(!end||*end||end==argv[2])return 2;
       if(k=="ca"||k=="vm"){auto s=k=="ca"?dream::ca_trace(n):dream::vm_trace(n);std::cout<<s<<"\n";return s=="ERROR"?1:0;}
       if(k=="gf-bench"){auto s=dream::gf_batch_checksum(n);std::cout<<s<<"\n";return s<0?1:0;}
    }
    if(argc==4&&std::string(argv[1])=="gf"){
       char *a=nullptr,*b=nullptr;auto x=std::strtoll(argv[2],&a,10),y=std::strtoll(argv[3],&b,10);
       if(!a||!b||*a||*b||a==argv[2]||b==argv[3])return 2;
       auto z=dream::gf_mul(x,y);std::cout<<z<<"\n";return z<0?1:0;
    }
    return 2;
}
