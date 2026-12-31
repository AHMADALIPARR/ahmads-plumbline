/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#ifndef SO_NARRAY_H
#define SO_NARRAY_H
#include "sovereign_orchestrator.h"
typedef struct {int64_t cell[SO_MAX_AGENTS][SO_MAX_TASKS];} so_narray;
/* All values are scaled integers; writes are transactional on overflow. */
int so_n_product(const so_narray *a,const so_narray *b,so_narray *out);
int so_n_difference(const so_narray *a,const so_narray *b,so_narray *out);
int so_n_transform(const so_narray *a,int64_t scale,int64_t bias,so_narray *out);
int so_n_composition(const so_narray *a,const so_narray *b,so_narray *out);
int so_n_partition(const so_narray *a,const uint8_t owner[SO_MAX_TASKS],so_narray regions[4]);
int so_n_closure(const so_narray regions[4],so_narray *out);
int so_n_invariant(const so_narray *a,int64_t *total);
int so_assignment_matrix(const so_engine *e,so_narray *out);
#endif
