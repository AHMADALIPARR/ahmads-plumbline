/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#ifndef SO_COOLING_H
#define SO_COOLING_H
#include <stdint.h>
#include <stddef.h>
#define SO_COOLING_LIMIT 10000u
#define SO_DECISION_UNKNOWN UINT32_MAX
typedef struct {uint32_t frustration,margin,temperature_lo,temperature_hi,decision_entropy_upper;uint8_t admitted;} so_cooling;
int so_cooling_certify(uint32_t frustration,uint32_t margin_micro,so_cooling *out);
int so_frustration_count(const uint8_t *bits,size_t n,const uint16_t (*edges)[2],size_t count,uint32_t *frustration);
#endif
