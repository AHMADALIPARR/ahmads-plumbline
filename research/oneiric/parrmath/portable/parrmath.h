/* SPDX-License-Identifier: AGPL-3.0-only */
#ifndef PARRMATH_H
#define PARRMATH_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

/* All arguments must be bytes. On invalid argument or NULL result, the
 * functions return PARR_EINVAL and do not write the result. The original
 * GF inversion convention maps 0 to 0; no mathematical inverse of zero
 * is asserted. No caller memory is retained. */
enum { PARR_OK = 0, PARR_EINVAL = 1 };
int parr_gf_mul(uint32_t a, uint32_t b, uint8_t *out);
int parr_gf_inv(uint32_t a, uint8_t *out);
int parr_aes_sbox(uint32_t a, uint8_t *out);
int parr_aes_inv_sbox(uint32_t a, uint8_t *out);
#ifdef __cplusplus
}
#endif
#endif
