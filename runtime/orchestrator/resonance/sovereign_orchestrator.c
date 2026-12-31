/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include "sovereign_orchestrator.h"
#include "narray.h"
#include "generation/gate_internal.h"
#include "crypto/sha256.h"
#include "crypto/vendor/monocypher.h"
#include "crypto/vendor/monocypher-ed25519.h"
#include <limits.h>
#include <string.h>

enum {EV_INIT=1, EV_AGENT=2, EV_SUBMIT=3, EV_TRANSITION=4,EV_GENERATION=5,EV_SHADOW_RECEIPT=6,EV_LEASE_COMMIT=7};
struct so_engine {
    uint8_t live, started, generation_open, generation_failed, secret[64], public_key[32];
    uint32_t tick,agents,tasks,records,entropy,generation;
    uint16_t table_len;uint8_t table[512],generation_state_hash[32];
    size_t used;
    so_agent agent[SO_MAX_AGENTS];
    so_task task[SO_MAX_TASKS];
    union {uint64_t align; uint8_t bytes[SO_ARENA_SIZE];} arena;
    so_record log[SO_LOG_MAX];
};
static so_engine instance;
static int valid(const so_engine *e){return e==&instance && e->live;}
static void put(uint8_t *p,uint64_t x,unsigned n){
    while(n){--n;p[n]=(uint8_t)x;x>>=8;}
}
static void record_digest(const so_record *r,uint8_t out[32]){
    uint8_t b[160];
    memcpy(b,"SOWORM01",8);put(b+8,r->sequence,8);put(b+16,r->tick,4);
    put(b+20,r->agent,4);put(b+24,r->task,4);put(b+28,r->event,4);
    memcpy(b+32,r->prev_hash,32);memcpy(b+64,r->payload,96);
    so_sha256(b,sizeof b,out);
}
static void append(so_engine *e,uint32_t event,uint32_t agent,uint32_t task,const uint8_t payload[96]){
    so_record *r=&e->log[e->records];
    memset(r,0,sizeof *r);r->sequence=(uint64_t)e->records+1;r->tick=e->tick;
    r->agent=agent;r->task=task;r->event=event;
    if(e->records)memcpy(r->prev_hash,e->log[e->records-1].curr_hash,32);
    memcpy(r->payload,payload,96);record_digest(r,r->curr_hash);
    crypto_ed25519_sign(r->signature,e->secret,r->curr_hash,32);
    e->records++;
}
static void spec_hash(const so_task_spec *s,uint8_t digest[32]){
    uint8_t b[27];
    memcpy(b,"TS01",4);put(b+4,s->caps,4);b[8]=s->priority;b[9]=s->resonance_class;b[10]=s->op;
    put(b+11,(uint64_t)s->x,8);put(b+19,(uint64_t)s->y,8);
    /* The length is explicitly bound by the hashed byte count. */
    so_sha256(b,27,digest);
    {uint8_t v[546];memcpy(v,digest,32);put(v+32,s->payload_len,2);
        memcpy(v+34,s->payload,s->payload_len);so_sha256(v,34+s->payload_len,digest);}
}
static int safe_mul(int64_t a,int64_t b,int64_t *out){
    if(a>0){if(b>0?a>INT64_MAX/b:b<INT64_MIN/a)return 0;}
    else if(a<0){if(b>0?a<INT64_MIN/b:(b<0&&a<INT64_MAX/b))return 0;}
    *out=a*b;return 1;
}
int so_fixed_from_int(int64_t x,int64_t *out){return out&&safe_mul(x,SO_SCALE,out);}
int so_fixed_mul(int64_t a,int64_t b,int64_t *out){int64_t p;if(!out||!safe_mul(a,b,&p))return 0;*out=p/SO_SCALE;return 1;}
int so_fixed_div(int64_t a,int64_t b,int64_t *out){
    int64_t p;if(!out||!b||!safe_mul(a,SO_SCALE,&p)||(p==INT64_MIN&&b==-1))return 0;
    *out=p/b;return 1;
}
int so_arena_reserve(size_t used,size_t bytes,size_t *next){
    size_t aligned;if(!next||used>SO_ARENA_SIZE||(used&7u)||bytes==0||bytes>SO_ARENA_SIZE-7u)return 0;
    aligned=(bytes+7u)&~(size_t)7u;if(aligned>SO_ARENA_SIZE-used)return 0;
    *next=used+aligned;return 1;
}
int so_entropy_admit(const uint32_t counts[SO_STATES],uint32_t *upper){
    uint32_t n=0,m=0,i;
    if(!counts||!upper)return 0;
    for(i=0;i<SO_STATES;i++){if(counts[i]>SO_MAX_AGENTS-n)return 0;n+=counts[i];if(counts[i]>m)m=counts[i];}
    if(n==0||m==n){*upper=0;return 1;}
    if(n>=20&&m==n-1){*upper=50000u+(3000000u+n-1u)/n;return *upper<=SO_ENTROPY_MAX;}
    return 0;
}
static int entropy_states(const so_engine *e,const uint8_t *states,uint32_t *bound){
    uint32_t c[SO_STATES]={0},i;
    for(i=0;i<e->agents;i++){if(states[i]>=SO_STATES)return 0;c[states[i]]++;}
    return so_entropy_admit(c,bound);
}
static int sgn(int64_t a){return (a>0)-(a<0);}
int so_resonance_cmp(int64_t a,int64_t b,int64_t c,int64_t d,int *order){
    int64_t x,t,u,v;int s;
    if(!order||a<-1000000||a>1000000||b<-1000000||b>1000000||
        c<-1000000||c>1000000||d<-1000000||d>1000000)return 0;
    x=a-c;t=x+2*(b-d); /* 2*(delta) = x sqrt(5) + t */
    if(!x||!t||sgn(x)==sgn(t)){*order=sgn(x?x:t);return 1;}
    u=5*x*x;v=t*t;s=sgn(u-v);
    *order=s*sgn(x);return 1;
}
static unsigned distance(uint8_t a,uint8_t b){
    unsigned d=a>b?a-b:b-a;return d<96u-d?d:96u-d;
}
static int better(const so_agent *a,const so_agent *b,const so_task_spec *t){
    unsigned da=distance(a->resonance_class,t->resonance_class),db=distance(b->resonance_class,t->resonance_class);
    int cmp=0;
    /* Cost = completed + cyclic_distance * (872 phi + 534)/2000.
       This is exact TRS/400 with the original common denominator 5. */
    if(!so_resonance_cmp(872*(int64_t)da,534*(int64_t)da+2000*(int64_t)a->completed,
                         872*(int64_t)db,534*(int64_t)db+2000*(int64_t)b->completed,&cmp))return 0;
    return cmp<0;
}
so_engine *so_init(const uint8_t seed[32]){
    uint8_t s[32],payload[96]={0};so_engine *e=&instance;
    if(!seed||e->live)return NULL;
    memset(e,0,sizeof *e);memcpy(s,seed,32);crypto_ed25519_key_pair(e->secret,e->public_key,s);
    crypto_wipe(s,sizeof s);e->live=1;
    memcpy(payload,e->public_key,32);put(payload+32,SO_MAX_AGENTS,4);put(payload+36,SO_MAX_TASKS,4);
    put(payload+40,SO_MAX_ITERATIONS,4);put(payload+44,SO_ENTROPY_MAX,4);
    append(e,EV_INIT,SO_NONE,SO_NONE,payload);return e;
}
void so_shutdown(so_engine *e){if(valid(e)){crypto_wipe(e->secret,sizeof e->secret);e->live=0;}}
enum so_status so_add_agent(so_engine *e,uint32_t caps,uint8_t cls){
    uint8_t p[96]={0};so_agent *a;
    if(!valid(e)||e->started||!caps||(caps&~127u)||cls>=96)return SO_INVALID;
    if(e->agents==SO_MAX_AGENTS||e->records==SO_LOG_MAX)return SO_LIMIT;
    a=&e->agent[e->agents];a->caps=caps;a->state=SO_IDLE;a->resonance_class=cls;a->task=SO_NONE;
    put(p,caps,4);p[4]=cls;append(e,EV_AGENT,e->agents,SO_NONE,p);e->agents++;return SO_OK;
}
static uint32_t op_caps(uint8_t op){
    switch(op){case SO_ADD:return SO_COMPUTE;case SO_EXPECT_EQ:return SO_VERIFY;
        case SO_NORM:return SO_REASON|SO_COMPUTE;case SO_STORE:return SO_MEMORY;case SO_TABLE_BLOCK:return SO_COMPUTE|SO_MEMORY|SO_VERIFY;default:return 0;}
}
enum so_status so_submit(so_engine *e,const so_task_spec *s){
    uint8_t p[96]={0};uint32_t required;
    if(!valid(e)||(e->started&&!e->generation_open)||!s||s->priority>SO_LOW||s->resonance_class>=96||s->payload_len>512||
        !(required=op_caps(s->op))||(s->caps&required)!=required||(s->caps&~127u)||
        (s->op==SO_STORE?!s->payload_len:s->op==SO_TABLE_BLOCK?(!e->generation_open||!s->payload_len||(s->payload_len&1u)):s->payload_len!=0))return SO_INVALID;
    if(e->tasks==SO_MAX_TASKS||e->records==SO_LOG_MAX)return SO_LIMIT;
    e->task[e->tasks].spec=*s;e->task[e->tasks].state=SO_PENDING;
    spec_hash(s,p);append(e,EV_SUBMIT,SO_NONE,e->tasks,p);e->tasks++;return SO_OK;
}
typedef struct {uint8_t state[SO_MAX_AGENTS];uint16_t assign[SO_MAX_AGENTS];int64_t result[SO_MAX_AGENTS];
    uint8_t bytes[SO_MAX_AGENTS][256];size_t offset[SO_MAX_AGENTS],used;uint32_t bound;} plan;
