/* SPDX-License-Identifier: AGPL-3.0-or-later */
#include "resident.h"
#include "elfio.h"
#include "opcodes.h"
#include "verify.h"
#include "poly.h"
#include "sha256.h"
#include <stdlib.h>
#include <string.h>

#define STACK_MAX 1024
typedef struct { poly_t *stack[STACK_MAX]; size_t sp; } execution;
struct vanish_resident { vanish_image_t image; };

/* Definition appended to the unchanged original math/poly.c in the build
 * output only. Original interning is process-global; reset serially so no
 * prior invocation affects a subsequent invocation's variable ordering. */
void vanish_resident_reset_symbols(void);
size_t vanish_resident_symbol_count(void);

static void stack_push(execution *ctx, poly_t *p) { ctx->stack[ctx->sp++] = p; }
static poly_t *stack_pop(execution *ctx) {
    poly_t *p = ctx->stack[--ctx->sp]; ctx->stack[ctx->sp] = NULL; return p;
}
static poly_t *stack_top(execution *ctx) { return ctx->stack[ctx->sp-1]; }
static void stack_free_all(execution *ctx) {
    while (ctx->sp) poly_free(stack_pop(ctx));
}
/* Original stack helpers exit the process on invalid transitions. Check
 * operands before dispatch, so resident failures are local and cleanup can
 * reclaim all still-owned polynomials. No valid dispatch is changed. */
static int stack_check(const execution *ctx, unsigned op, FILE *errors) {
    size_t need = 0, grows = 0;
    switch (op) {
        case OP_PUSH_INT: case OP_PUSH_SYMBOL: grows=1; break;
        case OP_DUP: need=1; grows=1; break;
        case OP_ADD: case OP_SUB: case OP_MUL: case OP_POW: need=2; break;
        case OP_NORMALIZE: case OP_ASSERT_ZERO: case OP_HALT: need=1; break;
        default: break;
    }
    if (ctx->sp < need) {
        fprintf(errors, "vanish-vm: %s\n", need==1 ? "empty stack" : "stack underflow");
        return 1;
    }
    if (grows && ctx->sp >= STACK_MAX) {
        fprintf(errors, "vanish-vm: stack overflow\n");
        return 1;
    }
    return 0;
}

/* Dispatch and trace generation are mechanically recovered from original
 * vanish-vm.c at build time, not independently implemented here. */
#include "dispatch.inc"

int vanish_resident_open(const char *path, vanish_resident **result, char *err, size_t len) {
    vanish_resident *r;
    if (!result || !path || !err || !len) return 1;
    *result=NULL;
    r=calloc(1,sizeof(*r));
    if(!r) { snprintf(err,len,"out of memory"); return 1; }
    if(vanish_image_load(path,&r->image,err,len)!=0) { free(r); return 1; }
    *result=r; return 0;
}
void vanish_resident_close(vanish_resident *r) {
    if(r) { vanish_image_free(&r->image); free(r); }
}
int vanish_resident_run(const vanish_resident *r, FILE *trace, FILE *errors) {
    execution ctx = {{NULL},0};
    int rc;
    if(!r || !trace || !errors) return 2;
    vanish_resident_reset_symbols();
    rc=run_original(&r->image,&ctx,trace,errors);
    stack_free_all(&ctx);
    vanish_resident_reset_symbols();
    if (ctx.sp || vanish_resident_symbol_count()) return 2;
    return rc;
}
static void hash_u64(sha256_ctx *h,uint64_t x) {
    unsigned char bytes[8];
    size_t i;
    for(i=0;i<8;i++) bytes[i]=(unsigned char)(x>>(8*i));
    sha256_update(h,bytes,sizeof bytes);
}
static void hash_bytes(sha256_ctx *h,const void *p,size_t n) {
    hash_u64(h,n); if(n)sha256_update(h,p,n);
}
void vanish_resident_digest(const vanish_resident *r,unsigned char digest[32]) {
    const vanish_image_t *img=&r->image;
    sha256_ctx h; size_t i;
    sha256_init(&h);
    hash_u64(&h,img->elf.nsections);
    for(i=0;i<img->elf.nsections;i++) {
        const elf_section_t *s=&img->elf.sections[i];
        hash_bytes(&h,s->name,s->name?strlen(s->name):0);
        hash_u64(&h,s->type); hash_u64(&h,s->flags);
        hash_bytes(&h,s->data,s->size);
    }
    hash_u64(&h,img->nsyms);
    for(i=0;i<img->nsyms;i++) hash_bytes(&h,img->syms[i],strlen(img->syms[i]));
    hash_u64(&h,img->ninstrs);
    for(i=0;i<img->ninstrs;i++) {
        hash_u64(&h,img->instrs[i].op); hash_u64(&h,(uint64_t)img->instrs[i].operand);
    }
    sha256_final(&h,digest);
}
size_t vanish_resident_instructions(const vanish_resident *r) {return r->image.ninstrs;}
