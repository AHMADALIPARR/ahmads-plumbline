/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#ifndef SO_GENERATION_GATE_INTERNAL_H
#define SO_GENERATION_GATE_INTERNAL_H
#include "../sovereign_orchestrator.h"
/* Trusted host only. Phase 0 issues/checks authority before execution;
   phase 1 consumes authority after mathematical verification, before publication;
   phase 2 cancels remaining authority after an unsuccessful execution.
   Scope is snapshot SHA-256 || expected output SHA-256 || configuration SHA-256. */
typedef int (*so_generation_gate)(void *context,unsigned phase,uint32_t generation,
                                  unsigned workers,const uint8_t scope[96],uint8_t receipt[32]);
enum so_status so_ca_generation_gated(so_engine *e,enum so_ca_mode mode,uint32_t width,uint32_t height,
    const uint8_t *table,size_t table_len,const uint8_t *snapshot,const uint8_t *reference,
    uint32_t frustration,uint32_t margin_micro,uint8_t *next,so_cooling *certificate,
    so_generation_gate gate,void *context);
#endif
