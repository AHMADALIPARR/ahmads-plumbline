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

#include "share/atspre_staload.hats"
staload "linear_proofs.sats"
#include "affine_stack.dats"

implement main0 () = let
  val s = theorem_nil_length()
  val s = lin_push(s, 17)
  val @(x,s) = theorem_push_pop(s, 29)
  val () = assertloc(x = 29)
  val @(y,s) = lin_pop(s)
  val () = assertloc(y = 17)
  val () = lin_drop(s)
  val () = linear_pipeline(theorem_nil_length(),42)
  val a = arena_start(2)
  val @(i,a) = arena_alloc(a)
  val @(j,a) = arena_alloc(a)
  val () = assertloc(i = 0 && j = 1)
  val () = arena_free(a)
  val g = goal_spawn(9)
  val g = goal_wake(g)
  val g = goal_wake(g)
  val () = goal_run(g)
  val t = aff_push(AffNil(),7)
  val @(z,t) = aff_pop(t)
  val () = assertloc(z = 7)
  val () = aff_drop(t)
  prval swap = semantic_symmetry(SwapLeft())
  prval SwapRight() = swap
  prval back = semantic_symmetry(SwapRight())
  prval SwapLeft() = back
  val r = recovery_start(3)
  val (p1 | r) = recovery_step(r,2)
  prval RecoveryDescends() = p1
  val (p2 | r) = recovery_step(r,0)
  prval RecoveryDescends() = p2
  val () = recovery_finish(r)
  val r = recovery_start(2)
  val (p3 | r) = recovery_step(r,1)
  prval RecoveryDescends() = p3
  val (p4 | r) = recovery_step(r,0)
  prval RecoveryDescends() = p4
  val () = recovery_finish(r)
  val @(w,c) = episode_begin(42,1)
  val w = episode_cancel(w,c)
  val @(w,c) = episode_next(w)
  val w = episode_cancel(w,c)
  val () = episode_close(w)
in
  println!("LEGACY_STACK=PASS; AFFINE_STACK=PASS; ARENA_TWO_ALLOC=PASS; GOAL=PASS; SYMMETRY=PASS; DESCENT=PASS; EPOCH_ADVANCE=PASS")
end
