(*
========================================================================
; SOVEREIGN LEVIATHAN NODE LICENSE
; License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
; SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
; Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
; ========================================================================
;
; This file is a covered work under the GNU Affero General Public License,
; version 3, together with the Sovereign Leviathan additional terms.
;
; Hark, though this node be but a spark,
; Its covenant endureth through the dark.
;
; Ignorantia juris non excusat.
; ========================================================================
*)

(* ats/linear_proofs.sats
 *
 * Static interface for the linear proofs.
 * All dataviewtypes are linear: they must be consumed exactly once.
 *)

#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

absvtype lin_stack (n: int) = ptr

fun lin_push {n:nat}
  (s: lin_stack(n), x: int): lin_stack(n + 1)

fun lin_pop {n:pos}
  (s: lin_stack(n)): @(int, lin_stack(n - 1))

fun lin_drop {n:nat}
  (s: lin_stack(n)): void

fun theorem_push_pop {n:nat}
  (s: lin_stack(n), x: int): @(int, lin_stack(n))

fun theorem_nil_length (): lin_stack(0)

absvtype lin_arena (cap: int) = ptr

fun arena_start {cap:nat} (cap: int(cap)): lin_arena(cap)

fun arena_alloc {cap:nat}
  (a: lin_arena(cap)): @(int, lin_arena(cap))

fun arena_free {cap:nat}
  (a: lin_arena(cap)): void

absvtype lin_goal (ready: bool) = ptr

fun goal_spawn (pid: int): lin_goal(false)

fun goal_wake {b:bool}
  (g: lin_goal(b)): lin_goal(true)

fun goal_run (g: lin_goal(true)): void

fun linear_pipeline {n:nat}
  (s: lin_stack(n), x: int): void

(* Constitutional states: pending=0, committed=1, cancelled=2. *)
dataprop DATUM_INVARIANCE (int, int) =
  | {d:int} DatumInvariant (d,d) of ()

absprop EPISTEMIC_ADMISSION (bool,bool)

dataprop LINEAR_AUTHORITY_CONSERVATION (int,int) =
  | {r,u:nat | r+u == 1} AuthorityConserved (r,u) of ()

dataprop EPOCH_ISOLATION (int,int) =
  | {e:int} EpochIsolated (e,e) of ()

dataprop SEMANTIC_SYMMETRY (int,int) =
  | SwapLeft (0,1) of ()
  | SwapRight (1,0) of ()

dataprop STRICT_RECOVERY_DESCENT (int,int) =
  | {n:pos}{m:nat | m < n} RecoveryDescends (n,m) of ()

dataprop FITNESS_ADMISSIBILITY (bool,bool) =
  | FitnessAdmissible (true,true) of EPISTEMIC_ADMISSION (true,true)

dataprop CONSTITUTIONAL_EQUILIBRIUM (int,int) =
  | {d,e:nat} ConstitutionalEquilibrium (d,e) of
      (DATUM_INVARIANCE(d,d), EPOCH_ISOLATION(e,e),
       LINEAR_AUTHORITY_CONSERVATION(0,1), FITNESS_ADMISSIBILITY(true,true))

prfun datum_invariant {d:int} (): DATUM_INVARIANCE(d,d)
prfun authority_conservation {r,u:nat | r+u == 1} ():
  LINEAR_AUTHORITY_CONSERVATION(r,u)
prfun epoch_isolation {e:int} (): EPOCH_ISOLATION(e,e)
prfun semantic_symmetry {i,j:int} (p: SEMANTIC_SYMMETRY(i,j)):
  SEMANTIC_SYMMETRY(j,i)
prfun strict_recovery_descent {n:pos}{m:nat | m < n} ():
  STRICT_RECOVERY_DESCENT(n,m)
prfun fitness_admissibility (p: EPISTEMIC_ADMISSION(true,true)):
  FITNESS_ADMISSIBILITY(true,true)

absvtype constitutional_world (d:int,e:int,phase:int) = ptr
absvtype capability (d:int,e:int) = ptr
absvtype recovery (remaining:int) = ptr
abst@ype checked_verdict (d:int,e:int) = int

fun episode_begin {d,e:nat} (d: int(d), e: int(e)):
  @(constitutional_world(d,e,0), capability(d,e))

fun verdict_from_wire {d,e:pos}
  (d: int(d), e: int(e), digest: string, candidate: string, reference: string):
  Option_vt(checked_verdict(d,e))

fun verdict_knowledge {d,e:nat} (v: checked_verdict(d,e)):
  (EPISTEMIC_ADMISSION(true,true) | bool(true))

fun episode_commit {d,e:nat}
  (w: constitutional_world(d,e,0), c: capability(d,e),
   v: checked_verdict(d,e)):
  (CONSTITUTIONAL_EQUILIBRIUM(d,e) | constitutional_world(d,e,1))

fun episode_cancel {d,e:nat}
  (w: constitutional_world(d,e,0), c: capability(d,e)):
  constitutional_world(d,e,2)

fun episode_close {d,e:nat}{p:int | p == 1 || p == 2}
  (w: constitutional_world(d,e,p)): void

fun episode_next {d,e:nat | e < 2147483647}{p:int | p == 1 || p == 2}
  (w: constitutional_world(d,e,p)):
  @(constitutional_world(d,e+1,0), capability(d,e+1))

fun recovery_start {n:nat} (n: int(n)): recovery(n)
fun recovery_step {n:pos}{m:nat | m < n} (r: recovery(n), m: int(m)):
  (STRICT_RECOVERY_DESCENT(n,m) | recovery(m))
fun recovery_finish (r: recovery(0)): void
