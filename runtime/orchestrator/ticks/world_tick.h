/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#ifndef PLUMB_WORLD_TICK_H
#define PLUMB_WORLD_TICK_H
#include <stddef.h>
#include <stdint.h>

/* A logical committed world tick, not a scheduler step or wall-clock time.
   Digests and byte lengths bind complete native snapshot objects supplied
   by the caller. The manifest is NOT a lease registry or a signature. */
#define WT_DOMAIN "PLUMBLINE-WORLD-TICK-1"
#define WT_COMPONENTS 3u
#define WT_MAX_IMAGE ((size_t)268435456u)
#define WT_MANIFEST_BYTES ((sizeof(WT_DOMAIN)-1u)+7u*8u+5u*32u+WT_COMPONENTS*40u)
enum wt_component { WT_LISP_IMAGE, WT_CONTROLLER_IMAGE, WT_LATTICE };
typedef struct { const uint8_t *bytes; size_t length; } wt_blob;
typedef struct {
    uint64_t tick, epoch, lease_serial, generation;
    uint64_t total_cells, live_cells, bindings;
    uint8_t previous[32], registry[32], deed[32], runtime[32], journal[32];
} wt_meta;

/* Canonical big-endian bytes: domain, seven u64s, five 32-byte digests,
   three pairs (u64 byte length, SHA-256 of all component bytes).
   All three components must be present. No native struct serialization. */
int wt_encode(const wt_meta *meta, const wt_blob blobs[WT_COMPONENTS],
              uint8_t manifest[WT_MANIFEST_BYTES]);
int wt_digest(const wt_meta *meta, const wt_blob blobs[WT_COMPONENTS],
              uint8_t digest[32]);
/* Expected digest MUST be supplied by independently authenticated storage. */
int wt_verify(const wt_meta *meta, const wt_blob blobs[WT_COMPONENTS],
              const uint8_t expected[32]);
/* Linear successor check against independently anchored parent and child.
   Not a replacement for ATS lease issuance, epoch restore or commit. */
int wt_successor(const wt_meta *parent, const wt_blob old[WT_COMPONENTS],
                 const uint8_t parent_anchor[32], const wt_meta *child,
                 const wt_blob next[WT_COMPONENTS], const uint8_t child_anchor[32]);
#endif
