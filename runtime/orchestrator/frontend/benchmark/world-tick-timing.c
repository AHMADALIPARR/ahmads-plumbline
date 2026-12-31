/* Benchmark only: time existing wt_digest with fixture inputs or an actual image
   alongside explicitly synthetic controller/lattice. This is not publication. */
#define _POSIX_C_SOURCE 200809L
#include "world_tick.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <inttypes.h>
#include <time.h>
static uint64_t ns(struct timespec t) {
    return (uint64_t)t.tv_sec*UINT64_C(1000000000)+(uint64_t)t.tv_nsec;
}
static int run(const char *name, const wt_meta *meta, const wt_blob blobs[3], unsigned ops, const char *aux) {
    struct timespec a,b;
    uint8_t expected[32], digest[32];
    unsigned s,i;
    if(!wt_digest(meta,blobs,expected)) return 0; /* warm-up */
    fprintf(stderr,"%s_digest=",name);
    for(i=0;i<32;i++)fprintf(stderr,"%02x",(unsigned)expected[i]);
    fputc('\n',stderr);
    for(s=1;s<=10;s++) {
        if(clock_gettime(CLOCK_MONOTONIC,&a))return 0;
        for(i=0;i<ops;i++)if(!wt_digest(meta,blobs,digest))return 0;
        if(clock_gettime(CLOCK_MONOTONIC,&b))return 0;
        if(memcmp(expected,digest,32))return 0;
        printf("%s\t%u\t%" PRIu64 "\t%u\t\t%s\n",name,s,ns(b)-ns(a),ops,aux);
    }
    return 1;
}
int main(int argc,char **argv) {
    uint8_t image[]={1,2,3},controller[]={4,5,6},lattice[]={0,1,0};
    wt_blob b[WT_COMPONENTS]={{image,sizeof(image)},{controller,sizeof(controller)},{lattice,sizeof(lattice)}};
    wt_meta m={0}; FILE *f; long length; uint8_t *data;
    char aux[80];
    if(argc!=2)return 2;
    m.epoch=1;m.lease_serial=1;m.total_cells=3;m.live_cells=2;m.bindings=1;
    memset(m.registry,1,32);memset(m.deed,2,32);memset(m.runtime,3,32);memset(m.journal,4,32);
    if(!run("world_tick_digest_small_fixture",&m,b,1000,"9_snapshot_bytes"))return 1;
    f=fopen(argv[1],"rb");if(!f)return 2;
    if(fseek(f,0,SEEK_END))return 2;
    length=ftell(f);if(length<=0||(unsigned long)length>WT_MAX_IMAGE||fseek(f,0,SEEK_SET))return 2;
    data=malloc((size_t)length);if(!data)return 2;
    if(fread(data,1,(size_t)length,f)!=(size_t)length||fclose(f))return 2;
    b[0].bytes=data;b[0].length=(size_t)length;
    if(snprintf(aux,sizeof(aux),"%ld_snapshot_bytes",length+6)<0)return 2;
    if(!run("world_tick_digest_image_fixture",&m,b,1,aux))return 1;
    free(data);return 0;
}
