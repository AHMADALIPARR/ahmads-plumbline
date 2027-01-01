# SPDX-License-Identifier: AGPL-3.0-or-later
# Input is the exact qualified VASM-002 resident.c; instrument only stack
# bookkeeping and its existing execute boundary. Dispatch is untouched.
{
 if($0=="typedef struct { poly_t *stack[STACK_MAX]; size_t sp; } execution;"){
  print "typedef struct { poly_t *stack[STACK_MAX]; size_t sp, highwater, cleanup_depth, cleanup_seen; } execution;";a++;next
 }
 if($0=="static void stack_push(execution *ctx, poly_t *p) { ctx->stack[ctx->sp++] = p; }"){
  print "static void stack_push(execution *ctx, poly_t *p) { ctx->stack[ctx->sp++] = p; if(ctx->sp>ctx->highwater)ctx->highwater=ctx->sp; }";b++;next
 }
 if($0=="static void stack_free_all(execution *ctx) {"){
  print;print "    if(!ctx->cleanup_seen){ctx->cleanup_depth=ctx->sp;ctx->cleanup_seen=1;}";c++;next
 }
 if($0=="int vanish_resident_run(const vanish_resident *r, FILE *trace, FILE *errors) {"){
  print "int vanish_resident_run_observed(const vanish_resident *r, FILE *trace, FILE *errors, size_t *highwater, size_t *depth) {";d++;next
 }
 if($0=="    execution ctx = {{NULL},0};"){
  print "    execution ctx = {{NULL},0,0,0,0};";e++;next
 }
 if($0=="    if (ctx.sp || vanish_resident_symbol_count()) return 2;"){
  print;print "    *highwater=ctx.highwater; *depth=ctx.cleanup_depth;";f++;next
 }
 print
}
END{if(a!=1||b!=1||c!=1||d!=1||e!=1||f!=1)exit 1}
