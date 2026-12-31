-- | Liquid Haskell refinements for the panic-mode FSM port (PR #6
-- pre-merge work).
--
-- Licensed under the GNU Affero General Public License v3 and the
-- SNAPKITTY OPAQUE SOURCE LICENSE v1.0 (see LICENSE-AGPL-3.0.txt
-- and LICENSE-SNAPKITTY-OPAQUE-1.0). Copyright (C) 2026 SnapKitty
-- West. Part of the panic-mode FSM port (PR #6); provenance and
-- the license audit are in PANIC-MODE-FSM-2026-12-30.md.
--
-- Properties (Ahmad, 2026-12-30 22:04 PST):
--
--   (a) TOTALITY — `nextState` is total over all (State, Event)
--       pairs. Proved in StateMachine.hs: the refinement on
--       `nextState` (stateCode v == specNextCode (stateCode s)
--       (eventCode e)) is verified by Liquid for every pair; the
--       table is total over all codes, so no pair is undefined.
--
--   (b) TERMINAL-STATE ABSORPTION — ESCALATE stays ESCALATE for
--       every event. Proved at the `nextState` level by the same
--       refinement (specNextCode 3 _ = 3) and at the `step` level
--       by the refinement on `step` plus `stepEscalate` in
--       StateMachine.hs (verified with --no-termination; see below).
--
--   (c) FIFO PRESERVATION — NOT Liquid-verifiable in this setup
--       (see below); verified by execution at three levels
--       (driver 86/86 drain log-order checks, GST 27/27, and the
--       refinement check program). (d) BOUNDED RECOVERY — proved
--       here on a RESTRUCTURED, single-pass formulation
--       (`drainSimBuffer` over integer event codes), NOT on the
--       mutually-recursive `step`/`drain` pair. The restructuring
--       and its scope are stated explicitly below; the connection
--       to the actual `drain` is by execution (see
--       PanicRefinementCheck.hs).
--
-- Mutual recursion (Ahmad's architectural boundary): `step` calls
-- `drain` and `drain` invokes `step` through a fold. Liquid's
-- termination checker cannot find a decreasing parameter for
-- either, so StateMachine.hs is verified with --no-termination
-- (the refinements are checked; termination of the step/drain
-- pair is NOT Liquid-checked). The restructured `drainSimBuffer`
-- is a structural recursion on the buffer list, so Liquid verifies
-- its termination WITHOUT --no-termination.
--
-- Liquid formulation notes (all established by minimal
-- reproductions in /tmp/panic-liquid-test/, not assumed):
--   * `reflect` on a function over a user-defined ADT fails in
--     Liquid 0.8.10.7 (the generated refinement references the
--     datatype testers is$State.Normal etc., which are unbound).
--     Hence measures to integer codes plus `reflect` on Int-valued
--     functions plus --ple.
--   * `reflect` (and `measure`) on a recursive predicate over
--     lists ALSO fails: the generated refinement references the
--     list testers is$GHC.Types.[] which are unbound. Hence no
--     user-defined subsequence predicate is expressible in a
--     refinement here, so (c) FIFO preservation cannot be stated
--     as a Liquid refinement in this setup. It is verified by
--     execution instead (see the header). The length bound in (d)
--     uses only Liquid's built-in `len` measure, which works.
--   * Record field selectors are not usable in refinements;
--     `machineStateCode` is a measure by pattern matching.
--   * --ple is required to unfold the reflected spec tables.
--   * No `assume` is used anywhere. No refinement is weakened.
module PanicRefinements where

import StateMachine

-- ---------------------------------------------------------------------
-- (b) Terminal absorption, nextState level (explicit theorem).
-- Follows from the refinement on `nextState` (specNextCode 3 _ = 3);
-- stated here as a standalone theorem for the record.
-- ---------------------------------------------------------------------

{-@ escalateAbsorbs :: e:Event -> {v:State | stateCode v == 3} @-}
escalateAbsorbs :: Event -> State
escalateAbsorbs e = nextState Escalate e

-- ---------------------------------------------------------------------
-- (c) FIFO preservation and (d) bounded recovery, restructured.
--
-- `drainSimBuffer` is the single-pass drain over integer event
-- codes: it processes the buffer in order from a starting state
-- code, mirroring `step`'s per-event behaviour (buffer in
-- Recovery except Sync/Timeout; otherwise transition via the
-- spec table), but it does NOT perform the nested drain that the
-- real `drain` performs when a (Recovery, Sync) is encountered
-- during the drain. SCOPE: the Liquid proofs below cover the
-- single-pass drain. The full drain's nested case is verified by
-- execution (PanicRefinementCheck.hs, and the driver 86/86).
-- The single-pass drain is a structural recursion on the buffer
-- list, so Liquid verifies its termination.
-- ---------------------------------------------------------------------

-- | (d) BOUNDED, restructured single-pass drain over event codes.
-- Processes the buffer in order from a starting state code,
-- mirroring `step`'s per-event behaviour, but WITHOUT the nested
-- drain (see the scope note above). A structural recursion on the
-- buffer list, so Liquid verifies its termination; the refinement
-- proves the re-buffered output is no longer than the input
-- (each input event is buffered at most once in a single pass).
{-@ drainSimBuffer :: s:Int -> buf:[Int] -> {v:[Int] | len v <= len buf} @-}
drainSimBuffer :: Int -> [Int] -> [Int]
drainSimBuffer _ [] = []
drainSimBuffer s (e:es)
  | s == 2 && e /= 3 && e /= 5 = e : drainSimBuffer s es
  | otherwise =
      let s' = specNextCode s e
      in if specDefinedCode s e
           then drainSimBuffer s' es
           else drainSimBuffer s es
