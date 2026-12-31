/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#define _POSIX_C_SOURCE 200809L
#include "../generation/gate_internal.h"
#include "../crypto/sha256.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <unistd.h>
#include <sys/wait.h>
typedef struct {
    const char *host,*attempt,*control;
    unsigned calls[3];
} host_context;
static int gate(void *opaque,unsigned phase,uint32_t generation,unsigned workers,const uint8_t scope[96],uint8_t receipt[32]){
    static const char digits[]="0123456789abcdef";
    host_context *c=opaque;char p[8],g[16],w[8],h[193];unsigned i;
    int status;pid_t pid,waited;
    if(phase>2)return 0;
    c->calls[phase]++;
    snprintf(p,sizeof p,"%u",phase);snprintf(g,sizeof g,"%u",generation);snprintf(w,sizeof w,"%u",workers);
    for(i=0;i<96;i++){h[2*i]=digits[scope[i]>>4];h[2*i+1]=digits[scope[i]&15];}h[192]=0;
    /* Negative control: independently valid evidence for a different scope must
       still be rejected by the persistent ATS registry at consumption. */
    if(phase==1&&!strcmp(c->control,"wrong-scope"))h[191]=h[191]=='0'?'1':'0';
    pid=fork();
    if(pid==0){execl(c->host,c->host,p,h,g,w,c->attempt,(char*)0);_exit(127);}
    if(pid<0)return 0;
    do{waited=waitpid(pid,&status,0);}while(waited<0&&errno==EINTR);
    if(waited!=pid||!WIFEXITED(status)||WEXITSTATUS(status)!=0)return 0;
    if(phase==1){
        char path[4096],data[65536];FILE *f;size_t n;
        int m=snprintf(path,sizeof path,"%s/committed.tsv",c->attempt);
        if(m<=0||(size_t)m>=sizeof path)return 0;
        f=fopen(path,"rb");if(!f)return 0;
        n=fread(data,1,sizeof data,f);
        if(ferror(f)||!n||!feof(f)){fclose(f);return 0;}if(fclose(f))return 0;
        so_sha256((const uint8_t*)data,n,receipt);
    }
    return 1;
}
static int bits(const char *s,uint8_t *out,size_t n){
    size_t i;if(strlen(s)!=n)return 0;
    for(i=0;i<n;i++){if(s[i]!='0'&&s[i]!='1')return 0;out[i]=(uint8_t)(s[i]-'0');}return 1;
}
int main(int argc,char **argv){
    /* host, attempt, control, initial grid, rule table, independently computed next, workers */
    uint8_t seed[32]={9},input[SO_CA_MAX_CELLS],table[8],expected[SO_CA_MAX_CELLS],next[SO_CA_MAX_CELLS];
    size_t n,i;unsigned workers;uint32_t count,gen_records=0,lease_records=0;so_cooling cert;
    so_engine *e;const so_record *records;so_anchor a;enum so_status rc;host_context ctx;
    if(argc!=8)return 2;
    n=strlen(argv[4]);workers=(unsigned)strtoul(argv[7],NULL,10);
    if(n<1||n>SO_CA_MAX_CELLS||workers<1||workers>SO_MAX_AGENTS||
       !bits(argv[4],input,n)||!bits(argv[5],table,8)||!bits(argv[6],expected,n))return 2;
    ctx.host=argv[1];ctx.attempt=argv[2];ctx.control=argv[3];memset(ctx.calls,0,sizeof ctx.calls);
    e=so_init(seed);if(!e)return 2;
    for(i=0;i<workers;i++)if(so_add_agent(e,SO_COMPUTE|SO_MEMORY|SO_VERIFY,(uint8_t)i)!=SO_OK)return 2;
    memset(next,255,n);
    rc=so_ca_generation_gated(e,SO_CA_RING,(uint32_t)n,1,table,8,input,expected,1,1000000,next,&cert,gate,&ctx);
    records=so_log(e,&count);a=so_get_anchor(e);
    if(!records||!so_verify_log(records,count,&a))return 3;
    for(i=0;i<count;i++){gen_records+=records[i].event==5;lease_records+=records[i].event==7;
        if(records[i].event==7){unsigned j;printf("AUTHORITY_RECEIPT_SHA256=");
            for(j=0;j<32;j++){printf("%02x",records[i].payload[32+j]);}putchar('\n');}}
    if(rc==SO_OK){
        if(so_generation_count(e)!=1||gen_records!=1||lease_records!=1||memcmp(next,expected,n)||ctx.calls[0]!=1||ctx.calls[1]!=1||ctx.calls[2])return 3;
        for(i=0;i<workers;i++)if(so_get_agent(e,(unsigned)i)->completed!=1)return 3;
    }else{
        if(so_generation_count(e)||gen_records||lease_records)return 3;
        for(i=0;i<n;i++)if(next[i]!=255)return 3;
    }
    printf("GENERATION_STATUS=%u\nGENERATION_RECORDS=%u\nGATE_CALLS=%u,%u,%u\n",
           (unsigned)rc,gen_records,ctx.calls[0],ctx.calls[1],ctx.calls[2]);
    so_shutdown(e);return rc==SO_OK?0:(rc==SO_BLOCKED_AUTHORITY?1:4);
}
