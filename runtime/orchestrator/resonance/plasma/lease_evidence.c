/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include "../deed/deed.h"
#include "../crypto/sha256.h"
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <errno.h>
#include <inttypes.h>
#include <limits.h>
static int hex(const char *s,size_t n,uint8_t *out){
    static const char digits[]="0123456789abcdef";size_t i;if(strlen(s)!=n*2)return 0;
    for(i=0;i<n;i++){
        const char *a=strchr(digits,s[2*i]),*b=strchr(digits,s[2*i+1]);
        if(!a||!b)return 0;
        out[i]=(uint8_t)((a-digits)*16+(b-digits));
    }return 1;
}
static void printhex(const uint8_t *b,size_t n,char *out){
    static const char d[]="0123456789abcdef";size_t i;
    for(i=0;i<n;i++){out[2*i]=d[b[i]>>4];out[2*i+1]=d[b[i]&15];}out[2*n]=0;
}
static int number(const char *s,uint64_t *out){
    char *end;size_t i;if(!*s||(s[0]=='0'&&s[1]))return 0;
    for(i=0;s[i];i++)if(s[i]<'0'||s[i]>'9')return 0;
    errno=0;*out=strtoull(s,&end,10);return !errno&&!*end;
}
static int name(char dst[DEED_NAME],const char *s){
    if(!*s||strlen(s)>=DEED_NAME)return 0;
    strcpy(dst,s);return 1;
}
static int list(deed_actions *a,const char *s){
    size_t n;const char *end;
    if(strcmp(s,"-")==0)return 1;
    do {end=strchr(s,',');n=end?(size_t)(end-s):strlen(s);
        if(!n||n>=DEED_NAME||a->count==DEED_ACTIONS)return 0;
        memcpy(a->names[a->count++],s,n);s=end?end+1:NULL;
    }while(s);return 1;
}
static int write_bytes(const char *path,const char *data,size_t n){
    FILE *f=fopen(path,"wb");int ok;
    if(!f)return 0;
    ok=fwrite(data,1,n,f)==n;if(fclose(f)!=0)ok=0;return ok;
}
int main(int argc,char **v){
    /* policy, pin, registry, serial, epoch, worker, now, lease-expiry, scope,
       agent, trust, deed-expiry, status, escalation, allowed, restricted, seal,
       trusted-deed-hash, output-payload, output-wire */
    char source[DEED_SPEC_BYTES+1],payload[1024],wire[256],digesthex[65];
    uint8_t pin[32],registry[32],scope[96],anchor[32],digest[32];
    uint64_t serial,epoch,worker,now,expiry,trust,until;deed d;FILE *f;size_t n;
    int p,w,compute,memory,verify,admitted;
    if(argc!=21)return 2;
    memset(&d,0,sizeof d);
    if(!hex(v[2],32,pin)||!hex(v[3],32,registry)||!number(v[4],&serial)||!serial||serial>INT_MAX||
       !number(v[5],&epoch)||!epoch||epoch>INT_MAX||!number(v[6],&worker)||worker>=32||
       !number(v[7],&now)||!number(v[8],&expiry)||!hex(v[9],96,scope)||
       !name(d.agent,v[10])||!number(v[11],&trust)||trust>UINT32_MAX||
       !number(v[12],&until)||!name(d.status,v[13])||!name(d.escalation,v[14])||
       !list(&d.allowed,v[15])||!list(&d.restricted,v[16])||strlen(v[17])!=64||!hex(v[18],32,anchor))return 2;
    d.trust=(uint32_t)trust;d.expires=until;memcpy(d.seal,v[17],65);
    f=fopen(v[1],"rb");if(!f)return 2;n=fread(source,1,sizeof source,f);
    if(ferror(f)||n>DEED_SPEC_BYTES){fclose(f);return 2;}if(fclose(f))return 2;
    compute=deed_admit(source,n,pin,&d,now,anchor,"compute");
    memory=deed_admit(source,n,pin,&d,now,anchor,"memory");
    verify=deed_admit(source,n,pin,&d,now,anchor,"verify");
    admitted=compute&&memory&&verify&&now<expiry&&expiry<=until;
    if(!admitted)return 1;
    p=snprintf(payload,sizeof payload,"PLASMA-LEASE-1\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n",v[3],v[4],v[5],v[6],v[8],v[2],v[18],v[9]);
    if(p<=0||(size_t)p>=sizeof payload)return 2;
    so_sha256((const uint8_t*)payload,(size_t)p,digest);printhex(digest,32,digesthex);
    w=snprintf(wire,sizeof wire,"14:PLUMBLINE-004A%zu:%s%zu:%s64:%s1:%d1:%d1:%d",
        strlen(v[4]),v[4],strlen(v[5]),v[5],digesthex,compute&&memory,verify,admitted);
    if(w<=0||(size_t)w>=sizeof wire)return 2;
    return write_bytes(v[19],payload,(size_t)p)&&write_bytes(v[20],wire,(size_t)w)?0:2;
}
