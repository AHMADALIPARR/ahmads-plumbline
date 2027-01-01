/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
/* Repeat the original loader's verification, not a substitute VM. */
#define _POSIX_C_SOURCE 200809L
#include "verify.h"
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <time.h>
static uint64_t ns(struct timespec t){return (uint64_t)t.tv_sec*UINT64_C(1000000000)+(uint64_t)t.tv_nsec;}
int main(int argc,char **argv){
  if(argc!=2)return 2;
  for(unsigned trial=0;trial<6;trial++){
    struct timespec a,b;
    size_t total=0;
    if(clock_gettime(CLOCK_MONOTONIC,&a))return 1;
    for(unsigned i=0;i<100;i++){
      vanish_image_t v;char err[256];
      if(vanish_image_load(argv[1],&v,err,sizeof(err))!=0){fprintf(stderr,"%s\n",err);return 1;}
      total+=v.ninstrs;
      vanish_image_free(&v);
    }
    if(clock_gettime(CLOCK_MONOTONIC,&b)||!total)return 1;
    if(trial)printf("%u\t100\t%" PRIu64 "\t%zu\n",trial,ns(b)-ns(a),total);
  }
  return 0;
}
