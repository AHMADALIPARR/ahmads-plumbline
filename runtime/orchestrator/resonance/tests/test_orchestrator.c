/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include "sovereign_orchestrator.h"
#include "narray.h"
#include "crypto/sha256.h"
#include "crypto/vendor/monocypher-ed25519.h"
#include <inttypes.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static unsigned checks;
#define CHECK(X) do{checks++;if(!(X)){fprintf(stderr,"FAIL line %d: %s\n",__LINE__,#X);exit(1);}}while(0)
static uint8_t seed[32]={1,2,3,4}; /* Public test key only. Never production. */
static void unhex(const char *s,uint8_t *out,unsigned n){
    unsigned i;for(i=0;i<n;i++){unsigned v;CHECK(sscanf(s+2*i,"%2x",&v)==1);out[i]=(uint8_t)v;}
}
static void crypto_tests(void){
    uint8_t digest[32],expected[32],sk[64],pk[32],signature[64],want[64],key[32];
    so_sha256((const uint8_t*)"abc",3,digest);
    unhex("ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",expected,32);
    CHECK(!memcmp(digest,expected,32));so_sha256((const uint8_t*)"",0,digest);
    unhex("e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",expected,32);
    CHECK(!memcmp(digest,expected,32));
    unhex("9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60",key,32);
    crypto_ed25519_key_pair(sk,pk,key);
    unhex("d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a",expected,32);
    CHECK(!memcmp(pk,expected,32));crypto_ed25519_sign(signature,sk,(const uint8_t*)"",0);
    unhex("e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e06522490155"
          "5fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b",want,64);
    CHECK(!memcmp(signature,want,64));CHECK(crypto_ed25519_check(signature,pk,(const uint8_t*)"",0)==0);
    signature[0]^=1;CHECK(crypto_ed25519_check(signature,pk,(const uint8_t*)"",0)!=0);
}
static uint64_t entropy_cases,entropy_accepted;
static long double h[33][33];
static void hist(unsigned n,unsigned left,unsigned pos,uint32_t count[SO_STATES]){
    unsigned i;uint32_t bound=0;long double truth=0;int admitted;
    if(pos+1==SO_STATES){
        count[pos]=left;entropy_cases++;
        for(i=0;i<SO_STATES;i++)truth+=h[n][count[i]];
        admitted=so_entropy_admit(count,&bound);
        if(admitted){entropy_accepted++;if(truth>(long double)bound/1000000+1e-15L||bound>SO_ENTROPY_MAX){fprintf(stderr,"entropy certificate failure\n");exit(1);}}
        if(admitted!=(truth<=0.2L+1e-15L)){fprintf(stderr,"entropy decision differs: n=%u H=%Lf\n",n,truth);exit(1);}
        return;
    }
    for(i=0;i<=left;i++){count[pos]=i;hist(n,left-i,pos+1,count);}
}
static void entropy_tests(void){
    uint32_t c[SO_STATES]={0},u=0;unsigned n,k;
    for(n=1;n<=32;n++)for(k=1;k<=n;k++){long double p=(long double)k/n;h[n][k]=-p*logl(p);}
    for(n=0;n<=32;n++)hist(n,n,0,c);
    c[0]=33;CHECK(!so_entropy_admit(c,&u));
    printf("ENTROPY_HISTOGRAMS=%" PRIu64 "\nENTROPY_ADMITTED=%" PRIu64 "\n",entropy_cases,entropy_accepted);
}
static void arithmetic_tests(void){
    int64_t v=0;int order=0;size_t n=0;int a,b,c,d;long double phi=(1+sqrtl(5))/2;
    CHECK(so_fixed_from_int(4,&v)&&v==4000000);CHECK(!so_fixed_from_int(INT64_MAX,&v));
    CHECK(so_fixed_mul(1500000,-2000000,&v)&&v==-3000000);
    CHECK(!so_fixed_mul(INT64_MIN,-1,&v));CHECK(!so_fixed_mul(INT64_MAX,2,&v));
    CHECK(so_fixed_div(-1000000,3000000,&v)&&v==-333333);CHECK(!so_fixed_div(1,0,&v));
    CHECK(!so_fixed_div(INT64_MAX,1,&v));CHECK(so_arena_reserve(0,1,&n)&&n==8);
    CHECK(so_arena_reserve(SO_ARENA_SIZE-8,8,&n)&&n==SO_ARENA_SIZE);
    CHECK(!so_arena_reserve(SO_ARENA_SIZE-8,9,&n));CHECK(!so_arena_reserve(0,SIZE_MAX,&n));CHECK(!so_arena_reserve(1,1,&n));
    for(a=-8;a<=8;a++)for(b=-8;b<=8;b++)for(c=-8;c<=8;c++)for(d=-8;d<=8;d++){
        long double z=(a-c)*phi+b-d;CHECK(so_resonance_cmp(a,b,c,d,&order)&&order==((z>0)-(z<0)));
    }
    CHECK(!so_resonance_cmp(INT64_MAX,0,0,0,&order));CHECK(so_resonance_cmp(872,534,0,0,&order)&&order>0);
}
static so_task_spec spec(unsigned op,unsigned caps,unsigned priority,unsigned cls,int64_t x,int64_t y){
    so_task_spec s;memset(&s,0,sizeof s);s.op=(uint8_t)op;s.caps=caps;s.priority=(uint8_t)priority;
    s.resonance_class=(uint8_t)cls;s.x=x;s.y=y;return s;
}
static void add(so_engine *e,unsigned n){unsigned i;for(i=0;i<n;i++)CHECK(so_add_agent(e,127,(uint8_t)i)==SO_OK);}
static so_anchor four(void){
    so_engine *e=so_init(seed);so_task_spec s;so_anchor a;uint32_t n;const so_record *log;so_record *copy;unsigned i;
    CHECK(e);CHECK(!so_init(seed));add(e,4);
    s=spec(SO_ADD,SO_COMPUTE,SO_LOW,0,1000000,2000000);CHECK(so_submit(e,&s)==SO_OK);
    s=spec(SO_EXPECT_EQ,SO_VERIFY,SO_HIGH,1,42,42);CHECK(so_submit(e,&s)==SO_OK);
    s=spec(SO_NORM,SO_COMPUTE|SO_REASON,SO_CRITICAL,2,872,534);CHECK(so_submit(e,&s)==SO_OK);
    s=spec(SO_STORE,SO_MEMORY,SO_NORMAL,3,0,0);s.payload_len=3;memcpy(s.payload,"abc",3);CHECK(so_submit(e,&s)==SO_OK);
    CHECK(so_tick(e)==SO_OK);CHECK(so_get_agent(e,2)->task==2);CHECK(so_get_agent(e,1)->task==1);
    CHECK(so_run(e)==SO_FINISHED);CHECK(so_ticks(e)==4);CHECK(so_memory_used(e)==8);
    CHECK(so_get_task(e,0)->result==3000000);CHECK(so_get_task(e,2)->result==-9580);
    for(i=0;i<4;i++){CHECK(so_get_task(e,i)->state==SO_DONE);CHECK(so_get_agent(e,i)->state==SO_IDLE);}
    CHECK(!so_get_task(e,4));CHECK(so_entropy_bound(e)==0);
    a=so_get_anchor(e);log=so_log(e,&n);CHECK(n==25&&so_verify_log(log,n,&a));
    copy=malloc((size_t)n*sizeof *copy);CHECK(copy);memcpy(copy,log,(size_t)n*sizeof *copy);
    copy[2].payload[95]^=1;CHECK(!so_verify_log(copy,n,&a));copy[2]=log[2];
    copy[2].signature[0]^=1;CHECK(!so_verify_log(copy,n,&a));copy[2]=log[2];
    copy[2]=log[3];CHECK(!so_verify_log(copy,n,&a));CHECK(!so_verify_log(log,n-1,&a));free(copy);
    {so_anchor wrong=a;wrong.public_key[0]^=1;CHECK(!so_verify_log(log,n,&wrong));wrong=a;wrong.head[0]^=1;CHECK(!so_verify_log(log,n,&wrong));}
    so_shutdown(e);return a;
}
static void engine_tests(void){
    so_anchor a=four(),b=four();so_engine *e;so_task_spec s;unsigned i;uint32_t n;
    CHECK(a.count==b.count&&!memcmp(a.head,b.head,32));
    printf("DETERMINISTIC_HEAD=");for(i=0;i<32;i++)printf("%02x",a.head[i]);puts("");
    e=so_init(seed);CHECK(e);add(e,4);s=spec(SO_ADD,SO_COMPUTE,SO_CRITICAL,0,1,2);CHECK(so_submit(e,&s)==SO_OK);
    a=so_get_anchor(e);CHECK(so_run(e)==SO_BLOCKED_ENTROPY);b=so_get_anchor(e);CHECK(a.count==b.count&&!memcmp(a.head,b.head,32)&&so_ticks(e)==0);so_shutdown(e);
    e=so_init(seed);CHECK(e);add(e,32);CHECK(so_add_agent(e,127,0)==SO_LIMIT);
    for(i=0;i<SO_MAX_TASKS;i++){s=spec(SO_ADD,SO_COMPUTE,SO_NORMAL,i%96,i,i);CHECK(so_submit(e,&s)==SO_OK);}
    CHECK(so_submit(e,&s)==SO_LIMIT);CHECK(so_run(e)==SO_FINISHED);CHECK(so_ticks(e)<=1024);
    for(i=0;i<SO_MAX_TASKS;i++)CHECK(so_get_task(e,i)->result==2*(int64_t)i);
    a=so_get_anchor(e);{const so_record *log=so_log(e,&n);CHECK(so_verify_log(log,n,&a));}
    printf("FULL_QUEUE_TICKS=%u\nFULL_QUEUE_SIGNED_RECORDS=%u\n",so_ticks(e),n);so_shutdown(e);
    e=so_init(seed);CHECK(e);add(e,20);s=spec(SO_ADD,SO_COMPUTE,SO_CRITICAL,19,1,2);CHECK(so_submit(e,&s)==SO_OK);
    CHECK(so_tick(e)==SO_OK&&so_entropy_bound(e)==200000&&so_get_agent(e,19)->state==SO_READY);CHECK(so_run(e)==SO_FINISHED);so_shutdown(e);
    e=so_init(seed);CHECK(e);CHECK(so_add_agent(e,SO_MEMORY,0)==SO_OK);s=spec(SO_ADD,SO_COMPUTE,SO_CRITICAL,0,1,2);CHECK(so_submit(e,&s)==SO_OK);
    CHECK(so_run(e)==SO_BLOCKED_CAPABILITY);so_shutdown(e);
    e=so_init(seed);CHECK(e);add(e,1);s=spec(SO_ADD,SO_COMPUTE,SO_CRITICAL,0,INT64_MAX,1);CHECK(so_submit(e,&s)==SO_OK);
    CHECK(so_run(e)==SO_FAILED_TASKS);CHECK(so_get_task(e,0)->state==SO_TASK_FAILED);so_shutdown(e);
    e=so_init(seed);CHECK(e);add(e,1);s=spec(SO_EXPECT_EQ,SO_VERIFY,SO_CRITICAL,0,1,2);
    CHECK(so_submit(e,&s)==SO_OK);CHECK(so_submit(e,&s)==SO_OK);CHECK(so_run(e)==SO_FAILED_TASKS);
    CHECK(so_get_agent(e,0)->state==SO_SUSPENDED);so_shutdown(e);
}
static void rollback_tests(void){
    so_engine *e=so_init(seed);so_task_spec s;so_anchor before,after;unsigned i;
    CHECK(e);add(e,4);
    for(i=0;i<4;i++){s=spec(i<2?SO_STORE:SO_EXPECT_EQ,i<2?SO_MEMORY:SO_VERIFY,SO_NORMAL,i,1,2);
        if(i<2){s.payload_len=1;s.payload[0]=42;}CHECK(so_submit(e,&s)==SO_OK);}
    CHECK(so_tick(e)==SO_OK);CHECK(so_tick(e)==SO_OK);before=so_get_anchor(e);
    CHECK(so_tick(e)==SO_BLOCKED_ENTROPY);after=so_get_anchor(e);
    CHECK(before.count==after.count&&!memcmp(before.head,after.head,32));CHECK(so_memory_used(e)==0);
    for(i=0;i<4;i++){CHECK(so_get_task(e,i)->state==SO_ASSIGNED);}so_shutdown(e);
    e=so_init(seed);CHECK(e);add(e,1);s=spec(SO_ADD,SO_COMPUTE,SO_LOW,0,1,2);CHECK(so_submit(e,&s)==SO_OK);
    s.priority=SO_CRITICAL;CHECK(so_submit(e,&s)==SO_OK);CHECK(so_tick(e)==SO_OK);CHECK(so_get_agent(e,0)->task==1);
    CHECK(so_run(e)==SO_FINISHED);so_shutdown(e);
}
static void array_tests(void){
    static so_narray a,b,c,regions[4];uint8_t owners[SO_MAX_TASKS]={0};int64_t total;
    a.cell[0][0]=2*SO_SCALE;a.cell[31][255]=-3*SO_SCALE;owners[255]=3;
    b.cell[0][0]=4*SO_SCALE;b.cell[31][255]=SO_SCALE;
    CHECK(so_n_invariant(&a,&total)&&total==-SO_SCALE);
    CHECK(so_n_partition(&a,owners,regions));CHECK(regions[0].cell[0][0]==2*SO_SCALE&&regions[3].cell[31][255]==-3*SO_SCALE);
    CHECK(so_n_closure(regions,&c)&&!memcmp(&a,&c,sizeof a));
    CHECK(so_n_product(&a,&b,&c)&&c.cell[0][0]==8*SO_SCALE&&c.cell[31][255]==-3*SO_SCALE);
    CHECK(so_n_difference(&a,&b,&c)&&c.cell[0][0]==-2*SO_SCALE);
    CHECK(so_n_composition(&a,&b,&c)&&c.cell[0][0]==10*SO_SCALE);
    CHECK(so_n_transform(&a,SO_SCALE,0,&c)&&!memcmp(&a,&c,sizeof a));
    b.cell[0][0]=INT64_MAX;
    CHECK(!so_n_product(&a,&b,&c)&&!memcmp(&a,&c,sizeof a));
    owners[0]=4;CHECK(!so_n_partition(&a,owners,regions));
    memset(&a,0,sizeof a);a.cell[0][0]=SO_SCALE;a.cell[0][1]=-SO_SCALE;b=a;
    CHECK(so_n_invariant(&a,&total)&&total==0);CHECK(so_n_composition(&a,&b,&c));
    CHECK(so_n_invariant(&c,&total)&&total==2*SO_SCALE);
}
static int replay(void){
    uint32_t c[SO_STATES]={0},bound,n;static so_narray a,b,regions[4];uint8_t owner[SO_MAX_TASKS]={0};int64_t total;
    for(n=20;n<=32;n++){c[0]=n-1;c[1]=1;CHECK(so_entropy_admit(c,&bound));printf("REPLAY_ENTROPY_%u=%u\n",n,bound);}
    a.cell[0][0]=SO_SCALE;a.cell[0][1]=-SO_SCALE;owner[1]=3;
    CHECK(so_n_invariant(&a,&total));printf("REPLAY_ARRAY_OMEGA=%" PRId64 "\n",total/SO_SCALE);
    CHECK(so_n_product(&a,&a,&b)&&so_n_invariant(&b,&total));printf("REPLAY_ARRAY_PRODUCT=%" PRId64 "\n",total/SO_SCALE);
    CHECK(so_n_difference(&a,&a,&b)&&so_n_invariant(&b,&total));printf("REPLAY_ARRAY_DIFFERENCE=%" PRId64 "\n",total/SO_SCALE);
    CHECK(so_n_composition(&a,&a,&b)&&so_n_invariant(&b,&total));printf("REPLAY_ARRAY_COMPOSITION=%" PRId64 "\n",total/SO_SCALE);
    CHECK(so_n_partition(&a,owner,regions)&&so_n_closure(regions,&b)&&so_n_invariant(&b,&total));printf("REPLAY_ARRAY_CLOSURE=%" PRId64 "\n",total/SO_SCALE);
    return 0;
}
int main(int argc,char **argv){
    if(argc==2&&!strcmp(argv[1],"--replay"))return replay();
    if(argc!=1)return 1;
    crypto_tests();arithmetic_tests();entropy_tests();array_tests();rollback_tests();engine_tests();
    printf("CHECKS=%u\nSTATUS=PASS\n",checks);return 0;
}
