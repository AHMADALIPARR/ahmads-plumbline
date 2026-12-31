/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#ifndef SO_DEED_H
#define SO_DEED_H
#include <stddef.h>
#include <stdint.h>
#define DEED_SCALE UINT32_C(1000000)
#define DEED_NAME 64u
#define DEED_ACTIONS 32u
#define DEED_SPEC_BYTES 8192u
typedef struct {
    uint32_t count;
    char names[DEED_ACTIONS][DEED_NAME];
} deed_actions;
typedef struct {
    uint32_t minimum, maximum, issuer_minimum;
    deed_actions blocked;
} deed_policy;
typedef struct {
    char agent[DEED_NAME];
    uint32_t trust;
    uint64_t expires;
    char status[DEED_NAME], escalation[DEED_NAME];
    deed_actions allowed, restricted;
    char seal[65];
} deed;
enum deed_result {DEED_DENIED=0,DEED_PERMITTED=1};
/* Parse data, never evaluate Lisp code. The caller pins the policy bytes. */
int deed_load(deed_policy *out,const char *source,size_t length,
              const uint8_t trusted_policy_sha256[32]);
/* Domain-separated, length-prefixed fields in the order specified by the DSL. */
int deed_digest(const deed *d,uint8_t out[32]);
/* The current deed digest must come from an independently trusted registry.
   Hashing a submitted deed is not authentication or proof of authority. */
int deed_valid(const deed_policy *p,const deed *d,uint64_t now,
               const uint8_t trusted_deed_sha256[32]);
int deed_issuer(const deed_policy *p,const deed *d,uint64_t now,
                const uint8_t trusted_deed_sha256[32]);
enum deed_result deed_authorize(const deed_policy *p,const deed *d,uint64_t now,
                                const uint8_t trusted_deed_sha256[32],
                                const char *action);
enum deed_result deed_admit(const char *source,size_t length,const uint8_t policy_anchor[32],
                            const deed *d,uint64_t now,const uint8_t deed_anchor[32],const char *action);
#endif
