/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include "cooling.h"
#include <stddef.h>
int so_cooling_certify(uint32_t f,uint32_t margin,so_cooling *out){
    uint32_t lo=1000000,hi=1000000,i;
    if(!out||f>SO_COOLING_LIMIT)return 0;
    for(i=0;i<f;i++){
        /* Directed integer rounding of the certified e^(-2) enclosure. */
        lo=(uint32_t)(((uint64_t)lo*135335u)/1000000u);
        hi=(uint32_t)(((uint64_t)hi*135336u+999999u)/1000000u);
        if(lo==0&&hi==1)break;
    }
    out->frustration=f;out->margin=margin;
    out->temperature_lo=100000+9*lo/10;
    out->temperature_hi=100000+(9*hi+9)/10;
    out->admitted=margin>=4u*out->temperature_hi;
    out->decision_entropy_upper=out->admitted?100000u:SO_DECISION_UNKNOWN;
    return 1;
}

int so_frustration_count(const uint8_t *bits,size_t n,const uint16_t (*edges)[2],size_t count,uint32_t *frustration){
    size_t i;uint32_t f=0;
    if(!bits||!frustration||!n||n>8192||count>SO_COOLING_LIMIT||(count&&!edges))return 0;
    for(i=0;i<n;i++)if(bits[i]>1)return 0;
    for(i=0;i<count;i++){
        if(edges[i][0]>=n||edges[i][1]>=n)return 0;
        f+=(uint32_t)(bits[edges[i][0]]==bits[edges[i][1]]);
    }
    *frustration=f;return 1;
}
