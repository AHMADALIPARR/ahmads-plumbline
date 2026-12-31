/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include "deed.h"
#include "../crypto/sha256.h"
#include <string.h>
#include <stdio.h>
#include <inttypes.h>

typedef struct { const char *s; size_t n,i; } parser;
static int space(unsigned char c) {return c==' '||c=='\t'||c=='\r'||c=='\n';}
static void skip(parser *p) {
    while(p->i<p->n) {
        if(space((unsigned char)p->s[p->i])) ++p->i;
        else if(p->s[p->i]==';') {
            while(p->i<p->n&&p->s[p->i]!='\n') ++p->i;
        } else break;
    }
}
static int token(parser *p,char out[DEED_NAME]) {
    size_t k=0; int quoted=0; char c;
    skip(p);
    if(p->i==p->n)return 0;
    c=p->s[p->i++];
    if(c=='('||c==')'){out[0]=c;out[1]=0;return 3;}
    if(c=='"'){quoted=1;k=0;} else --p->i;
    while(p->i<p->n){
        c=p->s[p->i];
        if(quoted&&c=='"'){++p->i;out[k]=0;return k>0?2:0;}
        if(!quoted&&(space((unsigned char)c)||c=='('||c==')'||c==';'))break;
        if((unsigned char)c<33||(unsigned char)c>126||c=='"'||c=='\\'||k>=DEED_NAME-1)return 0;
        out[k++]=c;++p->i;
    }
    out[k]=0;return !quoted&&k>0;
}
static int expect(parser *p,const char *s) {
    char got[DEED_NAME];int kind=token(p,got);
    return kind==((strcmp(s,"(")==0||strcmp(s,")")==0)?3:1)&&strcmp(got,s)==0;
}
static int atom(const char *s) {
    size_t i;
    for(i=0;i<DEED_NAME&&s[i];++i) {
        unsigned char c=(unsigned char)s[i];
        if(!((c>='A'&&c<='Z')||(c>='a'&&c<='z')||(c>='0'&&c<='9')||c=='_'||c=='-'||c=='.'))return 0;
    }
    return i>0&&i<DEED_NAME;
}
static int decimal(const char *s,uint32_t *v) {
    uint32_t whole=0,frac=0,scale=DEED_SCALE;size_t i=0;
    if(s[0]<'0'||s[0]>'1')return 0;
    whole=(uint32_t)(s[i++]-'0');
    if(s[i]=='.'){
        ++i;if(!s[i])return 0;
        while(s[i]){
            if(s[i]<'0'||s[i]>'9'||scale==1)return 0;
            scale/=10;frac+=(uint32_t)(s[i++]-'0')*scale;
        }
    }
    if(s[i]||whole*DEED_SCALE+frac>DEED_SCALE)return 0;
    *v=whole*DEED_SCALE+frac;return 1;
}
static int contains(const deed_actions *a,const char *name){
    uint32_t i;
    for(i=0;i<a->count;i++)if(strcmp(a->names[i],name)==0)return 1;
    return 0;
}
static int actions_valid(const deed_actions *a){
    uint32_t i,j;
    if(a->count>DEED_ACTIONS)return 0;
    for(i=0;i<a->count;i++){
        if(!atom(a->names[i]))return 0;
        for(j=0;j<i;j++)if(strcmp(a->names[i],a->names[j])==0)return 0;
    }
    return 1;
}
static int number_field(parser *p,const char *key,uint32_t *value){
    char s[DEED_NAME];
    return expect(p,"(")&&expect(p,key)&&token(p,s)==1&&decimal(s,value)&&expect(p,")");
}
static int scalar(parser *p,const char *key,const char *value){
    return expect(p,"(")&&expect(p,key)&&expect(p,value)&&expect(p,")");
}
static int string_field(parser *p,const char *key,const char *value){
    char got[DEED_NAME];
    return expect(p,"(")&&expect(p,key)&&token(p,got)==2&&strcmp(got,value)==0&&expect(p,")");
}
static int fields(parser *p,const char *key,const char *const *names,size_t count){
    size_t i;
    if(!expect(p,"(")||!expect(p,key))return 0;
    for(i=0;i<count;++i)if(!expect(p,names[i]))return 0;
    return expect(p,")");
}
static int blocked(parser *p,deed_actions *a){
    char s[DEED_NAME];int kind;
    if(!expect(p,"(")||!expect(p,"globally-blocked-actions"))return 0;
    while((kind=token(p,s))!=0){
        if(kind==3&&strcmp(s,")")==0)return actions_valid(a);
        if(kind!=2||!atom(s)||a->count==DEED_ACTIONS)return 0;
        strcpy(a->names[a->count++],s);
    }
    return 0;
}
int deed_load(deed_policy *out,const char *source,size_t length,const uint8_t anchor[32]){
    static const char *const coverage[]={"agent-id","trust-score","expires-at","status","escalation-authority","allowed-actions","restricted-actions"};
    static const char *const statuses[]={"active","expired","revoked","pending-renewal"};
    uint8_t digest[32];deed_policy tmp;parser p={source,length,0};
    if(!out||!source||!anchor||length>DEED_SPEC_BYTES)return 0;
    so_sha256((const uint8_t *)source,length,digest);
    if(memcmp(digest,anchor,32)!=0)return 0;
    memset(&tmp,0,sizeof tmp);
    if(!expect(&p,"(")||!expect(&p,"deed-spec")||
       !string_field(&p,"version","1.0")||
       !number_field(&p,"trust-score-min",&tmp.minimum)||
       !number_field(&p,"trust-score-max",&tmp.maximum)||
       !scalar(&p,"seal-min-length","64")||
       !fields(&p,"seal-must-cover",coverage,sizeof coverage/sizeof coverage[0])||
       !scalar(&p,"expiry-required","true")||!scalar(&p,"authority-model","role-based")||
       !number_field(&p,"authority-min-trust",&tmp.issuer_minimum)||
       !fields(&p,"status-values",statuses,sizeof statuses/sizeof statuses[0])||
       !blocked(&p,&tmp.blocked)||!scalar(&p,"seal-algorithm","sha256")||!expect(&p,")"))return 0;
    skip(&p);
    if(p.i!=p.n||tmp.minimum==0||tmp.minimum>tmp.maximum||
       tmp.issuer_minimum<tmp.minimum||tmp.issuer_minimum>tmp.maximum)return 0;
    *out=tmp;return 1;
}
typedef struct {uint8_t bytes[8192];size_t n;} encoding;
static int field(encoding *b,const char *s){
    char prefix[32];size_t len=strlen(s);int n=snprintf(prefix,sizeof prefix,"%zu:",len);
    if(n<0||(size_t)n>=sizeof prefix||b->n>sizeof b->bytes||
       (size_t)n+len>sizeof b->bytes-b->n)return 0;
    memcpy(b->bytes+b->n,prefix,(size_t)n);b->n+=(size_t)n;
    memcpy(b->bytes+b->n,s,len);b->n+=len;return 1;
}
static int quantity(encoding *b,uint64_t x){
    char buf[32];int n=snprintf(buf,sizeof buf,"%" PRIu64,x);
    return n>0&&(size_t)n<sizeof buf&&field(b,buf);
}
static int list(encoding *b,const deed_actions *a){
    uint32_t i;
    if(!quantity(b,a->count))return 0;
    for(i=0;i<a->count;i++)if(!field(b,a->names[i]))return 0;
    return 1;
}
int deed_digest(const deed *d,uint8_t out[32]){
    encoding b;
    if(!d||!out||!atom(d->agent)||!atom(d->status)||!atom(d->escalation)||
       !actions_valid(&d->allowed)||!actions_valid(&d->restricted))return 0;
    b.n=0;
    if(!field(&b,"FUNTAN-DEED-1.0")||!field(&b,d->agent)||!quantity(&b,d->trust)||
       !quantity(&b,d->expires)||!field(&b,d->status)||!field(&b,d->escalation)||
       !list(&b,&d->allowed)||!list(&b,&d->restricted))return 0;
    so_sha256(b.bytes,b.n,out);return 1;
}
static int nibble(char c){
    if(c>='0'&&c<='9')return c-'0';
    if(c>='a'&&c<='f')return c-'a'+10;
    if(c>='A'&&c<='F')return c-'A'+10;
    return -1;
}
static int valid_status(const char *s){
    return strcmp(s,"active")==0||strcmp(s,"expired")==0||strcmp(s,"revoked")==0||strcmp(s,"pending-renewal")==0;
}
int deed_valid(const deed_policy *p,const deed *d,uint64_t now,const uint8_t anchor[32]){
    uint8_t digest[32],seal[32];size_t i;int a,b;
    if(!p||!d||!anchor||!actions_valid(&p->blocked)||!deed_digest(d,digest)||
       p->minimum==0||p->maximum>DEED_SCALE||p->minimum>p->maximum||
       p->issuer_minimum<p->minimum||p->issuer_minimum>p->maximum||
       d->trust<p->minimum||d->trust>p->maximum||d->expires<=now||
       !valid_status(d->status)||d->seal[64]!=0)return 0;
    for(i=0;i<32;i++){
        a=nibble(d->seal[2*i]);b=nibble(d->seal[2*i+1]);
        if(a<0||b<0)return 0;
        seal[i]=(uint8_t)(a*16+b);
    }
    if(memcmp(digest,seal,32)||memcmp(digest,anchor,32))return 0;
    for(i=0;i<d->allowed.count;i++)if(contains(&p->blocked,d->allowed.names[i]))return 0;
    return 1;
}
int deed_issuer(const deed_policy *p,const deed *d,uint64_t now,const uint8_t anchor[32]){
    return deed_valid(p,d,now,anchor)&&strcmp(d->status,"active")==0&&d->trust>=p->issuer_minimum;
}
enum deed_result deed_authorize(const deed_policy *p,const deed *d,uint64_t now,const uint8_t anchor[32],const char *action){
    if(!action||!atom(action)||!deed_valid(p,d,now,anchor)||strcmp(d->status,"active")||
       contains(&p->blocked,action)||contains(&d->restricted,action)||!contains(&d->allowed,action))return DEED_DENIED;
    if((strcmp(action,"register")==0||strcmp(action,"revoke")==0)&&!deed_issuer(p,d,now,anchor))return DEED_DENIED;
    return DEED_PERMITTED;
}
enum deed_result deed_admit(const char *source,size_t length,const uint8_t policy_anchor[32],
                            const deed *d,uint64_t now,const uint8_t deed_anchor[32],const char *action){
    deed_policy p;
    if(!deed_load(&p,source,length,policy_anchor))return DEED_DENIED;
    return deed_authorize(&p,d,now,deed_anchor,action);
}
