; PUEIR-005 unified expression fixtures (canonical S-expressions).
; Parsed by the PUEIR-001 kernel parser (Pueir.SExpr), the single
; canonical parser for this workspace. Each fixture states its own
; parameters; the PUEIR-005 driver evaluates it on the Haskell side
; and compares against the recorded native Dex execution (PUEIR-003
; dex-out/ and the dex-run/ reconciliation outputs) and, for
; demonhole, the Go v2 serialization path.
;
; rule-30 / rule-90: 11-cell ring, init index 4 (the user's stated
; initial state 00001000000), 6 generations (gen 0..5). The rule is
; the Wolfram transition on (left, center, right).
(rule-30 (width 11) (generations 6) (init 4))
(rule-90 (width 11) (generations 6) (init 4))
;
; game-of-life: 5x5 grid, dead borders (the binder's contract),
; 5 generations (gen 0..4) for each pattern. The Dex side is the
; 2D extension (dex-run/Life2D.dx), NOT the repo's mooreStep
; placeholder (which is recorded separately as a mismatch).
(game-of-life (size 5) (steps 5) (patterns block blinker glider))
;
; bell-state: 2-qubit Bell preparation, amplitudes compared to the
; Dex Float32 execution within 1e-6.
(bell-state (qubits 2))
;
; tensor: exact rational matrix composition and Kronecker product,
; compared to the Dex Float32 execution.
(tensor (a ((1 2) (3 4))) (b ((5 6) (7 8))))
;
; demonhole: corrected DemonHole recursion (PUEIR-005 section 2),
; g=1/2, beta=1, n=2. Go does not execute quantum states; its
; responsibility is the v2 serialization round-trip (crosscheck5).
(demonhole (g 1/2) (beta 1) (n 2))