static void init_plan(const so_engine *e,plan *p){
    unsigned i;memset(p,0,sizeof *p);p->used=e->used;
    for(i=0;i<e->agents;i++){p->state[i]=e->agent[i].state;p->assign[i]=e->agent[i].task;}
}
static int plan_matrix(const so_engine *e,const plan *p,so_narray *out){
    uint8_t taken[SO_MAX_TASKS]={0};unsigned i;
    memset(out,0,sizeof *out);
    for(i=0;i<e->agents;i++){
        uint8_t next=p->state[i];uint16_t task=p->assign[i];
        if(next==SO_IDLE||next==SO_SUSPENDED)continue;
        if(task>=e->tasks||taken[task]||
           (e->agent[i].caps&e->task[task].spec.caps)!=e->task[task].spec.caps)return 0;
        taken[task]=1;out->cell[i][task]=SO_SCALE;
    }
    return 1;
}
static int plan_reconstruction(const so_engine *e,const plan *p){
    so_narray a,regions[4],b;uint8_t priorities[SO_MAX_TASKS]={0};int64_t sum1,sum2;unsigned i;
    if(!plan_matrix(e,p,&a))return 0;
    for(i=0;i<e->tasks;i++)priorities[i]=e->task[i].spec.priority;
    return so_n_partition(&a,priorities,regions)&&so_n_closure(regions,&b)&&
        !memcmp(&a,&b,sizeof a)&&so_n_invariant(&a,&sum1)&&so_n_invariant(&b,&sum2)&&sum1==sum2;
}
int so_assignment_matrix(const so_engine *e,so_narray *out){
    plan p;if(!valid(e)||!out)return 0;init_plan(e,&p);return plan_matrix(e,&p,out);
}
static unsigned changes(const so_engine *e,const plan *p){
    unsigned i,n=0;for(i=0;i<e->agents;i++)if(p->state[i]!=e->agent[i].state)n++;return n;
}
static int evaluate(const so_engine *e,const so_task_spec *s,int64_t *result,size_t *offset,size_t *used,uint8_t *bytes){
    int64_t x=s->x,y=s->y;size_t next;
    switch(s->op){
        case SO_ADD:return so_checked_add(x,y,result)?SO_COMPLETE:SO_FAILED;
        case SO_EXPECT_EQ:*result=(x==y);return x==y?SO_COMPLETE:SO_FAILED;
        case SO_NORM:
            if(x<-1000000||x>1000000||y<-1000000||y>1000000)return SO_FAILED;
            *result=-x*x+x*y+y*y;return SO_COMPLETE;
        case SO_STORE:
            if(!so_arena_reserve(*used,s->payload_len,&next))return SO_WAITING;
            *offset=*used;*used=next;*result=s->payload_len;return SO_COMPLETE;
        case SO_TABLE_BLOCK:{
            unsigned j,n=s->payload_len/2u;
            for(j=0;j<n;j++){unsigned idx=(unsigned)s->payload[2*j]*256u+s->payload[2*j+1];
                if(idx>=e->table_len)return SO_FAILED;
                bytes[j]=e->table[idx];}
            if(!so_arena_reserve(*used,n,&next))return SO_WAITING;
            *offset=*used;*used=next;*result=n;return SO_COMPLETE;
        }
        default:return SO_FAILED;
    }
}
static unsigned schedule(const so_engine *e,plan *p,unsigned max){
    unsigned pri,t,a,best,n=0;
    for(pri=SO_CRITICAL;pri<=SO_LOW;pri++)for(t=0;t<e->tasks;t++){
        const so_task *task=&e->task[t];if(task->state!=SO_PENDING||task->spec.priority!=pri)continue;
        best=SO_MAX_AGENTS;
        for(a=0;a<e->agents;a++)if(p->state[a]==SO_IDLE&&(e->agent[a].caps&task->spec.caps)==task->spec.caps){
            if(best==SO_MAX_AGENTS||better(&e->agent[a],&e->agent[best],&task->spec))best=a;
        }
        if(best==SO_MAX_AGENTS)continue;
        p->state[best]=SO_READY;p->assign[best]=(uint16_t)t;if(++n==max)return n;
    }
    return n;
}
static void commit(so_engine *e,const plan *p){
    unsigned i;
    e->tick++;e->started=1;e->entropy=p->bound;e->used=p->used;
    for(i=0;i<e->agents;i++){
        so_agent *a=&e->agent[i];uint8_t prev=a->state,next=p->state[i],payload[96]={0};
        uint16_t t=p->assign[i];
        if(prev==next)continue;
        if(next==SO_READY){a->task=t;e->task[t].state=SO_ASSIGNED;}
        if(prev==SO_EXECUTING){
            so_task *task=&e->task[t];task->result=p->result[i];task->offset=p->offset[i];
            if(next==SO_COMPLETE){task->state=SO_DONE;a->completed++;
                if(task->spec.op==SO_STORE)memcpy(e->arena.bytes+task->offset,task->spec.payload,task->spec.payload_len);
                if(task->spec.op==SO_TABLE_BLOCK)memcpy(e->arena.bytes+task->offset,p->bytes[i],(size_t)task->result);}
            else if(next==SO_FAILED){task->state=SO_TASK_FAILED;a->failures++;}
            else if(next==SO_WAITING){task->state=SO_TASK_WAITING;}
        }
        payload[0]=prev;payload[1]=next;put(payload+2,p->bound,4);
        put(payload+6,(uint64_t)p->result[i],8);put(payload+14,p->offset[i],8);
        if(t!=SO_NONE)spec_hash(&e->task[t].spec,payload+24);
        a->state=next;if(next==SO_IDLE||next==SO_SUSPENDED)a->task=SO_NONE;
        append(e,EV_TRANSITION,i,t,payload);
    }
}
enum so_status so_tick(so_engine *e){
    unsigned i,n,inflight=0,pending=0,waiting=0,failed=0;plan p;
    if(!valid(e)||!e->agents)return SO_INVALID;
    if(e->tick>=SO_MAX_ITERATIONS)return SO_LIMIT;
    init_plan(e,&p);
    for(i=0;i<e->agents;i++){
        const so_agent *a=&e->agent[i];switch(a->state){
            case SO_READY:p.state[i]=SO_EXECUTING;inflight++;break;
            case SO_EXECUTING:p.state[i]=(uint8_t)evaluate(e,&e->task[a->task].spec,&p.result[i],&p.offset[i],&p.used,p.bytes[i]);inflight++;break;
            case SO_COMPLETE:p.state[i]=SO_IDLE;inflight++;break;
            case SO_FAILED:p.state[i]=a->failures>=2?SO_SUSPENDED:SO_IDLE;inflight++;break;
            default:break;
        }
    }
    if(!inflight){
        for(i=0;i<e->tasks;i++){pending+=e->task[i].state==SO_PENDING;waiting+=e->task[i].state==SO_TASK_WAITING;failed+=e->task[i].state==SO_TASK_FAILED;}
        if(!pending)return waiting?SO_BLOCKED_RESOURCE:failed?SO_FAILED_TASKS:SO_FINISHED;
        if(!schedule(e,&p,SO_MAX_AGENTS))return SO_BLOCKED_CAPABILITY;
        if(!entropy_states(e,p.state,&p.bound)){init_plan(e,&p);
            if(!schedule(e,&p,1)||!entropy_states(e,p.state,&p.bound))return SO_BLOCKED_ENTROPY;}
    }
    if(!entropy_states(e,p.state,&p.bound))return SO_BLOCKED_ENTROPY;
    if(!plan_reconstruction(e,&p))return SO_INVALID;
    n=changes(e,&p);if(!n)return SO_INVALID;
    if(n>SO_LOG_MAX-e->records)return SO_LIMIT;
    commit(e,&p);return SO_OK;
}
enum so_status so_run(so_engine *e){enum so_status s;do{s=so_tick(e);}while(s==SO_OK);return s;}
uint32_t so_ticks(const so_engine *e){return valid(e)?e->tick:0;}
uint32_t so_entropy_bound(const so_engine *e){return valid(e)?e->entropy:UINT32_MAX;}
uint32_t so_agent_count(const so_engine *e){return valid(e)?e->agents:0;}
uint32_t so_task_count(const so_engine *e){return valid(e)?e->tasks:0;}
size_t so_memory_used(const so_engine *e){return valid(e)?e->used:0;}
const so_agent *so_get_agent(const so_engine *e,unsigned i){return valid(e)&&i<e->agents?&e->agent[i]:NULL;}
const so_task *so_get_task(const so_engine *e,unsigned i){return valid(e)&&i<e->tasks?&e->task[i]:NULL;}
const so_record *so_log(const so_engine *e,uint32_t *n){if(!valid(e)||!n)return NULL;*n=e->records;return e->log;}
so_anchor so_get_anchor(const so_engine *e){
    so_anchor a={0,{0},{0}};if(valid(e)){a.count=e->records;memcpy(a.public_key,e->public_key,32);
        if(a.count)memcpy(a.head,e->log[a.count-1].curr_hash,32);}return a;
}
int so_verify_log(const so_record *log,uint32_t count,const so_anchor *trusted){
    uint8_t previous[32]={0},digest[32];uint32_t i,tick=0;
    if(!log||!trusted||!count||count>SO_LOG_MAX||count!=trusted->count)return 0;
    for(i=0;i<count;i++){
        const so_record *r=&log[i];
        if(r->sequence!=(uint64_t)i+1||r->tick<tick||r->tick>SO_MAX_ITERATIONS||r->event<EV_INIT||r->event>EV_LEASE_COMMIT||
            (i==0?(r->event!=EV_INIT||r->tick!=0||memcmp(r->payload,trusted->public_key,32)!=0):r->event==EV_INIT)||
            memcmp(r->prev_hash,previous,32))return 0;
        if(r->event==EV_LEASE_COMMIT){
            static const uint8_t zero[32]={0};
            if(i+1>=count||log[i+1].event!=EV_GENERATION||log[i+1].task!=r->task||
               log[i+1].tick!=r->tick||!memcmp(r->payload+32,zero,32)||
               r->payload[64]||r->payload[65]||r->payload[66]||
               !r->payload[67]||r->payload[67]>SO_MAX_AGENTS)return 0;
            so_sha256(log[i+1].payload,96,digest);
            if(memcmp(digest,r->payload,32))return 0;
        }
        record_digest(r,digest);
        if(memcmp(digest,r->curr_hash,32)||crypto_ed25519_check(r->signature,trusted->public_key,digest,32))return 0;
        memcpy(previous,digest,32);tick=r->tick;
    }
    return !memcmp(previous,trusted->head,32);
}

