/* SPDX-License-Identifier: AGPL-3.0-or-later */
#define _GNU_SOURCE
#include "resident.h"
#include <stdint.h>
#include <inttypes.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

extern int vanish_resident_run_observed(const vanish_resident *,FILE *,FILE *,size_t *,size_t *);
typedef struct {
    vanish_resident *image;
    unsigned char digest[32];
    char *expected; size_t length;
    size_t modules, positive;
    uint64_t open_ns;
} specimen;
typedef struct { uint64_t run, check; size_t successes, failures, partitions; } totals;
static uint64_t now(void) { struct timespec t;if(clock_gettime(CLOCK_MONOTONIC,&t))exit(2);
    return (uint64_t)t.tv_sec*UINT64_C(1000000000)+(uint64_t)t.tv_nsec; }
static void print_hex(FILE *f,const unsigned char *d) { for(size_t i=0;i<32;i++)fprintf(f,"%02x",(unsigned)d[i]); }
static int open_image(specimen *s,const char *file,const char *trace,size_t modules,size_t positive) {
    FILE *f; long len;char err[256];uint64_t t=now();
    if(vanish_resident_open(file,&s->image,err,sizeof err)) {fprintf(stderr,"%s\n",err);return 1;}
    s->open_ns=now()-t; s->modules=modules;s->positive=positive;
    if(vanish_resident_instructions(s->image)!=20*modules+1)return 1;
    vanish_resident_digest(s->image,s->digest);
    f=fopen(trace,"rb");if(!f)return 1;
    if(fseek(f,0,SEEK_END) || (len=ftell(f))<0 || len>1024*1024 || fseek(f,0,SEEK_SET)){fclose(f);return 1;}
    s->length=(size_t)len;s->expected=malloc(s->length+1);
    if(!s->expected){fclose(f);return 1;}
    if(fread(s->expected,1,s->length,f)!=s->length){fclose(f);return 1;}
    s->expected[s->length]='\0';return fclose(f)!=0;
}
static void release(specimen *s) {vanish_resident_close(s->image);free(s->expected);s->image=NULL;s->expected=NULL;}
static int partition(specimen *s,totals *z,size_t part,FILE *events,FILE *parts) {
    char *trace=NULL,*errors=NULL,*line,*save=NULL;
    size_t bytes=0,errbytes=0,high=0,depth=0,ok=0,bad=0,pc=0,parsed=0;
    uint64_t t; int rc,failed=0;
    unsigned char after[32]; FILE *f=open_memstream(&trace,&bytes),*e=open_memstream(&errors,&errbytes);
    if(!f||!e){if(f)fclose(f);if(e)fclose(e);free(trace);free(errors);return 1;}
    t=now(); rc=vanish_resident_run_observed(s->image,f,e,&high,&depth);
    if(fclose(f)!=0)failed=1;
    if(fclose(e)!=0)failed=1;
    z->run+=now()-t;
    t=now();
    vanish_resident_digest(s->image,after);
    if(failed||errbytes||rc!=(s->positive==s->modules?0:1)||
       high!=s->modules+3 || depth!=s->modules ||
       bytes!=s->length || memcmp(trace,s->expected,bytes) ||
       memcmp(after,s->digest,32))goto fail;
    for(line=strtok_r(trace,"\n",&save);line;line=strtok_r(NULL,"\n",&save)) {
        int prefix=0;
        if(sscanf(line,"[%zu] %n",&pc,&prefix)!=1 || prefix<=0||pc!=parsed++)goto fail;
        const char *op=line+prefix;
        if(pc%20==18) {
            if(ok<s->positive) {
                if(strcmp(op,"ASSERT_ZERO OK: top is 0"))goto fail;
            } else {
                if(strcmp(op,"ASSERT_ZERO FAIL: residual -1") || bad)goto fail;
                ++bad;
                fprintf(events,"%zu\t%zu\t%zu\t%zu\tNA\tREFUTED_MINUS_ONE\tUNADMITTED\n",
                    z->successes+ok+1,part,ok+1,pc);
            }
        } else if(pc%20==19) {
            if(ok>=s->positive||bad||strcmp(op,"VERIFY_PROOF OK: digests match .vanish.hash"))goto fail;
            fprintf(events,"%zu\t%zu\t%zu\t%zu\t%zu\tOBSERVED_ZERO\tUNADMITTED\n",
                z->successes+ok+1,part,ok+1,pc-1,pc);++ok;
        } else if(pc==20*s->modules) {
            if(bad||strcmp(op,"HALT: top is 0"))goto fail;
        }
    }
    if(ok!=s->positive||bad!=(s->positive<s->modules?1u:0u)||
       parsed!=(bad?20*s->positive+19:20*s->modules+1))goto fail;
    fprintf(parts,"%zu\t%zu\t%zu\t%zu\t%zu\t%zu\t%d\t%zu\t",part,s->modules,ok,bad,high,depth,rc,parsed);
    print_hex(parts,after);fprintf(parts,"\tYES\tUNADMITTED\n");
    z->successes+=ok;z->failures+=bad;++z->partitions;
    z->check+=now()-t;free(trace);free(errors);return 0;
fail:
    fprintf(stderr,"partition %zu mismatch: rc=%d high=%zu depth=%zu bytes=%zu expected=%zu parsed=%zu ok=%zu bad=%zu\n",part,rc,high,depth,bytes,s->length,parsed,ok,bad);
    free(trace);free(errors);return 1;
}
int main(int argc,char **argv) {
    specimen primary={0},negative={0}; totals z={0};size_t chunk,nparts,attempted,expected;
    FILE *events=NULL,*parts=NULL;uint64_t close_ns,t;int rc=2,neg;
    char *end; unsigned long num;
    /* positive IMAGE CANONICAL_TRACE CHUNK EVENTS PARTITIONS
     * negative additionally takes late failing IMAGE and TRACE. */
    if(argc!=7&&argc!=9)return 2;
    neg=strcmp(argv[1],"negative")==0;
    if(neg!=(argc==9)||(!neg&&strcmp(argv[1],"positive")))return 2;
    num=strtoul(argv[4],&end,10);if(*end||!num||num>64||16384%num)return 2;
    chunk=(size_t)num;
    events=fopen(argv[5],"w");parts=fopen(argv[6],"w");if(!events||!parts)goto done;
    fprintf(events,"component\tpartition\tlocal_component\tassert_pc\tverify_pc\tresult\tauthority\n");
    fprintf(parts,"partition\tmodules\tassertions_ok\tassertions_failed\thighwater\tcleanup_depth\tvm_exit\ttrace_lines\tdecoded_digest\ttrace_exact\tauthority\n");
    if(open_image(&primary,argv[2],argv[3],chunk,chunk))goto done;
    if(neg&&open_image(&negative,argv[7],argv[8],65,64))goto done;
    nparts=neg?3:16384/chunk;
    for(attempted=1;attempted<=nparts;attempted++) {
        specimen *s=(neg&&attempted==2)?&negative:&primary;
        if(partition(s,&z,attempted,events,parts))goto done;
        if(z.failures)break;
    }
    expected=neg?chunk+64:16384;
    if(z.successes!=expected||z.failures!=(neg?1u:0u)||z.partitions!=(neg?2:nparts))goto done;
    if(fflush(events)||fflush(parts))goto done;
    t=now();release(&primary);release(&negative);close_ns=now()-t;
    printf("mode\tchunk_modules\tpartitions_planned\tpartitions_executed\tsuccesses\tfailures\tpartitions_skipped\tauthority\n");
    printf("%s\t%zu\t%zu\t%zu\t%zu\t%zu\t%zu\tUNADMITTED\n",argv[1],chunk,nparts,z.partitions,z.successes,z.failures,nparts-z.partitions);
    fprintf(stderr,"load_ns\texecution_ns\ttrace_digest_check_ns\tclose_ns\n%"PRIu64"\t%"PRIu64"\t%"PRIu64"\t%"PRIu64"\n",primary.open_ns+negative.open_ns,z.run,z.check,close_ns);
    rc=0;
done:
    release(&primary);release(&negative);
    if(events)fclose(events);
    if(parts)fclose(parts);
    return rc;
}
