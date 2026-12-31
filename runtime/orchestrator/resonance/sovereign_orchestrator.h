/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#ifndef SOVEREIGN_ORCHESTRATOR_H
#define SOVEREIGN_ORCHESTRATOR_H
#include <stddef.h>
#include <stdint.h>
#include "generation/cooling.h"
#define SO_MAX_AGENTS 32u
#define SO_MAX_TASKS 256u
#define SO_MAX_ITERATIONS 10000u
#define SO_ARENA_SIZE 16777216u
#define SO_LOG_MAX 65536u
#define SO_SCALE INT64_C(1000000)
#define SO_ENTROPY_MAX 200000u
#define SO_NONE UINT16_MAX
enum so_cap {SO_COMPUTE=1,SO_REASON=2,SO_MEMORY=4,SO_VERIFY=8,SO_PERSIST=16,SO_ROUTE=32,SO_AUDIT=64};
enum so_state {SO_IDLE,SO_READY,SO_EXECUTING,SO_COMPLETE,SO_WAITING,SO_FAILED,SO_SUSPENDED,SO_STATES};
enum so_priority {SO_CRITICAL,SO_HIGH,SO_NORMAL,SO_LOW};
enum so_operation {SO_ADD,SO_EXPECT_EQ,SO_NORM,SO_STORE,SO_TABLE_BLOCK};
enum so_task_state {SO_PENDING,SO_ASSIGNED,SO_DONE,SO_TASK_FAILED,SO_TASK_WAITING};
enum so_status {SO_OK,SO_FINISHED,SO_BLOCKED_ENTROPY,SO_BLOCKED_CAPABILITY,SO_BLOCKED_RESOURCE,SO_FAILED_TASKS,SO_BLOCKED_DECISION,SO_BLOCKED_REFERENCE,SO_LIMIT,SO_INVALID,SO_BLOCKED_AUTHORITY};
typedef struct {
    uint32_t caps; uint8_t priority, resonance_class, op;
    int64_t x,y; uint16_t payload_len; uint8_t payload[512];
} so_task_spec;
typedef struct {
    uint32_t caps; uint8_t state,resonance_class,failures;
    uint16_t task,completed;
} so_agent;
typedef struct {
    so_task_spec spec; uint8_t state; int64_t result;
    size_t offset;
} so_task;
typedef struct {
    uint64_t sequence; uint32_t tick,agent,task,event;
    uint8_t prev_hash[32],payload[96],curr_hash[32],signature[64];
} so_record;
typedef struct {uint32_t count; uint8_t head[32],public_key[32];} so_anchor;
typedef struct so_engine so_engine;
/* Single in-memory instance. Seed is caller-provided, never generated internally. */
so_engine *so_init(const uint8_t seed[32]);
void so_shutdown(so_engine *e);
enum so_status so_add_agent(so_engine *e,uint32_t caps,uint8_t resonance_class);
enum so_status so_submit(so_engine *e,const so_task_spec *spec);
enum so_status so_tick(so_engine *e);
enum so_status so_run(so_engine *e);
uint32_t so_ticks(const so_engine *e);
uint32_t so_entropy_bound(const so_engine *e);
uint32_t so_agent_count(const so_engine *e);
uint32_t so_task_count(const so_engine *e);
size_t so_memory_used(const so_engine *e);
const so_agent *so_get_agent(const so_engine *e,unsigned i);
const so_task *so_get_task(const so_engine *e,unsigned i);
const so_record *so_log(const so_engine *e,uint32_t *count);
so_anchor so_get_anchor(const so_engine *e);
int so_verify_log(const so_record *log,uint32_t count,const so_anchor *trusted);
int so_entropy_admit(const uint32_t counts[SO_STATES],uint32_t *upper);
int so_arena_reserve(size_t used,size_t bytes,size_t *next);
int so_checked_add(int64_t a,int64_t b,int64_t *out);
int so_fixed_from_int(int64_t x,int64_t *out);
int so_fixed_mul(int64_t a,int64_t b,int64_t *out);
int so_fixed_div(int64_t a,int64_t b,int64_t *out);
/* Exact comparison of (a phi + b) pairs; bounded argument contract. */
int so_resonance_cmp(int64_t a,int64_t b,int64_t c,int64_t d,int *order);
#define SO_CA_MAX_CELLS 8192u
enum so_ca_mode {SO_CA_RING,SO_CA_LIFE_DEAD};
/* Rule tables and reference generation produced by the existing mathematical backend. */
enum so_status so_ca_generation(so_engine *e,enum so_ca_mode mode,uint32_t width,uint32_t height,
    const uint8_t *table,size_t table_len,const uint8_t *snapshot,const uint8_t *reference,
    uint32_t frustration,uint32_t margin_micro,uint8_t *next,so_cooling *certificate);
uint32_t so_generation_count(const so_engine *e);
enum so_status so_shadow_receipt(so_engine *e,const uint8_t *receipt,size_t length,const uint8_t expected_digest[32]);
#endif
