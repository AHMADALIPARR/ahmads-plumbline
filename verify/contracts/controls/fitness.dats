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

fun fitness_bypass {d,e:nat}
  (w: constitutional_world(d,e,0), c: capability(d,e), reward: int): void =
  if reward > 100 then let
    val (p | a) = episode_commit(w,c,reward)
  in episode_close(a) end
  else episode_close(episode_cancel(w,c))