/* Only stencil indexing and table dispatch live here. The transition law is
   supplied by the original mathematical backend, never duplicated by rule. */
static unsigned cell_at(const uint8_t *cells,uint32_t w,uint32_t h,int r,int c){
    if(r<0||c<0||(uint32_t)r>=h||(uint32_t)c>=w)return 0;
    return cells[(size_t)r*w+(unsigned)c];
}
static unsigned stencil(enum so_ca_mode mode,uint32_t w,uint32_t h,const uint8_t *v,size_t i){
    if(mode==SO_CA_RING)return 4u*v[(i+w-1)%w]+2u*v[i]+v[(i+1)%w];
    {
        unsigned index=v[i];int row=(int)(i/w),col=(int)(i%w),dy,dx;
        for(dy=-1;dy<=1;dy++)for(dx=-1;dx<=1;dx++)if(dy||dx)
            index=2u*index+cell_at(v,w,h,row+dy,col+dx);
        return index;
    }
}
uint32_t so_generation_count(const so_engine *e){return valid(e)?e->generation:0;}
static enum so_status generation_impl(so_engine *e,enum so_ca_mode mode,uint32_t w,uint32_t h,
    const uint8_t *table,size_t table_len,const uint8_t *snapshot,const uint8_t *reference,
    uint32_t frustration,uint32_t margin,uint8_t *next,so_cooling *cert,
    so_generation_gate gate,void *context){
    uint8_t candidate[SO_CA_MAX_CELLS],payload[96],config[548]={0},receipt[32]={0},lease_payload[96]={0};
    size_t n,i,a,begin,end,base;unsigned blocks;enum so_status status;
    if(!valid(e)||e->generation_failed||!e->agents||!cert||!snapshot||!reference||!next||!table||
       !w||!h||w>SO_CA_MAX_CELLS/h||
       (mode!=SO_CA_RING&&mode!=SO_CA_LIFE_DEAD)||
       (mode==SO_CA_RING?(h!=1||table_len!=8):(w!=h||table_len!=512)))return SO_INVALID;
    n=(size_t)w*h;
    if(!so_cooling_certify(frustration,margin,cert))return SO_INVALID;
    if(!cert->admitted)return SO_BLOCKED_DECISION;
    for(i=0;i<n;i++)if(snapshot[i]>1||reference[i]>1)return SO_INVALID;
    for(i=0;i<table_len;i++)if(table[i]>1)return SO_INVALID;
    so_sha256(snapshot,n,payload);
    if(e->generation&&memcmp(payload,e->generation_state_hash,32))return SO_BLOCKED_REFERENCE;
    for(i=0;i<e->tasks;i++)if(e->task[i].state!=SO_DONE)return SO_INVALID;
    for(i=0;i<e->agents;i++)if(e->agent[i].state!=SO_IDLE)return SO_INVALID;
    blocks=n>=e->agents?e->agents:1;
    if((n+blocks-1)/blocks>256u||blocks>SO_MAX_TASKS-e->tasks||
       e->records>=SO_LOG_MAX)return SO_LIMIT;
    so_sha256(reference,n,payload+32);
    put(config,e->generation+1,4);put(config+4,mode,4);put(config+8,w,4);put(config+12,h,4);
    put(config+16,frustration,4);put(config+20,margin,4);put(config+24,cert->temperature_lo,4);
    put(config+28,cert->temperature_hi,4);put(config+32,cert->decision_entropy_upper,4);
    memcpy(config+36,table,table_len);so_sha256(config,36+table_len,payload+64);
    if(gate&&!gate(context,0,e->generation+1,e->agents,payload,receipt))return SO_BLOCKED_AUTHORITY;
    base=e->tasks;e->table_len=(uint16_t)table_len;memcpy(e->table,table,table_len);
    e->generation_open=1;
    for(a=0;a<blocks;a++){
        so_task_spec s;memset(&s,0,sizeof s);s.caps=SO_COMPUTE|SO_MEMORY|SO_VERIFY;
        s.op=SO_TABLE_BLOCK;s.priority=SO_CRITICAL;s.resonance_class=(uint8_t)(a%96);
        begin=n*a/blocks;end=n*(a+1)/blocks;s.payload_len=(uint16_t)(2*(end-begin));
        for(i=begin;i<end;i++){unsigned idx=stencil(mode,w,h,snapshot,i);
            s.payload[2*(i-begin)]=(uint8_t)(idx>>8);s.payload[2*(i-begin)+1]=(uint8_t)idx;}
        status=so_submit(e,&s);if(status!=SO_OK){e->generation_failed=1;e->generation_open=0;if(gate)gate(context,2,e->generation+1,e->agents,payload,receipt);return status;}
    }
    e->generation_open=0;
    status=so_run(e);if(status!=SO_FINISHED){e->generation_failed=1;if(gate)gate(context,2,e->generation+1,e->agents,payload,receipt);return status;}
    for(a=0;a<blocks;a++){
        const so_task *t=&e->task[base+a];begin=n*a/blocks;end=n*(a+1)/blocks;
        if(t->state!=SO_DONE||t->result!=(int64_t)(end-begin)||t->offset>e->used||
           end-begin>e->used-t->offset){e->generation_failed=1;if(gate)gate(context,2,e->generation+1,e->agents,payload,receipt);return SO_INVALID;}
        memcpy(candidate+begin,e->arena.bytes+t->offset,end-begin);
    }
    if(memcmp(candidate,reference,n)){e->generation_failed=1;if(gate)gate(context,2,e->generation+1,e->agents,payload,receipt);return SO_BLOCKED_REFERENCE;}
    if((gate?2u:1u)>SO_LOG_MAX-e->records){e->generation_failed=1;if(gate)gate(context,2,e->generation+1,e->agents,payload,receipt);return SO_LIMIT;}
    /* The signed generation binds both snapshots and exact configuration.
       No caller boolean or entropy value can replace the independent result. */
    so_sha256(candidate,n,payload+32);
    if(gate){
        static const uint8_t zero[32]={0};
        memset(receipt,0,sizeof receipt);
        if(!gate(context,1,e->generation+1,e->agents,payload,receipt)||!memcmp(receipt,zero,32)){
            e->generation_failed=1;gate(context,2,e->generation+1,e->agents,payload,receipt);return SO_BLOCKED_AUTHORITY;
        }
        so_sha256(payload,sizeof payload,lease_payload);memcpy(lease_payload+32,receipt,32);
        put(lease_payload+64,e->agents,4);
        append(e,EV_LEASE_COMMIT,SO_NONE,e->generation+1,lease_payload);
    }
    e->generation++;append(e,EV_GENERATION,SO_NONE,e->generation,payload);
    memcpy(e->generation_state_hash,payload+32,32);
    memcpy(next,candidate,n);return SO_OK;
}

