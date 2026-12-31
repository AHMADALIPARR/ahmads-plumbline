/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
/* Compile the unchanged imported C artifact directly; no copied implementation. */
#define main original_demo_main
#include "../../orchestrator.c"
#undef main
#include <math.h>
int main(void){
    static orchestrator_t e;
    agent_t a,b;
    agent_init(&a,0,CAP_COMPUTE);agent_init(&b,1,CAP_COMPUTE);
    a.state=AGENT_IDLE;b.state=AGENT_EXECUTING;
    if(agent_compute_entropy(&a)!=0||agent_compute_entropy(&b)!=0||log(2.0)<=0.20)return 1;
    puts("ORIGINAL_MIXED_POPULATION_ONE_HOT_ZERO=REPRODUCED");
    if(worm_append(&e,0,0,1,(const uint8_t*)"payload",7)||worm_append(&e,1,0,2,(const uint8_t*)"second",6))return 1;
    if(worm_verify_chain(&e))return 1;
    e.audit_log[0].payload[0]^=1;
    if(worm_verify_chain(&e))return 1;
    puts("ORIGINAL_PAYLOAD_MUTATION_NOT_DETECTED=REPRODUCED");
    e.audit_log[1].signature[0]^=1;
    if(worm_verify_chain(&e))return 1;
    puts("ORIGINAL_SIGNATURE_MUTATION_NOT_DETECTED=REPRODUCED");
    e.audit_log[1].prev_hash[0]^=1;
    if(!worm_verify_chain(&e))return 1;
    puts("ORIGINAL_LINK_MUTATION_DETECTED=PASS");
    return 0;
}
