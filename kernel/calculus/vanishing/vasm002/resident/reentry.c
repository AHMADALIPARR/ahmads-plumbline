/* SPDX-License-Identifier: AGPL-3.0-or-later */
/* Benchmark only: original CLI main re-entry (loads and decodes each call)
 * with identical serial interner reset, trace formatting, and warmup policy. */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
extern int vasm_original_main(int,char **);
extern void vanish_resident_reset_symbols(void);
static uint64_t ns(void) {
    struct timespec t;
    if(clock_gettime(CLOCK_MONOTONIC,&t)!=0)exit(2);
    return (uint64_t)t.tv_sec*UINT64_C(1000000000)+(uint64_t)t.tv_nsec;
}
static int invoke(char *path) {
    char *args[]={"vanish-vm",path,NULL};
    vanish_resident_reset_symbols();
    int rc=vasm_original_main(2,args);
    vanish_resident_reset_symbols();
    return rc||fflush(stdout);
}
int main(int argc,char **argv) {
    char *end; unsigned long n;
    if(argc!=3)return 2;
    errno=0;n=strtoul(argv[2],&end,10);
    if(errno||*end||!n||n>16384)return 2;
    if(invoke(argv[1]))return 1;
    for(unsigned i=1;i<=5;i++) {
        uint64_t t=ns();
        for(unsigned long j=0;j<n;j++)if(invoke(argv[1]))return 1;
        fprintf(stderr,"reentry\t%u\t%lu\t%"PRIu64"\n",i,n,ns()-t);
    }
}
