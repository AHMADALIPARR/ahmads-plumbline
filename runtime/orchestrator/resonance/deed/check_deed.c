/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include "deed.h"
#include "../crypto/sha256.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <inttypes.h>
static int copy_name(char dst[DEED_NAME],const char *src){
    if(!*src||strlen(src)>=DEED_NAME)return 0;
    strcpy(dst,src);return 1;
}
static int parse_list(deed_actions *a,char *s) {
    char *end;
    if(strcmp(s,"-")==0)return 1;
    do {
        end=strchr(s,',');if(end)*end=0;
        if(a->count==DEED_ACTIONS||!copy_name(a->names[a->count++],s))return 0;
        s=end?end+1:NULL;
    } while(s);
    return 1;
}
static void hex(const uint8_t d[32],char out[65]){
    static const char digits[]="0123456789abcdef";unsigned i;
    for(i=0;i<32;++i){out[i*2]=digits[d[i]>>4];out[i*2+1]=digits[d[i]&15];}
    out[64]=0;
}
static int num(const char *s,uint64_t *v){
    char *end;size_t i;
    if(!*s)return 0;
    for(i=0;s[i];i++)if(s[i]<'0'||s[i]>'9')return 0;
    errno=0;*v=strtoull(s,&end,10);return !errno&&!*end;
}
int main(int argc,char **argv){
    FILE *f;char source[DEED_SPEC_BYTES+1],line[4096],*fields[11];
    uint8_t hash[32],base[32]={0};deed_policy p;size_t n,i,source_len;unsigned count=0;char *s;
    if(argc!=4)return 2;
    f=fopen(argv[1],"rb");if(!f)return 2;
    n=fread(source,1,sizeof source,f);
    if(ferror(f)||n>DEED_SPEC_BYTES){fclose(f);return 2;}fclose(f);
    source_len=n;so_sha256((const uint8_t*)source,n,hash);
    /* CLI is a fixture driver; an externally supplied policy digest pins the file. */
    {char actual[65];hex(hash,actual);if(strcmp(actual,argv[3]))return 3;}
    if(!deed_load(&p,source,n,hash))return 3;
    hash[0]^=1;if(deed_load(&p,source,n,hash))return 4;hash[0]^=1;
    f=fopen(argv[2],"r");if(!f)return 2;
    while(fgets(line,sizeof line,f)){
        deed d;uint64_t trust,expires;uint8_t digest[32]={0},anchor[32];const uint8_t *trusted=anchor;
        int valid,issuer,allowed,has_digest;char digest_hex[65],result[4];
        n=strlen(line);if(!n||line[n-1]!='\n')return 2;line[n-1]=0;
        fields[0]=line;for(i=1;i<11;i++){s=strchr(fields[i-1],'\t');if(!s)return 2;*s=0;fields[i]=s+1;}
        if(strchr(fields[10],'\t'))return 2;
        memset(&d,0,sizeof d);
        if(!num(fields[1],&trust)||trust>UINT32_MAX||!num(fields[2],&expires)||
           !copy_name(d.status,fields[3])||!copy_name(d.agent,fields[4])||
           !copy_name(d.escalation,fields[5])||!parse_list(&d.allowed,fields[6])||
           !parse_list(&d.restricted,fields[7]))return 2;
        d.trust=(uint32_t)trust;d.expires=expires;
        has_digest=deed_digest(&d,digest);
        if(count==0){if(!has_digest||strcmp(fields[0],"baseline"))return 2;memcpy(base,digest,32);}
        hex(digest,digest_hex);memcpy(anchor,digest,32);hex(digest,d.seal);
        if(!strcmp(fields[9],"bad-seal"))d.seal[0]='!';
        else if(!strcmp(fields[9],"missing-seal"))memset(d.seal,0,sizeof d.seal);
        else if(!strcmp(fields[9],"no-anchor"))trusted=NULL;
        else if(!strcmp(fields[9],"wrong-anchor"))anchor[0]^=1;
        else if(!strcmp(fields[9],"base-seal")){memcpy(anchor,base,32);hex(base,d.seal);}
        else if(!strcmp(fields[9],"base-anchor"))memcpy(anchor,base,32);
        else if(strcmp(fields[9],"valid"))return 2;
        valid=deed_valid(&p,&d,100,trusted);issuer=deed_issuer(&p,&d,100,trusted);
        allowed=deed_authorize(&p,&d,100,trusted,fields[8]);
        if(allowed!=(int)deed_admit(source,source_len,hash,&d,100,trusted,fields[8]))return 6;
        if(snprintf(result,sizeof result,"%d%d%d",valid,issuer,allowed)!=3||strcmp(result,fields[10]))return 5;
        printf("%s\t%s\t%s\n",fields[0],has_digest?digest_hex:"INVALID",result);
        ++count;
    }
    if(ferror(f)||!count)return 2;
    fclose(f);return 0;
}
