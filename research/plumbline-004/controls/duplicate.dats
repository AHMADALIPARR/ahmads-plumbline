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

fun duplicate {d,e:nat}
  (w1: constitutional_world(d,e,0), w2: constitutional_world(d,e,0),
   c: capability(d,e), v: checked_verdict(d,e)): void = let
  val (p | a) = episode_commit(w1,c,v)
  val () = episode_close(a)
  val (q | b) = episode_commit(w2,c,v)
in episode_close(b) end
