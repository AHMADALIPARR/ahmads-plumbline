/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#define _POSIX_C_SOURCE 200809L
#include "sovereign_orchestrator.h"
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <stdint.h>
#include <inttypes.h>
#include <time.h>
#define CHECK(x) do{if(!(x)){fprintf(stderr,"benchmark check failed at %d\n",__LINE__);return 1;}}while(0)
static uint64_t ns(struct timespec t){return (uint64_t)t.tv_sec*UINT64_C(1000000000)+(uint64_t)t.tv_nsec;}
static int bits(const char*s,uint8_t*d,size_t n){size_t i;if(strlen(s)!=n)return 0;for(i=0;i<n;i++){if(s[i]!='0'&&s[i]!='1')return 0;d[i]=(uint8_t)(s[i]-'0');}return 1;}
int main(int argc,char**argv){
    static char line[100000];static uint8_t grid[1024],next[1024],reference[1024],table[8];
    FILE*f;char*fields[8],*s;unsigned i,nf=0,gens=0;uint32_t nlog;so_engine*e;so_cooling cert;so_anchor anchor;
    uint8_t seed[32]={2,3,5};struct timespec a,b;
    CHECK(argc==2&&(f=fopen(argv[1],"r"))!=NULL);
    while(fgets(line,sizeof line,f)&&strncmp(line,"block-ring-90\t",14)){}
    CHECK(!ferror(f)&&!strncmp(line,"block-ring-90\t",14));CHECK(!fclose(f));
    line[strcspn(line,"\r\n")]=0;s=strtok(line,"\t");
    while(s&&nf<8){fields[nf++]=s;s=strtok(NULL,"\t");}
    CHECK(nf==8&&!s&&!strcmp(fields[1],"ring")&&!strcmp(fields[2],"1024")&&!strcmp(fields[3],"1")&&!strcmp(fields[4],"32"));
    CHECK(bits(fields[5],table,8)&&bits(fields[6],grid,1024));
    e=so_init(seed);CHECK(e);
    for(i=0;i<32;i++)CHECK(so_add_agent(e,127,(uint8_t)i)==SO_OK);
    CHECK(!clock_gettime(CLOCK_MONOTONIC,&a));
    s=strtok(fields[7],";");
    while(s){
        CHECK(bits(s,reference,1024));
        CHECK(so_ca_generation(e,SO_CA_RING,1024,1,table,8,grid,reference,1,1000000,next,&cert)==SO_OK);
        CHECK(cert.admitted&&!memcmp(reference,next,1024));memcpy(grid,next,1024);gens++;s=strtok(NULL,";");
    }
    anchor=so_get_anchor(e);
    {const so_record *log=so_log(e,&nlog);CHECK(so_verify_log(log,nlog,&anchor));}
    CHECK(!clock_gettime(CLOCK_MONOTONIC,&b));CHECK(gens==6&&so_generation_count(e)==gens);
    printf("%" PRIu64 "\t%u\t%u\t%zu\t%u\t%u\n",ns(b)-ns(a),gens,gens*1024u,so_memory_used(e),SO_ARENA_SIZE,so_agent_count(e));
    so_shutdown(e);return 0;
}
