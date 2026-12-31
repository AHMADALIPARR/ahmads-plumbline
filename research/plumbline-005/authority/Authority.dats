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
#include "transaction.h"
#include "wire_boundary.h"
%}

dataprop PERSISTENT_CONSERVATION (int,int,int,int) =
  | {n,l,c,k:nat | n == l+c+k} PersistentConserved(n,l,c,k) of ()

prfn issue_preserves {n,l,c,k:nat}
  (p: PERSISTENT_CONSERVATION(n,l,c,k)):
  PERSISTENT_CONSERVATION(n+1,l+1,c,k) =
  let prval PersistentConserved() = p in PersistentConserved() end

prfn commit_preserves {n,c,k:nat}{l:pos}
  (p: PERSISTENT_CONSERVATION(n,l,c,k)):
  PERSISTENT_CONSERVATION(n,l-1,c+1,k) =
  let prval PersistentConserved() = p in PersistentConserved() end

prfn cancel_preserves {n,c,k:nat}{l:pos}
  (p: PERSISTENT_CONSERVATION(n,l,c,k)):
  PERSISTENT_CONSERVATION(n,l-1,c,k+1) =
  let prval PersistentConserved() = p in PersistentConserved() end

prfn restore_preserves {n,l,c,k:nat}
  (p: PERSISTENT_CONSERVATION(n,l,c,k)):
  PERSISTENT_CONSERVATION(n,0,c,k+l) =
  let prval PersistentConserved() = p in PersistentConserved() end

dataview TXN_READY = TxnReady of ()

extern fun plumb_prepare
  (root: string, planner: string, registry: string, kind: string,
   id: string, ep: string, digest: string, aux: string,
   payload: string, candidate: string, reference: string): int = "mac#plumb_prepare"
extern fun plumb_count (i: int): int = "mac#plumb_count"
extern fun plumb_publish (): int = "mac#plumb_publish"
extern fun plumb_abort (): void = "mac#plumb_abort"
extern fun plumb_parse_id (s: string): int = "mac#plumb_parse_id"

fun check_counts (kind: string): bool = let
  val [n:int] n = g1ofg0(plumb_count(0))
  val [l:int] l = g1ofg0(plumb_count(1))
  val [c:int] c = g1ofg0(plumb_count(2))
  val [k:int] k = g1ofg0(plumb_count(3))
  val n1 = plumb_count(4)
  val l1 = plumb_count(5)
  val c1 = plumb_count(6)
  val k1 = plumb_count(7)
in
  if n >= 0 then if l >= 0 then if c >= 0 then if k >= 0 then
    if n = l+c+k then let
      prval p = PersistentConserved{n,l,c,k}()
    in
      if kind = "init" then
        n = 0 && n1 = 0 && l1 = 0 && c1 = 0 && k1 = 0
      else if kind = "issue" then let
        prval q = issue_preserves(p)
        prval PersistentConserved() = q
      in n1 = n+1 && l1 = l+1 && c1 = c && k1 = k end
      else if kind = "commit" then
        if l > 0 then let
          prval q = commit_preserves(p)
          prval PersistentConserved() = q
        in n1 = n && l1 = l-1 && c1 = c+1 && k1 = k end else false
      else if kind = "cancel" then
        if l > 0 then let
          prval q = cancel_preserves(p)
          prval PersistentConserved() = q
        in n1 = n && l1 = l-1 && c1 = c && k1 = k+1 end else false
      else if kind = "restore" then let
        prval q = restore_preserves(p)
        prval PersistentConserved() = q
      in n1 = n && l1 = 0 && c1 = c && k1 = k+l end
      else false
    end else false
  else false else false else false else false
end

fun publish (token: TXN_READY | kind: string): int = let
  prval TxnReady() = token
in
  if check_counts(kind) then plumb_publish()
  else let val () = plumb_abort() in 0 end
end

fun transact
  (planner: string, root: string, registry: string, kind: string,
   ids: string, eps: string, digest: string, aux: string,
   payload: string, candidate: string, reference: string): int =
  if kind = "issue" || kind = "commit" then let
    val d = g1ofg0(plumb_parse_id(ids))
    val e = g1ofg0(plumb_parse_id(eps))
  in
    if d > 0 then if e > 0 then let
      val verdict = verdict_from_wire(d,e,digest,candidate,reference)
    in
      case+ verdict of
      | ~None_vt() => 0
      | ~Some_vt(v) =>
          if plumb_prepare(root,planner,registry,kind,ids,eps,digest,aux,payload,candidate,reference) = 1 then let
            prval token = TxnReady()
            val @(w,c) = episode_begin(d,e)
            val (eq | w) = episode_commit(w,c,v)
            prval ConstitutionalEquilibrium(_,_,_,_) = eq
            val () = episode_close(w)
          in publish(token | kind) end else 0
    end else 0 else 0
  end else if kind = "cancel" then let
    val d = g1ofg0(plumb_parse_id(ids))
    val e = g1ofg0(plumb_parse_id(eps))
  in
    if d > 0 then if e > 0 then
      if plumb_prepare(root,planner,registry,kind,ids,eps,digest,aux,payload,candidate,reference) = 1 then let
        prval token = TxnReady()
        val @(w,c) = episode_begin(d,e)
        val w = episode_cancel(w,c)
        val () = episode_close(w)
      in publish(token | kind) end else 0
    else 0 else 0
  end else if kind = "init" || kind = "restore" then
    if plumb_prepare(root,planner,registry,kind,ids,eps,digest,aux,payload,candidate,reference) = 1 then
      publish(TxnReady() | kind)
    else 0
  else 0

implement main0 (argc,argv) =
  if argc != 12 then exit(2) else let
    val result = transact(argv[1],argv[2],argv[3],argv[4],argv[5],
                          argv[6],argv[7],argv[8],argv[9],argv[10],argv[11])
  in
    if result = 1 then println!("COMMITTED")
    else if result = 0 then let val () = println!("REJECT") in exit(1) end
    else let val () = println!("REPLAY_REQUIRED") in exit(3) end
  end
