/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include "sovereign_orchestrator.h"
#include <inttypes.h>
#include <stdio.h>
#include <string.h>
int main(void){
    /* Public reproducibility seed; not a deployment identity. */
    uint8_t seed[32]={1};so_engine *e=so_init(seed);unsigned i;uint32_t n;so_anchor a;const so_record *records;
    if(!e)return 1;
    for(i=0;i<4;i++){
        so_task_spec s;memset(&s,0,sizeof s);s.op=SO_ADD;s.caps=SO_COMPUTE;s.priority=(uint8_t)i;s.resonance_class=(uint8_t)i;s.x=i*SO_SCALE;s.y=SO_SCALE;
        if(so_add_agent(e,SO_COMPUTE,(uint8_t)i)!=SO_OK||so_submit(e,&s)!=SO_OK)return 1;
    }
    if(so_run(e)!=SO_FINISHED)return 1;
    a=so_get_anchor(e);records=so_log(e,&n);
    printf("SOVEREIGN RESONANCE ORCHESTRATOR\nTICKS=%u\nENTROPY_UPPER_MICRONATS=%u\nAGENTS=%u\nTASKS=%u\nAUDIT_RECORDS=%u\n",so_ticks(e),so_entropy_bound(e),so_agent_count(e),so_task_count(e),n);
    for(i=0;i<4;i++)printf("TASK_%u_FIXED_RESULT=%" PRId64 "\n",i,so_get_task(e,i)->result);
    printf("SIGNED_CHAIN=%s\n",so_verify_log(records,n,&a)?"VALID":"INVALID");
    printf("HEAD=");for(i=0;i<32;i++)printf("%02x",a.head[i]);puts("");
    i=so_verify_log(records,n,&a)?0:1;so_shutdown(e);return (int)i;
}
