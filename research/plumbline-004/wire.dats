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

%{^
#include "wire_boundary.h"
%}
extern fun plumb_parse_id (s: string): int = "mac#plumb_parse_id"

implement main0 (argc,argv) =
  if argc != 6 then exit(2) else let
    val d = g1ofg0(plumb_parse_id(argv[1]))
    val e = g1ofg0(plumb_parse_id(argv[2]))
  in
    if d > 0 then if e > 0 then let
      val @(w,c) = episode_begin(d,e)
      val verdict = verdict_from_wire(d,e,argv[3],argv[4],argv[5])
    in
      case+ verdict of
      | ~Some_vt(v) => let
          val (p | _) = verdict_knowledge(v)
          prval f = fitness_admissibility(p)
          val (q | _) = verdict_knowledge(v)
          prval g = fitness_admissibility(q)
          val (eq | w) = episode_commit(w,c,v)
          prval ConstitutionalEquilibrium(di,ei,ac,fa) = eq
          prval DatumInvariant() = di
          prval EpochIsolated() = ei
          prval AuthorityConserved() = ac
          val () = episode_close(w)
        in println!("ACCEPT") end
      | ~None_vt() => let
          val w = episode_cancel(w,c)
          val () = episode_close(w)
        in println!("REJECT") end
    end else exit(2) else exit(2)
  end
