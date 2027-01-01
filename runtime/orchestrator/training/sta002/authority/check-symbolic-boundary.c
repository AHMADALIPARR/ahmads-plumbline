/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include "world_tick.h"
#include <stdio.h>
#include <string.h>
#include <stdint.h>

static unsigned passed, total;
static void check(const char *name, int ok) {
    ++total;
    if (ok) ++passed;
    printf("%s\t%s\n", name, ok ? "PASS" : "FAIL");
}
int main(void) {
    const uint8_t image[]={1,2,3}, controller[]={4,5,6}, lattice[]={0,0,0,0,0};
    const wt_blob blobs[WT_COMPONENTS]={{image,sizeof image},{controller,sizeof controller},{lattice,sizeof lattice}};
    const uint64_t far=UINT64_C(1)<<50;
    uint8_t parent[32], child[32], wrong[32];
    wt_meta p={0}, c;
    p.epoch=1; p.lease_serial=1; p.total_cells=5; p.bindings=1;
    memset(p.registry,1,32); memset(p.deed,2,32);
    memset(p.runtime,3,32); memset(p.journal,4,32);
    if(!wt_digest(&p,blobs,parent)) return 2;
    c=p; c.tick=far; c.generation=far; c.lease_serial=2;
    memcpy(c.previous,parent,32);
    check("DISTANT_CANDIDATE_DIGEST_IS_NOT_AUTHORITY",wt_digest(&c,blobs,child));
    check("REJECT_DISTANT_WORLD_TICK_SAME_LATTICE",!wt_successor(&p,blobs,parent,&c,blobs,child));
    c.tick=1; c.generation=1;
    check("SINGLE_SUCCESSOR_LINK",wt_digest(&c,blobs,child)&&wt_successor(&p,blobs,parent,&c,blobs,child));
    memcpy(wrong,child,32); wrong[0]^=1;
    check("REJECT_UNANCHORED_CANDIDATE",!wt_successor(&p,blobs,parent,&c,blobs,wrong));
    c.epoch=3;
    check("REJECT_SKIPPED_EPOCH",wt_digest(&c,blobs,child)&&!wt_successor(&p,blobs,parent,&c,blobs,child));
    c.epoch=1; c.lease_serial=0;
    check("REJECT_NO_LEASE_DESCRIPTOR",!wt_digest(&c,blobs,child));
    printf("WORLD_TICK_BOUNDARY\t%u/%u\n",passed,total);
    printf("SYNTHETIC_MANIFESTS_ONLY\tNO_LEASE_OR_WORM_PUBLICATION\n");
    return passed==total?0:1;
}
