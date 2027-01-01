/* SPDX-License-Identifier: AGPL-3.0-only
 * Test-only independent polynomial reduction and exhaustive core checks.
 * core.inc is mechanically extracted from the unchanged upstream C source.
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include "core.inc"

static uint8_t polynomial_reference(unsigned a, unsigned b) {
    unsigned p = 0;
    for (unsigned i = 0; i < 8; ++i)
        if ((a >> i) & 1u) p ^= b << i;
    for (int i = 14; i >= 8; --i)
        if ((p >> i) & 1u) p ^= 0x11bu << (i - 8);
    return (uint8_t)p;
}
static uint8_t brute_inverse(unsigned a) {
    if (!a) return 0;
    for (unsigned b = 1; b < 256; ++b)
        if (polynomial_reference(a,b) == 1) return (uint8_t)b;
    abort();
}
static unsigned rotate8(unsigned a, unsigned n) {
    return ((a << n) | (a >> (8u-n))) & 255u;
}
static unsigned reference_box(unsigned a) {
    unsigned x = brute_inverse(a);
    return x ^ rotate8(x,1) ^ rotate8(x,2) ^ rotate8(x,3) ^ rotate8(x,4) ^ 0x63u;
}
int main(void) {
    unsigned count = 0, seen[256] = {0};
    for (unsigned a = 0; a < 256; ++a)
        for (unsigned b = 0; b < 256; ++b) {
            if (gf_mul((uint8_t)a,(uint8_t)b) != polynomial_reference(a,b)) return 1;
            ++count;
        }
    if (count != 65536) return 2;
    printf("GF256_MULTIPLICATION\t%u\n",count);
    for (unsigned a = 0; a < 256; ++a) {
        uint8_t b = affine(gf_inv((uint8_t)a));
        if (gf_inv((uint8_t)a) != brute_inverse(a) || b != reference_box(a) ||
            gf_inv(inv_affine(b)) != a || affine(gf_inv(gf_inv(inv_affine((uint8_t)a)))) != a)
            return 3;
        if (seen[b]++) return 4;
    }
    if (gf_mul(0x57,0x83) != 0xc1 || affine(gf_inv(0)) != 0x63 ||
        affine(gf_inv(1)) != 0x7c || affine(gf_inv(0x53)) != 0xed ||
        affine(gf_inv(0xff)) != 0x16) return 5;
    puts("FIELD_INVERSE\t256\nSBOX_REFERENCE\t256\nSBOX_ROUNDTRIP\t256\nSBOX_PERMUTATION\t256\nKNOWN_VECTORS\t5");
    return 0;
}
