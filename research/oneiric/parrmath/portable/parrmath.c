/* SPDX-License-Identifier: AGPL-3.0-only
 * Public portable interface to source-locked original static arithmetic.
 * core.inc is generated verbatim by extract.sh; no second active kernel.
 */
#include "parrmath.h"
#include "core.inc"

int parr_gf_mul(uint32_t a, uint32_t b, uint8_t *out) {
    if (!out || a > 255u || b > 255u) return PARR_EINVAL;
    *out = gf_mul((uint8_t)a,(uint8_t)b);
    return PARR_OK;
}
int parr_gf_inv(uint32_t a, uint8_t *out) {
    if (!out || a > 255u) return PARR_EINVAL;
    *out = gf_inv((uint8_t)a);
    return PARR_OK;
}
int parr_aes_sbox(uint32_t a, uint8_t *out) {
    if (!out || a > 255u) return PARR_EINVAL;
    *out = affine(gf_inv((uint8_t)a));
    return PARR_OK;
}
int parr_aes_inv_sbox(uint32_t a, uint8_t *out) {
    if (!out || a > 255u) return PARR_EINVAL;
    *out = gf_inv(inv_affine((uint8_t)a));
    return PARR_OK;
}
