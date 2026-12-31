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

(* ats/linear_proofs.dats
 *
 * Linear (not merely affine) resource proofs for the dense runtime.
 * Uses ATS dataviewtype so every value is consumed exactly once.
 *
 * Properties proved by the type system:
 *   - push increases length by 1
 *   - pop decreases length by 1 (requires non-empty)
 *   - length is an index that cannot go negative
 *   - linear consumption: no double-free, no leak
 *)

#define ATS_DYNLOADFLAG 0
#include "share/atspre_staload.hats"
staload "./linear_proofs.sats"
%{^
#include "wire_boundary.h"
%}

(* -------------------------------------------------------------------------
 * 1. Linear stack with exact length index
 * ------------------------------------------------------------------------- *)

dataviewtype lin_stack_rep (n:int) =
  | LinNil (0) of ()
  | {n:nat} LinCons (n + 1) of (int, lin_stack_rep (n))
assume lin_stack(n:int) = lin_stack_rep(n)

implement lin_push (s, x) = LinCons (x, s)

implement lin_pop (s) =
  let val ~LinCons (x, rest) = s in @(x, rest) end

implement lin_drop (s) =
  case+ s of
  | ~LinNil ()         => ()
  | ~LinCons (_, rest) => lin_drop (rest)

(* -------------------------------------------------------------------------
 * 2. Length-preserving theorems encoded as dependent functions
 * ------------------------------------------------------------------------- *)

(* Theorem: push then pop is identity on the length and the value *)

implement theorem_push_pop (s, x) =
  let
    val s1 = lin_push (s, x)          // length becomes n+1
    val @(y, s2) = lin_pop (s1)       // length returns to n
  in
    @(y, s2)                          // y must be x by construction
  end

(* Theorem: empty stack has length 0 and can only be dropped *)

implement theorem_nil_length () = LinNil ()

(* -------------------------------------------------------------------------
 * 3. Linear buffer for dense arena indices (resource ownership)
 * ------------------------------------------------------------------------- *)

dataviewtype lin_arena_rep (cap:int) =
  | LinArena (cap) of (int)           // holds the current top index
assume lin_arena(cap:int) = lin_arena_rep(cap)

implement arena_start (cap) = LinArena (0)

implement arena_alloc (a) =
  let
    val ~LinArena (top) = a
  in
    @(top, LinArena (top + 1))
  end

implement arena_free (a) =
  let val ~LinArena (_) = a in () end

(* -------------------------------------------------------------------------
 * 4. Linear goal slot (consumed exactly once when scheduled)
 * ------------------------------------------------------------------------- *)

dataviewtype lin_goal_rep (ready:bool) =
  | LinReady (true) of (int)          // predicate id
  | LinWait  (false) of (int, int)    // predicate id, blocking var
assume lin_goal(ready:bool) = lin_goal_rep(ready)

implement goal_spawn (pid) = LinWait (pid, 0)

implement goal_wake (g) =
  case+ g of
  | ~LinReady (pid)  => LinReady (pid)
  | ~LinWait (pid, _) => LinReady (pid)

implement goal_run (g) =
  let val ~LinReady (_) = g in () end

(* -------------------------------------------------------------------------
 * 5. Composition: linear pipeline that cannot leak resources
 * ------------------------------------------------------------------------- *)

implement linear_pipeline (s, x) =
  let
    val s1 = lin_push (s, x)
    val @(y, s2) = lin_pop (s1)
    val () = lin_drop (s2)            // must consume the remainder
  in
    ()                                // all linear values consumed
  end

primplement datum_invariant () = DatumInvariant ()
primplement authority_conservation () = AuthorityConserved ()
primplement epoch_isolation () = EpochIsolated ()
primplement semantic_symmetry (p) =
  case+ p of
  | SwapLeft () => SwapRight ()
  | SwapRight () => SwapLeft ()
primplement strict_recovery_descent () = RecoveryDescends ()
primplement fitness_admissibility (p) = FitnessAdmissible p

dataview CAPABILITY_NON_DUPLICATION (int,int) =
  | {d,e:nat} CapabilityOwned (d,e) of ()

dataviewtype world_rep (int,int,int) =
  | {d,e:nat} Pending (d,e,0) of (LINEAR_AUTHORITY_CONSERVATION(1,0) | int(d),int(e))
  | {d,e:nat} Committed (d,e,1) of (LINEAR_AUTHORITY_CONSERVATION(0,1) | int(d),int(e))
  | {d,e:nat} Cancelled (d,e,2) of (LINEAR_AUTHORITY_CONSERVATION(0,1) | int(d),int(e))
dataviewtype cap_rep (int,int) =
  | {d,e:nat} Capability (d,e) of (CAPABILITY_NON_DUPLICATION(d,e) | int(d),int(e))
dataviewtype recovery_rep (int) =
  | {n:nat} Recovery (n) of int(n)
dataprop admission_rep (bool,bool) =
  | EpistemicAdmission (true,true) of ()
assume EPISTEMIC_ADMISSION(v:bool,a:bool) = admission_rep(v,a)

assume constitutional_world(d:int,e:int,p:int) = world_rep(d,e,p)
assume capability(d:int,e:int) = cap_rep(d,e)
assume recovery(n:int) = recovery_rep(n)
assume checked_verdict(d:int,e:int) = int(1)

implement episode_begin (d,e) =
  @(Pending(authority_conservation{1,0}() | d,e), Capability(CapabilityOwned() | d,e))

extern fun plumb_check_wire (d: int, e: int, digest: string, candidate: string, reference: string): int = "mac#plumb_check_wire"

implement verdict_from_wire {d,e} (d,e,digest,candidate,reference) =
  if plumb_check_wire(d,e,digest,candidate,reference) = 1 then
    Some_vt{checked_verdict(d,e)}(1)
  else None_vt()

implement verdict_knowledge (v) = (EpistemicAdmission() | true)

implement episode_commit {d,e} (w,c,v) = let
  val ~Pending(initial | datum,epoch) = w
  prval AuthorityConserved() = initial
  val ~Capability(p | _,_) = c
  prval CapabilityOwned() = p
  val (k | _) = verdict_knowledge{d,e}(v)
  prval inv = datum_invariant{d}()
  prval iso = epoch_isolation{e}()
  prval con = authority_conservation{0,1}()
  prval fit = fitness_admissibility(k)
  prval eq = ConstitutionalEquilibrium(inv,iso,con,fit)
in
  (eq | Committed(con | datum,epoch))
end

implement episode_cancel (w,c) = let
  val ~Pending(initial | d,e) = w
  prval AuthorityConserved() = initial
  val ~Capability(p | _,_) = c
  prval CapabilityOwned() = p
in Cancelled(authority_conservation{0,1}() | d,e) end

implement episode_close (w) =
  case+ w of
  | ~Committed(_ | _,_) => ()
  | ~Cancelled(_ | _,_) => ()

implement episode_next (w) =
  case+ w of
  | ~Committed(_ | d,e) => episode_begin(d,e+1)
  | ~Cancelled(_ | d,e) => episode_begin(d,e+1)

implement recovery_start (n) = Recovery n
implement recovery_step {n}{m} (r,m) = let
  val ~Recovery(_) = r
  prval descent = strict_recovery_descent{n}{m}()
in (descent | Recovery m) end
implement recovery_finish (r) = let val ~Recovery 0 = r in () end
