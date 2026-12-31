# Original Dex operation inventory

Baseline: `75410e602badbaa2c15af273b47f025034e06c8a`

```sh
GHC=ghc sh research/plumbline-006/coverage/check.sh
```

    +----------------------+-------------+
    | Original module      | Definitions |
    +----------------------+-------------+
    | CategoryTheory       |           3 |
    | CellularAutomaton    |           6 |
    | EntanglementToLife   |           4 |
    | GameOfLife           |           2 |
    | LSystem              |           7 |
    | QuantumCA_APL        |           8 |
    | QuantumEntanglement  |           7 |
    +----------------------+-------------+
    | Total                |          37 |
    +----------------------+-------------+

`operations.tsv`: source definition, existing archived translation or NONE,
independent fixture IDs, scope. The inventory is compared against actual
definition declarations; every listed fixture must execute successfully.

Independent base-only Haskell reference; no fresh native Dex, no quantum
hardware execution. Original source files unchanged. Reused PUEIR Elab,
ExactAlgebra, circuit Semantics and the Liquid GameOfLifeBinder.

* Source Fin boundary unspecified; ring fixtures follow archived CAReconcile.
* Tree/Koch/dragon iterations are terminal strings; CA/Life/QCA trajectories
  include their input. EntangleThenLive is a terminal state interpretation
  with four cells, not a proof of the original free output dimension.
* Source mooreStep/lifeStep identity is retained; actual Life is a separate
  binder control.
* Source Bell decimal literal, exact ideal sqrt(2)/2, and numerical
  reference are separate. The original GHZ at n=0 is not normalized.
* Source scan pads suffixes with z; for addition z=10 and [1,2,3], the result
  is [31,23,16], not [11,13,16].
* Source rule30Amp effective Boolean transition differs from Wolfram Rule 30
  on 4 of 8 local inputs. On a three-cell ring [0,1,0] -> [1,1,0],
  squared norm increases from 1 to 2. No unitary evolution asserted.
* Thresholding real amplitudes is not quantum measurement.
