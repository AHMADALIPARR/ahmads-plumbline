/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#ifndef SO_SHA256_H
#define SO_SHA256_H
#include <stddef.h>
#include <stdint.h>
void so_sha256(const uint8_t *data, size_t length, uint8_t digest[32]);
#endif
