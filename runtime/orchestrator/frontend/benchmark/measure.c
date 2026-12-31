/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
/* Linux host measurement only: child wall time and wait4 peak RSS. */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdint.h>
#include <inttypes.h>
#include <stdlib.h>
#include <sys/wait.h>
#include <sys/resource.h>
#include <time.h>
#include <unistd.h>
#include <errno.h>
static uint64_t ns(struct timespec t){return (uint64_t)t.tv_sec*UINT64_C(1000000000)+(uint64_t)t.tv_nsec;}
int main(int argc,char **argv){
    struct timespec start,end; struct rusage u; int status; pid_t p,w; FILE *out;
    if(argc<3)return 2;
    if(clock_gettime(CLOCK_MONOTONIC,&start))return 2;
    p=fork();if(p<0)return 2;
    if(!p){execvp(argv[2],&argv[2]);_exit(127);}
    do{w=wait4(p,&status,0,&u);}while(w<0&&errno==EINTR);
    if(w!=p||clock_gettime(CLOCK_MONOTONIC,&end))return 2;
    out=fopen(argv[1],"w");if(!out)return 2;
    fprintf(out,"%" PRIu64 "\t%ld\n",ns(end)-ns(start),u.ru_maxrss);
    if(fclose(out))return 2;
    return WIFEXITED(status)?WEXITSTATUS(status):128;
}
