/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include "sovereign_orchestrator.h"
#include "crypto/sha256.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <inttypes.h>
#define CHECK(x) do{if(!(x)){fprintf(stderr,"FAIL at %d: %s\n",__LINE__,#x);return 1;}}while(0)
static uint8_t seed[32]={2,3,5};
static int frustration(void){
    static const uint16_t edges[4][2]={{0,1},{1,2},{2,3},{3,0}};
    unsigned i,k;uint8_t bits[4];uint32_t f;
    for(i=0;i<16;i++){for(k=0;k<4;k++)bits[k]=(uint8_t)((i>>k)&1u);
        CHECK(so_frustration_count(bits,4,edges,4,&f));
        printf("%u\t%u\t%d\t%d\n",i,f,2*(int)f-4,4-2*(int)f);}
    return 0;
}
static int cooling(void){
    unsigned f,k;uint32_t margins[]={999999,1000000,3999999,4000000};so_cooling c;
    for(f=0;f<=SO_COOLING_LIMIT;f++)for(k=0;k<4;k++){
        CHECK(so_cooling_certify(f,margins[k],&c));
        printf("%u\t%u\t%u\t%u\t%u\t%u\n",f,margins[k],c.temperature_lo,c.temperature_hi,c.decision_entropy_upper,c.admitted);
    }
    return 0;
}
static int bits(const char *text,uint8_t *out,size_t n){
    size_t i;if(strlen(text)!=n)return 0;
    for(i=0;i<n;i++){if(text[i]!='0'&&text[i]!='1')return 0;out[i]=(uint8_t)(text[i]-'0');}return 1;
}
static int num(const char *s,uint32_t *out){
    char *end;unsigned long v;if(!s||!*s||*s<'0'||*s>'9')return 0;
    v=strtoul(s,&end,10);if(*end||v>8192)return 0;*out=(uint32_t)v;return 1;
}
static int cases(FILE *f,const uint8_t *receipt,size_t receipt_len,const uint8_t expected_receipt[32]){
    static char line[100000];static uint8_t snapshot[SO_CA_MAX_CELLS],out[SO_CA_MAX_CELLS],ref[SO_CA_MAX_CELLS],table[512];
    unsigned cases=0,gens=0,shadow=0;uint64_t cells=0;
    static const uint16_t edge[1][2]={{0,1}};uint8_t spins[2]={0,0};uint32_t F;
    CHECK(so_frustration_count(spins,2,edge,1,&F)&&F==1);
    while(fgets(line,sizeof line,f)){
        char *fields[8],*token;unsigned i,nf=0;uint32_t w,h,workers,nlog;size_t n,tlen;
        enum so_ca_mode mode;so_engine *e;so_cooling cert;so_anchor anchor;const so_record *log;
        line[strcspn(line,"\r\n")]=0;
        token=strtok(line,"\t");while(token&&nf<8){fields[nf++]=token;token=strtok(NULL,"\t");}
        CHECK(nf==8&&!token);CHECK(num(fields[2],&w)&&num(fields[3],&h)&&num(fields[4],&workers));
        CHECK(w&&h&&workers&&workers<=32&&w<=SO_CA_MAX_CELLS/h);n=(size_t)w*h;
        CHECK(!strcmp(fields[1],"ring")||!strcmp(fields[1],"life"));
        mode=!strcmp(fields[1],"ring")?SO_CA_RING:SO_CA_LIFE_DEAD;tlen=mode==SO_CA_RING?8:512;
        CHECK(bits(fields[5],table,tlen)&&bits(fields[6],snapshot,n));
        e=so_init(seed);CHECK(e);for(i=0;i<workers;i++)CHECK(so_add_agent(e,127,(uint8_t)i)==SO_OK);
        token=strtok(fields[7],";");
        CHECK(token);
        while(token){
            CHECK(bits(token,ref,n));
            CHECK(so_ca_generation(e,mode,w,h,table,tlen,snapshot,ref,F,1000000,out,&cert)==SO_OK);
            CHECK(cert.admitted&&cert.decision_entropy_upper<=200000&&!memcmp(out,ref,n));
            {uint8_t pre[32],post[32];const so_record *records=so_log(e,&nlog);CHECK(records&&nlog);
                so_sha256(snapshot,n,pre);so_sha256(out,n,post);
                CHECK(records[nlog-1].event==5&&records[nlog-1].task==so_generation_count(e));
                CHECK(!memcmp(records[nlog-1].payload,pre,32)&&!memcmp(records[nlog-1].payload+32,post,32));}
            memcpy(snapshot,out,n);gens++;cells+=n;token=strtok(NULL,";");
        }
        if(!strncmp(fields[0],"block-ring-",11)){
            uint8_t tampered[32];so_anchor before=so_get_anchor(e);
            memcpy(tampered,expected_receipt,32);tampered[0]^=1;
            CHECK(so_shadow_receipt(e,receipt,receipt_len,tampered)==SO_BLOCKED_REFERENCE);
            anchor=so_get_anchor(e);CHECK(anchor.count==before.count&&!memcmp(anchor.head,before.head,32));
            CHECK(so_shadow_receipt(e,receipt,receipt_len,expected_receipt)==SO_OK);shadow++;
            {const so_record *records=so_log(e,&nlog);CHECK(records&&nlog&&records[nlog-1].event==6);
                CHECK(!memcmp(records[nlog-1].payload,expected_receipt,32));}
        }
        anchor=so_get_anchor(e);log=so_log(e,&nlog);CHECK(so_verify_log(log,nlog,&anchor));
        so_shutdown(e);cases++;
    }
    CHECK(!ferror(f)&&cases>0&&shadow==2);printf("CA_CASES=%u\nCA_GENERATIONS=%u\nCA_CELLS=%" PRIu64 "\nSIGNED_GENERATION_RECORDS=%u\nSIGNED_SHADOW_RECEIPTS=%u\n",cases,gens,cells,gens,shadow);return 0;
}
static int negative(void){
    so_engine *e=so_init(seed);so_cooling c;so_anchor a,b;uint8_t table[8]={0},start[3]={1,0,0},ref[3]={0,0,0},out[3]={7,7,7};
    CHECK(e&&so_add_agent(e,127,0)==SO_OK);a=so_get_anchor(e);
    CHECK(so_ca_generation(e,SO_CA_RING,3,1,table,8,start,ref,0,1000000,out,&c)==SO_BLOCKED_DECISION);
    b=so_get_anchor(e);CHECK(!c.admitted&&a.count==b.count&&out[0]==7&&so_generation_count(e)==0);
    ref[0]=1;CHECK(so_ca_generation(e,SO_CA_RING,3,1,table,8,start,ref,1,1000000,out,&c)==SO_BLOCKED_REFERENCE);
    CHECK(out[0]==7&&so_generation_count(e)==0);so_shutdown(e);
    e=so_init(seed);CHECK(e&&so_add_agent(e,127,0)==SO_OK);ref[0]=0;
    CHECK(so_ca_generation(e,SO_CA_RING,3,1,table,8,start,ref,1,1000000,out,&c)==SO_OK);
    a=so_get_anchor(e);CHECK(so_ca_generation(e,SO_CA_RING,3,1,table,8,start,ref,1,1000000,out,&c)==SO_BLOCKED_REFERENCE);
    b=so_get_anchor(e);CHECK(a.count==b.count&&so_generation_count(e)==1&&!memcmp(a.head,b.head,32));so_shutdown(e);
    puts("GENERATION_STALE_SNAPSHOT_REJECTED=PASS");
    puts("GENERATION_ABSTENTION_AND_ROLLBACK=PASS");return 0;
}
int main(int argc,char **argv){
    FILE *f,*q;uint8_t receipt[16384],hash[32];size_t len;unsigned i;
    if(argc==2&&!strcmp(argv[1],"cooling"))return cooling();
    if(argc==2&&!strcmp(argv[1],"frustration"))return frustration();
    if(argc!=4||strlen(argv[3])!=64)return 1;
    f=fopen(argv[1],"r");q=fopen(argv[2],"rb");CHECK(f&&q);
    len=fread(receipt,1,sizeof receipt,q);CHECK(len>0&&len<sizeof receipt&&!ferror(q));fclose(q);
    for(i=0;i<32;i++){unsigned b;CHECK(sscanf(argv[3]+2*i,"%2x",&b)==1);hash[i]=(uint8_t)b;}
    CHECK(!negative());CHECK(!cases(f,receipt,len,hash));fclose(f);return 0;
}
