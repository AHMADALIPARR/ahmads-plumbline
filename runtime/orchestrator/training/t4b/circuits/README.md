# Circuit witnesses (finite pure-state fixtures)

- basis-inputs.tsv: dimension, basis index, actual one-hot amplitude vector, ordered by binary index. Qubit 0 is least-significant. Original Dex hadamard0 uses the most-significant qubit; the translated operation is h-msb. CNOT direction is explicit.
- Qualify.hs imports original PUEIR exact algebra, Shadow and numerical Semantics. Independent expected GHZ3 support is literal and numerical cut minors test nonfactorizability for every one-qubit cut. The 32 probability pairs are Haskell exact/fixture vs Haskell numeric; they are not native Dex evidence.
- Laws.hs: complete four-basis amplitude witnesses for H/CNOT involutions and commute of H on distinct axes.
- Entanglement.dx: Fin-index dialect translation of original real-amplitude H, CNOT, GHZ and Born probability expressions. Native LLVM results compare against independently qualified Haskell outputs via dex-records.awk; 1e-6 decimal bound allows Float32 roundoff. No source rewrite of original .dex.
- Emission.hs calls original DemonHole builder and QASM emitter; n=1 emitted text equals frozen fixture, and unsupported n=2 inverse gate fails closed. This is emission only, not execution through a QASM interpreter.
- No hardware/physical result, no QEC positive, no arbitrary phase, no unbounded quantum simulation.

Run sh check.sh NEW_OUTPUT_DIR with pinned native Dex executable and SHA, DEX_ROOT, GHC and C compiler. Existing sources remain unchanged; measured wall ns and peak RSS KiB use the Linux measurement helper. Native measurements include interpreter startup and any uncached prelude compile. TSVs are independently admitted by the higher-level gate.

Observed qualification (pinned d80f81b, GHC 8.10.7, native Dex LLVM):
120 finite circuit assertions; 32 independent Haskell probability comparisons;
20 exact law witnesses (16 involution cases overlap the 120 assertions);
56/56 original Shadow QASM checks; 2 emitter assertions. Native Dex produced
13/13 passing probability comparisons, tolerance 1e-6, 55,662,958,465 ns wall
and 154,632 KiB peak RSS under concurrent host load with existing prelude
cache. One independent Haskell qualification run took 89,675,971 ns wall,
3,676 KiB RSS. These single observations are not steady-state kernel throughput.
Native GHZ input is only the translated three-qubit constant; the eight
basis-input GHZ circuit comparisons belong to the Haskell numerical lane.
