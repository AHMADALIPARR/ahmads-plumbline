/* SPDX-License-Identifier: AGPL-3.0-or-later */
#ifndef VANISH_RESIDENT_H
#define VANISH_RESIDENT_H
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
typedef struct vanish_resident vanish_resident;
/* Serial, nonreentrant API; handles are opaque, read-only to clients.
 * For bounded, qualified polynomial images only. An image is not authority. */
int vanish_resident_open(const char *, vanish_resident **, char *, size_t);
void vanish_resident_close(vanish_resident *);
int vanish_resident_run(const vanish_resident *, FILE *, FILE *);
void vanish_resident_digest(const vanish_resident *, unsigned char [32]);
size_t vanish_resident_instructions(const vanish_resident *);
#endif
