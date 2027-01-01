# Rule 90 symbolic tick algebra

Let the state be a periodic binary ring of width (w>0), interpreted over
GF(2)[x]/(x^w−1). A tick is the polynomial operator (A=x+x^{-1}).
Composition adds nonnegative integer tick counts; zero is identity. Because
the field has characteristic two,
(A^{2^j}=x^{2^j}+x^{-2^j}). For binary expansion of n, apply exactly
the factors indexed by its set bits. Every shift reduces modulo w.
This is a symbolic prediction, not a committed World Tick.

- Haskell uses list rotations; Lisp uses a packed polynomial and cyclic
  bit rotations. Both independently compare their predicted results
  against their respective original episodic CA step engines.
- Rule acquisition feeds native observations for all 3-cell ring states
  through each original engine. The jump is admitted for this rule only.
- All 510 ring states of widths 1–8 are enumerated, including
  their exact eventual orbit (transient length and period).
  Huge ticks are independently reduced modulo each observed orbit's period,
  **not** sequentially replayed.
- Tick zero, three-factor associativity, and exact finite periodicity are
  verified locally; all-zero and all-one states collide in one tick for
  every width tested, so a global inverse is rejected. Restricting to a
  particular periodic orbit may allow inverse evolution but is separate.
- The qualified native Dex backend reuses its existing stepCA and applyN
  directly for six fixed width-11 sequential reference ticks.
- Let b be the encoded tick bit length. The shift-factor algorithm executes
  at most b shift-XOR stages, each O(w) list work in Haskell. Integer bit
  operations and exponent scans also depend on word length; the
  straightforward repeated right shifts contribute up to O(b²) bit work.
  Sequential replay requires n CA steps; the original list engine also
  has indexing cost. Benchmark timings include process startup and are
  specific to these native implementations (width 257); not a claim of
  general acceleration, physical time compression or quantum advantage.

Replay: `sh runtime/orchestrator/training/sta001/rule90/check.sh NEW_OUTPUT_DIR`
with the original GHC, SBCL, and pinned Dex variables. The deterministic
record contains actual state and orbit results; process timings are separate
and intentionally not required to be byte-identical. No lease, signed
generation, journal or WORM entry is issued by this symbolic experiment.
