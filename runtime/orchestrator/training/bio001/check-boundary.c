/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include "world_tick.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static unsigned n,pass;
static void check(const char *s,int ok){++n;if(ok)++pass;printf("%s\t%s\n",s,ok?"PASS":"FAIL");}
static int load(const char *path,wt_blob *b) {
    FILE *f=fopen(path,"rb"); if(!f)return 0;
    if(fseek(f,0,SEEK_END)){fclose(f);return 0;}
    long len=ftell(f);
    if(len<=0||(unsigned long)len>WT_MAX_IMAGE||fseek(f,0,SEEK_SET)){fclose(f);return 0;}
    uint8_t *p=malloc((size_t)len);
    if(!p){fclose(f);return 0;}
    int ok=fread(p,1,(size_t)len,f)==(size_t)len&&!ferror(f);
    if(fclose(f))ok=0;
    if(!ok){free(p);return 0;} b->bytes=p;b->length=(size_t)len;return 1;
}
int main(int argc,char **argv) {
    /* These are real candidate snapshot bytes and deliberately synthetic
       positive-test metadata. The active registry has NO graph lease. */
    if(argc!=7)return 2;
    wt_blob p[WT_COMPONENTS]={{0}},c[WT_COMPONENTS]={{0}},changed[WT_COMPONENTS];int rc=2;
    wt_meta a={0},b;
    uint8_t pa[32],ca[32],wrong[32],zero[32]={0};
    for(unsigned i=0;i<WT_COMPONENTS;i++)if(!load(argv[1+i],&p[i])||!load(argv[4+i],&c[i]))goto out;
    a.epoch=1;a.total_cells=5;a.live_cells=5;a.bindings=1;
    memset(a.registry,1,32);memset(a.deed,2,32);memset(a.runtime,3,32);memset(a.journal,4,32);
    check("ACTUAL_NO_GRAPH_LEASE_DECLINES_MANIFEST",!wt_digest(&a,p,pa));
    /* Synthetic lease number tests byte-binding only, not an issued lease. */
    a.lease_serial=1;
    if(!wt_digest(&a,p,pa))goto out;
    b=a;b.tick=1;b.generation=1;b.lease_serial=2;memcpy(b.previous,pa,32);
    if(!wt_digest(&b,c,ca))goto out;
    check("SYNTHETIC_CANDIDATE_LINK",wt_successor(&a,p,pa,&b,c,ca));
    for(unsigned i=0;i<WT_COMPONENTS;i++){
        memcpy(changed,c,sizeof c);changed[i]=p[i];
        /* Graph may remain identical on the starved step; compare if changed. */
        if(changed[i].length!=c[i].length||memcmp(changed[i].bytes,c[i].bytes,c[i].length))
            check("REJECT_PREVIOUS_COMPONENT_SUBSTITUTION",!wt_verify(&b,changed,ca));
        uint8_t *bytes=(uint8_t *)c[i].bytes;bytes[0]^=1;
        check("REJECT_SNAPSHOT_BYTE_MUTATION",!wt_verify(&b,c,ca));bytes[0]^=1;
    }
    memcpy(wrong,ca,32);wrong[0]^=1;
    check("REJECT_UNANCHORED_CANDIDATE",!wt_successor(&a,p,pa,&b,c,wrong));
    check("REJECT_ZERO_ANCHOR",!wt_verify(&b,c,zero));
    ++b.tick;check("REJECT_SKIPPED_TICK",wt_digest(&b,c,wrong)&&!wt_successor(&a,p,pa,&b,c,wrong));
    printf("SYNTHETIC_MANIFEST_BOUNDARY\t%u/%u\nWORLD_TICKS_COMMITTED\t0\n",pass,n);
    rc=pass==n?0:1;
out:
    for(unsigned i=0;i<WT_COMPONENTS;i++){free((void*)p[i].bytes);free((void*)c[i].bytes);}
    return rc;
}
