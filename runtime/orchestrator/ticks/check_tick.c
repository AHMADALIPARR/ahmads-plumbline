/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include "world_tick.h"
#include <stdio.h>
#include <string.h>
#include <stdlib.h>

static unsigned passed,failed;
static void check(const char *label,int ok) {
    printf("%s %s\n",ok?"PASS":"FAIL",label);
    if(ok) ++passed; else ++failed;
}
int main(int argc,char **argv) {
    uint8_t image[]={1,2,3},controller[]={4,5,6},lattice[]={0,1,0};
    wt_blob b[WT_COMPONENTS]={{image,sizeof(image)},{controller,sizeof(controller)},{lattice,sizeof(lattice)}};
    wt_blob changed[WT_COMPONENTS];
    wt_meta m={0},n,x;
    uint8_t anchor[32],child[32],d[32],wire[WT_MANIFEST_BYTES],altered[32];
    unsigned i;
    FILE *f;
    if(argc!=2) return 2;
    m.epoch=1;m.lease_serial=1;m.total_cells=3;m.live_cells=2;m.bindings=1;
    memset(m.registry,1,32);memset(m.deed,2,32);memset(m.runtime,3,32);memset(m.journal,4,32);
    if(!wt_digest(&m,b,anchor)||!wt_encode(&m,b,wire)) return 2;
    check("genesis anchored digest",wt_verify(&m,b,anchor));
    check("repeat deterministic",wt_digest(&m,b,d)&&!memcmp(d,anchor,32));
    check("wire domain",!memcmp(wire,WT_DOMAIN,sizeof(WT_DOMAIN)-1));
    for(i=0;i<WT_COMPONENTS;i++){
        uint8_t *part=i==0?image:i==1?controller:lattice;
        part[0]^=1u;
        check("reject component mutation at same length",!wt_verify(&m,b,anchor));
        part[0]^=1u;
        memcpy(changed,b,sizeof(b));changed[i].length--;
        check("reject component truncation",!wt_verify(&m,changed,anchor));
        changed[i].length=0;
        check("reject empty component",!wt_digest(&m,changed,d));
        changed[i]=b[i];changed[i].bytes=NULL;
        check("reject absent component",!wt_digest(&m,changed,d));
    }
    x=m;x.live_cells=4;
    check("reject invalid live count",!wt_digest(&x,b,d));
    x=m;x.lease_serial=0;
    check("reject missing lease",!wt_digest(&x,b,d));
    x=m;x.epoch=0;
    check("reject missing epoch",!wt_digest(&x,b,d));
    x=m;x.bindings++;
    check("reject changed binding count",!wt_verify(&x,b,anchor));
    x=m;x.deed[0]^=1u;
    check("reject altered deed digest",!wt_verify(&x,b,anchor));
    x=m;x.runtime[0]^=1u;
    check("reject altered runtime digest",!wt_verify(&x,b,anchor));
    x=m;x.journal[0]^=1u;
    check("reject altered journal digest",!wt_verify(&x,b,anchor));
    x=m;x.previous[0]=1;
    check("reject nonzero genesis parent",!wt_digest(&x,b,d));
    x=m;x.tick=1;
    check("reject missing successor parent",!wt_digest(&x,b,d));
    n=m;n.tick=1;n.generation=1;n.lease_serial=2;memcpy(n.previous,anchor,32);
    if(!wt_digest(&n,b,child)) return 2;
    check("anchored successor",wt_successor(&m,b,anchor,&n,b,child));
    x=n;x.tick=2;
    check("reject skipped tick",wt_digest(&x,b,d)&&!wt_successor(&m,b,anchor,&x,b,d));
    x=n;x.epoch=3;
    check("reject skipped epoch",wt_digest(&x,b,d)&&!wt_successor(&m,b,anchor,&x,b,d));
    x=n;x.epoch=2;
    check("next epoch link only",wt_digest(&x,b,d)&&wt_successor(&m,b,anchor,&x,b,d));
    x=n;x.registry[0]^=1u;
    check("reject registry switch",wt_digest(&x,b,d)&&!wt_successor(&m,b,anchor,&x,b,d));
    x=n;x.previous[0]^=1u;
    check("reject wrong previous digest",wt_digest(&x,b,d)&&!wt_successor(&m,b,anchor,&x,b,d));
    memcpy(altered,anchor,32);altered[0]^=1u;
    check("reject untrusted parent",!wt_successor(&m,b,altered,&n,b,child));
    check("reject untrusted child",!wt_successor(&m,b,anchor,&n,b,altered));
    x=n;x.tick=2;x.generation=0;memcpy(x.previous,child,32);
    check("reject generation rollback",wt_digest(&x,b,d)&&!wt_successor(&n,b,child,&x,b,d));
    memcpy(changed,b,sizeof(b));changed[0].length=WT_MAX_IMAGE+1;
    check("reject excessive image size",!wt_digest(&m,changed,d));
    f=fopen(argv[1],"wb");
    if(!f) return 2;
    if(fwrite(wire,1,sizeof(wire),f)!=sizeof(wire)){fclose(f);return 2;}
    if(fclose(f)) return 2;
    printf("DIGEST=");
    for(i=0;i<32;i++) printf("%02x",(unsigned)anchor[i]);
    printf("\nCHECKS=%u/%u\n",passed,passed+failed);
    return failed?1:0;
}
