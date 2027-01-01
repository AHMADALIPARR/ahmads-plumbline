// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
// Thin host adapter: no reimplementation of any computational kernel.
#include "kernel.hpp"
extern "C" {
#include "sovereign_orchestrator.h"
#include "generation/gate_internal.h"
#include "crypto/sha256.h"
#include "resident.h"
}
#include "fixtures.inc"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <array>
#include <fstream>
#include <memory>
#include <string>
#include <vector>
namespace dream {
int scenario_count(){return static_cast<int>(sizeof(scenarios)/sizeof(scenarios[0]));}
static bool bits(const char *s,size_t n,uint8_t *out) {
    for(size_t i=0;i<n;++i){if(s[i]!='0'&&s[i]!='1')return false;out[i]=static_cast<uint8_t>(s[i]-'0');}
    return true;
}
std::string ca_trace(std::int64_t id) {
    if(id<0||id>=scenario_count())return "ERROR";
    const auto &fixture=scenarios[id];
    const size_t n=fixture.width;
    std::array<uint8_t,64> before{}, reference{}, next{};
    const uint8_t seed[32]={0x44,0x50,0x47,0x44};
    so_cooling c{};
    // Separate ephemeral simulation engine, never a production ATS/World Tick.
    std::unique_ptr<so_engine,decltype(&so_shutdown)> e(so_init(seed),so_shutdown);
    if(!e||!bits(fixture.states,n,before.data()))return "ERROR";
    if(so_add_agent(e.get(),SO_COMPUTE|SO_MEMORY|SO_VERIFY,0)!=SO_OK)return "ERROR";
    std::string out(fixture.states,n);
    for(unsigned tick=1;tick<=fixture.ticks;++tick){
        const char *row=fixture.states+tick*n;
        if(!bits(row,n,reference.data()))return "ERROR";
        if(so_ca_generation(e.get(),SO_CA_RING,static_cast<uint32_t>(n),1,qualified_rule90,8,
            before.data(),reference.data(),1,1000000,next.data(),&c)!=SO_OK)return "ERROR";
        if(!c.admitted||std::memcmp(reference.data(),next.data(),n))return "ERROR";
        out.push_back('|');
        for(size_t j=0;j<n;++j)out.push_back(static_cast<char>('0'+next[j]));
        before=next;
    }
    uint32_t records=0;
    auto anch=so_get_anchor(e.get());
    const so_record *log=so_log(e.get(),&records);
    return so_generation_count(e.get())==fixture.ticks && so_verify_log(log,records,&anch) ? out : "ERROR";
}
static std::string hex(const unsigned char *x,size_t n) {
    constexpr char h[]="0123456789abcdef";
    std::string s; s.reserve(n*2);for(size_t i=0;i<n;++i){s.push_back(h[x[i]>>4]);s.push_back(h[x[i]&15]);}return s;
}
std::string vm_trace(std::int64_t id) {
    if(id<0||id>1)return "ERROR";
    const char *base=std::getenv("DREAMPLANET_FIXTURE_DIR");
    if(!base)return "ERROR";
    const std::string path=std::string(base)+"/"+vm_names[id];
    // Fixed, independently qualified archived objects only; no arbitrary VM input.
    std::ifstream f(path,std::ios::binary|std::ios::ate);
    if(!f||f.tellg()<0||static_cast<uint64_t>(f.tellg())>65536)return "ERROR";
    std::vector<uint8_t> raw(static_cast<size_t>(f.tellg()));
    f.seekg(0);if(!f.read(reinterpret_cast<char*>(raw.data()),raw.size()))return "ERROR";
    unsigned char sha[32];so_sha256(raw.data(),raw.size(),sha);
    if(hex(sha,32)!=vm_hashes[id])return "ERROR";
    char err[256]{};vanish_resident *h=nullptr;
    if(vanish_resident_open(path.c_str(),&h,err,sizeof err)!=0||!h)return "ERROR";
    std::unique_ptr<vanish_resident,decltype(&vanish_resident_close)> image(h,vanish_resident_close);
    auto close_file=[](FILE *f){if(f)std::fclose(f);};
    std::unique_ptr<FILE,decltype(close_file)> trace(std::tmpfile(),close_file), errors(std::tmpfile(),close_file);
    if(!trace||!errors)return "ERROR";
    unsigned char before[32],after[32];vanish_resident_digest(h,before);
    const int rc=vanish_resident_run(h,trace.get(),errors.get());
    vanish_resident_digest(h,after);if(std::memcmp(before,after,32))return "ERROR";
    auto read_trace=[](FILE *file,std::vector<uint8_t> &bytes)->bool {
        if(std::fflush(file)||std::fseek(file,0,SEEK_END))return false;
        long len=std::ftell(file);if(len<0||len>1048576||std::fseek(file,0,SEEK_SET))return false;
        bytes.resize(static_cast<size_t>(len));
        if(std::fread(bytes.data(),1,bytes.size(),file)!=bytes.size())return false;
        return true;
    };
    std::vector<uint8_t> t,v;
    if(!read_trace(trace.get(),t)||!read_trace(errors.get(),v))return "ERROR";
    t.insert(t.end(),v.begin(),v.end()); unsigned char combined[32];so_sha256(t.data(),t.size(),combined);
    return std::to_string(rc)+"\t"+std::to_string(vanish_resident_instructions(h))+"\t"+hex(combined,32)+"\t"+hex(before,32);
}
std::int64_t authority_probe() {
    const uint8_t seed[32]={0x44,0x50,0x47,0x44};
    std::unique_ptr<so_engine,decltype(&so_shutdown)> e(so_init(seed),so_shutdown);
    if(!e||so_add_agent(e.get(),SO_COMPUTE|SO_MEMORY|SO_VERIFY,0)!=SO_OK)return 0;
    uint8_t s[3]={1,0,0},ref[3]={0,1,1},out[3]={7,7,7};so_cooling c{};
    auto b=so_get_anchor(e.get());
    // Actual trusted-host boundary must reject missing authority. No invented gate callback.
    auto rc=so_ca_generation_gated(e.get(),SO_CA_RING,3,1,qualified_rule90,8,s,ref,1,1000000,out,&c,nullptr,nullptr);
    auto a=so_get_anchor(e.get());
    return rc==SO_BLOCKED_AUTHORITY&&so_generation_count(e.get())==0&&out[0]==7&&a.count==b.count&&!std::memcmp(a.head,b.head,32);
}
}