enum so_status so_ca_generation(so_engine *e,enum so_ca_mode mode,uint32_t w,uint32_t h,
    const uint8_t *table,size_t table_len,const uint8_t *snapshot,const uint8_t *reference,
    uint32_t frustration,uint32_t margin,uint8_t *next,so_cooling *cert){
    return generation_impl(e,mode,w,h,table,table_len,snapshot,reference,frustration,margin,next,cert,NULL,NULL);
}
enum so_status so_ca_generation_gated(so_engine *e,enum so_ca_mode mode,uint32_t w,uint32_t h,
    const uint8_t *table,size_t table_len,const uint8_t *snapshot,const uint8_t *reference,
    uint32_t frustration,uint32_t margin,uint8_t *next,so_cooling *cert,
    so_generation_gate gate,void *context){
    if(!gate)return SO_BLOCKED_AUTHORITY;
    return generation_impl(e,mode,w,h,table,table_len,snapshot,reference,frustration,margin,next,cert,gate,context);
}

enum so_status so_shadow_receipt(so_engine *e,const uint8_t *receipt,size_t length,const uint8_t expected[32]){
    uint8_t payload[96]={0};unsigned i;
    if(!valid(e)||!e->generation||e->generation_failed||!receipt||!expected||!length||length>16384)return SO_INVALID;
    for(i=0;i<e->agents;i++)if(e->agent[i].state!=SO_IDLE)return SO_INVALID;
    if(e->records>=SO_LOG_MAX)return SO_LIMIT;
    so_sha256(receipt,length,payload);
    if(memcmp(payload,expected,32))return SO_BLOCKED_REFERENCE;
    memcpy(payload+32,expected,32);put(payload+64,length,8);
    append(e,EV_SHADOW_RECEIPT,SO_NONE,e->generation,payload);
    return SO_OK;
}
