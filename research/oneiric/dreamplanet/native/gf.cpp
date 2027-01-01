// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
#include "kernel.hpp"
extern "C" {
#include "parrmath.h"
}
namespace dream {
std::int64_t gf_mul(std::int64_t a,std::int64_t b) {
    if(a<0 || a>255 || b<0 || b>255) return -1;
    uint8_t value=0;
    return parr_gf_mul(static_cast<uint32_t>(a),static_cast<uint32_t>(b),&value)==PARR_OK ? value : -1;
}
std::string gf_table() {
    std::string out; out.reserve(131072);
    constexpr char h[]="0123456789abcdef";
    for(unsigned a=0;a<256;++a)for(unsigned b=0;b<256;++b) {
        uint8_t q=0;
        if(parr_gf_mul(a,b,&q)!=PARR_OK)return "ERROR";
        out.push_back(h[q>>4]);out.push_back(h[q&15]);
    }
    return out;
}
std::int64_t gf_batch_checksum(std::int64_t repeats) {
    if(repeats<1 || repeats>64)return -1;
    std::int64_t checksum=0;
    for(std::int64_t j=0;j<repeats;++j)for(unsigned a=0;a<256;++a)for(unsigned b=0;b<256;++b) {
        uint8_t q=0;
        if(parr_gf_mul(a,b,&q)!=PARR_OK)return -1;
        checksum+=q;
    }
    return checksum;
}
}
