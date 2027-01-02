| rng a b l s ok before rejected |
ok := 0.
rng := BobRNG seed: 42.
a := QuantumVortex new initializeWith: rng.
b := QuantumVortex new initializeWith: rng.
a position: #(1 1 1) winding: 0 phase: Complex zero energy: 0.
b position: #(2 1 1) winding: 1 phase: Complex one energy: 1.
a measure ifTrue: [ObjectMemory quit: 1]. ok := ok+1.
b measure ifFalse: [ObjectMemory quit: 1]. ok := ok+1.
a entangleWith: b. before := a phase.
a entangleWith: b. a entangleWith: a.
(a entangledNeighbors size = 1 and: [b entangledNeighbors size = 1 and: [a phase = before]]) ifFalse: [ObjectMemory quit: 1]. ok := ok+1.
l := VortexLattice nx: 2 ny: 3 nz: 1 coupling: 0.1 seed: 42 periodic: true.
((l neighborsOf: 1 y: 1 z: 1) size = 3) ifFalse: [ObjectMemory quit: 1]. ok := ok+1.
l vortices do: [:v | v entangledNeighbors do: [:n | ((n == v) not and: [n entangledNeighbors includes: v]) ifFalse: [ObjectMemory quit: 1]]]. ok := ok+1.
rejected := false. [VortexLattice nx: 2 ny: 2 nz: 2 coupling: 0.1 seed: 42 periodic: false] on: Error do: [:e | rejected := true].
rejected ifFalse: [ObjectMemory quit: 1]. ok := ok+1.
rejected := false. [l evolve: -0.01] on: Error do: [:e | rejected := true].
rejected ifFalse: [ObjectMemory quit: 1]. ok := ok+1.
a phase: (Complex real: 2 imaginary: 0).
rejected := false. [a measure] on: Error do: [:e | rejected := true].
rejected ifFalse: [ObjectMemory quit: 1]. ok := ok+1.
Transcript show: 'COGNITIVE_CONTROLS=', ok asString; cr.
ObjectMemory quit: 0.
