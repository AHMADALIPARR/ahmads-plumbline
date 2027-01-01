/* SPDX-License-Identifier: AGPL-3.0-or-later */
/* Test original polynomial operations directly; no replacement evaluator. */
#include "poly.h"
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#define CHECK(x) do { if (!(x)) return 2; } while (0)
int main(int argc, char **argv) {
  if (argc == 2) {
    /* Deliberately outside the stated small-integer domain, one per process.
       Compile the original kernel with nonrecovering UB sanitizer. */
    poly_t *a = NULL, *b = NULL, *r = NULL;
    if (!strcmp(argv[1], "overflow-add")) {
      a=poly_const(INT64_MAX); b=poly_const(1); r=poly_add(a,b);
    } else if (!strcmp(argv[1], "overflow-mul")) {
      a=poly_const(INT64_MAX); b=poly_const(2); r=poly_mul(a,b);
    } else if (!strcmp(argv[1], "overflow-neg")) {
      a=poly_const(INT64_MIN); r=poly_neg(a);
    } else return 2;
    poly_free(a); poly_free(b); poly_free(r);
    return 0; /* sanitizer must prevent reaching this in these fixtures */
  }
  CHECK(argc == 1);
  poly_t *x=poly_var("x"), *one=poly_const(1);
  CHECK(x&&one);
  poly_t *x2=poly_pow(x,2), *x4=poly_pow(x,4);
  poly_t *g=poly_sub(x2,one), *q=poly_add(x2,one), *f=poly_sub(x4,one);
  poly_t *good=poly_mul(g,q), *bad=poly_mul(g,g);
  poly_t *goodResidual=poly_sub(f,good), *badResidual=poly_sub(f,bad);
  CHECK(x2&&x4&&g&&q&&f&&good&&bad&&goodResidual&&badResidual);
  CHECK(poly_equal(f,good)&&poly_is_zero(goodResidual));
  CHECK(!poly_equal(f,bad)&&!poly_is_zero(badResidual));
  puts("QUARTIC_COFACTOR_IDENTITY\t1");
  puts("WRONG_COFACTOR_REJECTED\t1");
  CHECK(!poly_is_zero(f));
  puts("UNCONSTRAINED_NONZERO\t1");
  poly_free(x); poly_free(one); poly_free(x2); poly_free(x4);
  poly_free(g); poly_free(q); poly_free(f); poly_free(good); poly_free(bad);
  poly_free(goodResidual); poly_free(badResidual);
  return 0;
}
