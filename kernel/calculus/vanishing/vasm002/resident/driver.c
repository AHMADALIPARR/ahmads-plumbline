/* SPDX-License-Identifier: AGPL-3.0-or-later */
#include "resident.h"
#include <errno.h>
#include <inttypes.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define MAX_CASES 128
typedef struct {
    char id[64],path[1024];
    int want;
    vanish_resident *image;
    unsigned char digest[32];
} item;
static uint64_t ns(void) {
    struct timespec t;
    if(clock_gettime(CLOCK_MONOTONIC,&t)!=0)exit(2);
    return (uint64_t)t.tv_sec*UINT64_C(1000000000)+(uint64_t)t.tv_nsec;
}
static int hex_digest(const item *p, unsigned char digest[32]) {
    vanish_resident_digest(p->image,digest);
    return memcmp(p->digest,digest,32)==0;
}
static void print_digest(const unsigned char *d) {
    size_t i; for(i=0;i<32;i++)printf("%02x",(unsigned)d[i]);
}
static int check(const char *manifest,const char *out) {
    item cases[MAX_CASES]={0}; size_t n=0,i,round;
    FILE *f=fopen(manifest,"r"); char err[256]; int rc=2;
    if(!f)return 2;
    printf("case\torder\topen_exit\trun_exit\tinstructions\timage_digest\tunchanged\tauthority\n");
    while(n<MAX_CASES) {
        item *p=&cases[n];
        int scan=fscanf(f,"%63s %1023s %d",p->id,p->path,&p->want);
        if(scan==EOF)break;
        if(scan!=3 || p->want<0 || p->want>2)goto done;
        if(strspn(p->id,"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")!=strlen(p->id))goto done;
        int open_rc=vanish_resident_open(p->path,&p->image,err,sizeof err);
        if(p->want==2) {
            if(open_rc!=1 || p->image)goto done;
            printf("%s\tload-only\t1\tNA\tNA\tNA\tNA\tUNADMITTED\n",p->id);
        } else {
            if(open_rc!=0) {fprintf(stderr,"%s: %s\n",p->id,err);goto done;}
            vanish_resident_digest(p->image,p->digest);
        }
        n++;
    }
    if(!feof(f) || n==0)goto done;
    /* Two complete orders with the same live handles, mixing residual and
     * malformed VM failures among valid images. */
    for(round=0;round<2;round++) {
        for(i=0;i<n;i++) {
            item *p=&cases[round ? n-i-1 : i];
            unsigned char after[32];
            char path[1400]; FILE *trace,*errors; int got;
            if(p->want==2)continue;
            if(snprintf(path,sizeof path,"%s/%s.%zu.trace",out,p->id,round)>=(int)sizeof path)goto done;
            trace=fopen(path,"w");if(!trace)goto done;
            if(snprintf(path,sizeof path,"%s/%s.%zu.err",out,p->id,round)>=(int)sizeof path){fclose(trace);goto done;}
            errors=fopen(path,"w");if(!errors){fclose(trace);goto done;}
            got=vanish_resident_run(p->image,trace,errors);
            if(fclose(trace)!=0 || fclose(errors)!=0)goto done;
            if(got!=p->want || !hex_digest(p,after))goto done;
            printf("%s\t%zu\t0\t%d\t%zu\t",p->id,round,got,vanish_resident_instructions(p->image));
            print_digest(after);printf("\tYES\tUNADMITTED\n");
        }
    }
    rc=0;
done:
    fclose(f);
    for(i=0;i<MAX_CASES;i++)vanish_resident_close(cases[i].image);
    return rc;
}
static int bench(const char *path,const char *count) {
    size_t b,j;
    char *end; unsigned long reps; char err[256]; item p={0}; uint64_t t;
    FILE *sink=fopen("/dev/null","w"); if(!sink)return 2;
    errno=0; reps=strtoul(count,&end,10);
    if(errno || *end || !reps || reps>16384){fclose(sink);return 2;}
    t=ns(); if(vanish_resident_open(path,&p.image,err,sizeof err)!=0) {fprintf(stderr,"%s\n",err);fclose(sink);return 2;}
    printf("open\t1\t1\t%"PRIu64"\n",ns()-t);
    vanish_resident_digest(p.image,p.digest);
    /* Trace formatting is included; output sink is identical to CLI timing.
     * Explicit flush ends each invocation, but image loading is not repeated. */
    if(vanish_resident_run(p.image,sink,sink)!=0 || fflush(sink)!=0)goto fail;
    for(b=1;b<=5;b++) {
        unsigned char after[32];
        t=ns();
        for(j=0;j<reps;j++)if(vanish_resident_run(p.image,sink,sink)!=0 || fflush(sink)!=0)goto fail;
        printf("resident\t%zu\t%lu\t%"PRIu64"\n",b,reps,ns()-t);
        if(!hex_digest(&p,after))goto fail;
    }
    t=ns();vanish_resident_close(p.image);printf("close\t1\t1\t%"PRIu64"\n",ns()-t);
    fclose(sink);return 0;
fail:
    vanish_resident_close(p.image);fclose(sink);return 2;
}
int main(int argc,char **argv) {
    if(argc!=4)return 2;
    if(strcmp(argv[1],"check")==0)return check(argv[2],argv[3]);
    if(strcmp(argv[1],"bench")==0)return bench(argv[2],argv[3]);
    return 2;
}
