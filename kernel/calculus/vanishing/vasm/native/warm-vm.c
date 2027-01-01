/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
/* Calls the original VM main compiled under a separate symbol. */
#define _POSIX_C_SOURCE 200809L
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <time.h>
extern int vasm_original_main(int,char **);
static uint64_t ns(struct timespec t){return (uint64_t)t.tv_sec*UINT64_C(1000000000)+(uint64_t)t.tv_nsec;}
int main(int argc,char **argv){
  if(argc!=2)return 2;
  for(unsigned trial=0;trial<6;trial++){
    struct timespec a,b;
    if(clock_gettime(CLOCK_MONOTONIC,&a))return 1;
    for(unsigned i=0;i<100;i++){
      if(vasm_original_main(argc,argv)||fflush(stdout))return 1;
    }
    if(clock_gettime(CLOCK_MONOTONIC,&b))return 1;
    if(trial)fprintf(stderr,"%u\t100\t%" PRIu64 "\n",trial,ns(b)-ns(a));
  }
  return 0;
}
