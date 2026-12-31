/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include "world_tick.h"
#include "../resonance/crypto/sha256.h"
#include <string.h>

static int nonzero(const uint8_t d[32]) {
    unsigned i; uint8_t acc=0;
    for(i=0;i<32;i++) acc |= d[i];
    return acc != 0;
}
static uint8_t *put64(uint8_t *p,uint64_t n) {
    unsigned i;
    for(i=0;i<8;i++) p[i]=(uint8_t)(n>>(56u-8u*i));
    return p+8;
}
static uint8_t *put32(uint8_t *p,const uint8_t d[32]) {
    memcpy(p,d,32);
    return p+32;
}
int wt_encode(const wt_meta *m,const wt_blob b[WT_COMPONENTS],
              uint8_t out[WT_MANIFEST_BYTES]) {
    uint8_t tmp[WT_MANIFEST_BYTES],d[32],*p=tmp; unsigned i;
    if(!m || !b || !out || !m->epoch || !m->lease_serial ||
       m->live_cells>m->total_cells || !nonzero(m->registry) ||
       !nonzero(m->deed) || !nonzero(m->runtime) || !nonzero(m->journal) ||
       ((m->tick==0) != (!nonzero(m->previous)))) return 0;
    for(i=0;i<WT_COMPONENTS;i++)
        if(!b[i].bytes || !b[i].length || b[i].length>WT_MAX_IMAGE) return 0;
    memcpy(p,WT_DOMAIN,sizeof(WT_DOMAIN)-1u); p+=sizeof(WT_DOMAIN)-1u;
    p=put64(p,m->tick); p=put64(p,m->epoch); p=put64(p,m->lease_serial);
    p=put64(p,m->generation); p=put64(p,m->total_cells);
    p=put64(p,m->live_cells); p=put64(p,m->bindings);
    p=put32(p,m->previous); p=put32(p,m->registry); p=put32(p,m->deed);
    p=put32(p,m->runtime); p=put32(p,m->journal);
    for(i=0;i<WT_COMPONENTS;i++) {
        p=put64(p,(uint64_t)b[i].length);
        so_sha256(b[i].bytes,b[i].length,d);
        p=put32(p,d);
    }
    if((size_t)(p-tmp)!=sizeof(tmp)) return 0;
    memcpy(out,tmp,sizeof(tmp));
    return 1;
}
int wt_digest(const wt_meta *m,const wt_blob b[WT_COMPONENTS],uint8_t out[32]) {
    uint8_t wire[WT_MANIFEST_BYTES],d[32];
    if(!out || !wt_encode(m,b,wire)) return 0;
    so_sha256(wire,sizeof(wire),d);
    memcpy(out,d,sizeof(d));
    return 1;
}
int wt_verify(const wt_meta *m,const wt_blob b[WT_COMPONENTS],const uint8_t expected[32]) {
    uint8_t d[32];
    return expected && wt_digest(m,b,d) && memcmp(d,expected,32)==0;
}
int wt_successor(const wt_meta *parent,const wt_blob old[WT_COMPONENTS],
                 const uint8_t parent_anchor[32],const wt_meta *child,
                 const wt_blob next[WT_COMPONENTS],const uint8_t child_anchor[32]) {
    if(!wt_verify(parent,old,parent_anchor) || !wt_verify(child,next,child_anchor)) return 0;
    return parent->tick!=UINT64_MAX && child->tick==parent->tick+1 &&
           child->generation>=parent->generation &&
           memcmp(parent->registry,child->registry,32)==0 &&
           memcmp(child->previous,parent_anchor,32)==0 &&
           (child->epoch==parent->epoch ||
            (parent->epoch!=UINT64_MAX && child->epoch==parent->epoch+1));
}
