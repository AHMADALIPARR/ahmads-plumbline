/* SPDX-License-Identifier: AGPL-3.0-only
 * API parity only; original extracted routines were already compared with
 * independent polynomial reference, known vectors and UBSan.
 */
#include "parrmath.h"
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "core.inc"

static void require(int ok) { if (!ok) abort(); }
int main(int argc, char **argv) {
    uint8_t z = 0, v = 0;
    if (argc == 2 && strcmp(argv[1], "bench") == 0) {
        uint32_t checksum = 0;
        for (unsigned rep=0;rep<64;++rep)
            for (unsigned a=0;a<256;++a)
                for (unsigned b=0;b<256;++b) {
                    require(parr_gf_mul(a,b,&z)==PARR_OK);
                    checksum += z;
                }
        printf("MULTIPLICATIONS\t4194304\nCHECKSUM\t%u\n",checksum);
        return 0;
    }
    if (argc != 1) return 2;
    for (unsigned a=0;a<256;++a) {
        for (unsigned b=0;b<256;++b) {
            require(parr_gf_mul(a,b,&z)==PARR_OK && z==gf_mul((uint8_t)a,(uint8_t)b));
            printf("M\t%u\t%u\t%u\n",a,b,z);
        }
        require(parr_gf_inv(a,&z)==PARR_OK && z==gf_inv((uint8_t)a));
        printf("I\t%u\t%u\n",a,z);
        require(parr_aes_sbox(a,&z)==PARR_OK && z==affine(gf_inv((uint8_t)a)));
        require(parr_aes_inv_sbox(z,&v)==PARR_OK && v==a);
        printf("S\t%u\t%u\t%u\n",a,z,v);
        require(parr_aes_inv_sbox(a,&z)==PARR_OK && z==gf_inv(inv_affine((uint8_t)a)));
        require(parr_aes_sbox(z,&v)==PARR_OK && v==a);
        printf("R\t%u\t%u\t%u\n",a,z,v);
    }
    z=0xa5;
    require(parr_gf_mul(256,0,&z)==PARR_EINVAL && z==0xa5);
    require(parr_gf_mul(0,UINT32_MAX,&z)==PARR_EINVAL && z==0xa5);
    require(parr_gf_mul(0,0,NULL)==PARR_EINVAL);
    require(parr_gf_inv(256,&z)==PARR_EINVAL && z==0xa5);
    require(parr_gf_inv(0,NULL)==PARR_EINVAL);
    require(parr_aes_sbox(UINT32_MAX,&z)==PARR_EINVAL && z==0xa5);
    require(parr_aes_sbox(0,NULL)==PARR_EINVAL);
    require(parr_aes_inv_sbox(256,&z)==PARR_EINVAL && z==0xa5);
    require(parr_aes_inv_sbox(0,NULL)==PARR_EINVAL);
    puts("INVALID_ARGUMENT_CONTROLS\t9/9");
    return 0;
}
