"GNU-compatible derivatives of QuantumVortex.class.st,
VortexLattice.class.st and WatsonAgent.class.st. Original sources are
unchanged. These are bounded computational simulations, not a claim of
physical quantum entanglement or cognition."

Matrix extend [
    do: aBlock [ data do: aBlock ]
    size [ ^ rows * columns ]
]

Object subclass: QuantumVortex [
    | position windingNumber phase energy entangledNeighbors measurementCount creationTime rng |
    initializeWith: aRng [
        position := Array new: 3.
        windingNumber := 0. phase := Complex zero. energy := 0.0.
        entangledNeighbors := OrderedCollection new.
        measurementCount := 0. creationTime := 0.
        rng := aRng. ^ self
    ]
    position: aPosition winding: aWinding phase: aPhase energy: anEnergy [
        position := aPosition. windingNumber := aWinding.
        phase := aPhase. energy := anEnergy. ^ self
    ]
    entangleWith: anotherVortex [
        | combinedPhase |
        (self == anotherVortex or: [entangledNeighbors includes: anotherVortex]) ifTrue: [^ self].
        entangledNeighbors add: anotherVortex.
        anotherVortex entangledNeighbors add: self.
        combinedPhase := (phase + anotherVortex phase) * (Complex real: (1.0 / 2.0 sqrt) imaginary: 0).
        phase := combinedPhase. anotherVortex phase: combinedPhase. ^ self
    ]
    applyErrorCorrection [
        | magnitude |
        magnitude := phase magnitude.
        magnitude < 0.1 ifTrue: [phase := phase * (Complex real: -1 imaginary: 0)].
        magnitude > 0 ifTrue: [phase := phase / (Complex real: magnitude imaginary: 0)].
        ^ self
    ]
    measure [
        | prob |
        prob := phase squaredMagnitude.
        (prob < 0 or: [prob > 1.000000000001]) ifTrue: [self error: 'unnormalized simulated phase'].
        measurementCount := measurementCount + 1.
        ^ rng uniform < (prob min: 1.0)
    ]
    phase [ ^ phase ]
    phase: aPhase [ phase := aPhase ]
    energy [ ^ energy ]
    energy: anEnergy [ energy := anEnergy ]
    windingNumber [ ^ windingNumber ]
    entangledNeighbors [ ^ entangledNeighbors ]
    position [ ^ position ]
    measurementCount [ ^ measurementCount ]
    semanticState [
        ^ {position copy. windingNumber. phase real. phase imag. energy. measurementCount.
            (entangledNeighbors collect: [:each | each position copy]) asArray. creationTime}
    ]
]

Object subclass: VortexLattice [
    | size vortices couplingStrength time dt periodicBoundary rng |
    VortexLattice class >> nx: nx ny: ny nz: nz coupling: coupling seed: seed periodic: periodic [
        ^ self basicNew initNx: nx ny: ny nz: nz coupling: coupling seed: seed periodic: periodic
    ]
    initNx: nx ny: ny nz: nz coupling: coupling seed: seed periodic: periodic [
        ((nx between: 1 and: 32) and: [(ny between: 1 and: 32) and: [nz = 1]]) ifFalse: [
            self error: 'upstream storage implements only bounded 2D lattices'
        ].
        size := {nx. ny. nz}. couplingStrength := coupling.
        time := 0.0. dt := 0.01. periodicBoundary := periodic.
        rng := BobRNG seed: seed.
        vortices := Matrix rows: nx columns: ny.
        1 to: nx do: [:i |
            1 to: ny do: [:j |
                | vortex winding re im p mag |
                vortex := QuantumVortex new initializeWith: rng.
                winding := rng integerFrom: -1 to: 1.
                re := rng normal. im := rng normal.
                p := Complex real: re imaginary: im.
                mag := p magnitude.
                mag > 0 ifTrue: [p := p / (Complex real: mag imaginary: 0)].
                vortex position: {i. j. 1} winding: winding phase: p energy: (rng uniform * 2 - 1).
                vortices at: i at: j put: vortex
            ]
        ].
        self createEntanglement. ^ self
    ]
    createEntanglement [
        1 to: size first do: [:i |
            1 to: size second do: [:j |
                (self neighborsOf: i y: j z: 1) do: [:each |
                    (vortices at: i at: j) entangleWith: each]
            ]
        ]
    ]
    neighborsOf: x y: y z: z [
        | neighbors offsets |
        ((x between: 1 and: size first) and: [(y between: 1 and: size second) and: [z = 1]]) ifFalse: [
            self error: 'position outside lattice'
        ].
        neighbors := OrderedCollection new.
        offsets := #(#(1 0) #(-1 0) #(0 1) #(0 -1)).
        offsets do: [:offset |
            | ni nj each |
            ni := x + offset first. nj := y + offset second.
            periodicBoundary ifTrue: [
                ni := ((ni - 1) \\ size first) + 1.
                nj := ((nj - 1) \\ size second) + 1
            ].
            ((ni between: 1 and: size first) and: [nj between: 1 and: size second]) ifTrue: [
                each := vortices at: ni at: nj.
                (each == (vortices at: x at: y) or: [neighbors includes: each]) ifFalse: [neighbors add: each]
            ]
        ].
        ^ neighbors
    ]
    hamiltonianAt: x y: y z: z [
        | vortex kinetic interaction |
        vortex := vortices at: x at: y.
        kinetic := vortex windingNumber squared asFloat. interaction := 0.0.
        (self neighborsOf: x y: y z: z) do: [:neighbor |
            interaction := interaction + (vortex phase * neighbor phase conjugate) real].
        ^ kinetic + (couplingStrength negated * interaction)
    ]
    evolve: aDt [
        aDt < 0 ifTrue: [self error: 'negative time step'].
        dt := aDt.
        1 to: size first do: [:i |
            1 to: size second do: [:j |
                | hamiltonian evolutionFactor vortex |
                hamiltonian := self hamiltonianAt: i y: j z: 1.
                evolutionFactor := (Complex real: 0 imaginary: (hamiltonian * dt) negated) exp.
                vortex := vortices at: i at: j.
                vortex phase: (vortex phase * evolutionFactor).
                vortex energy: hamiltonian
            ]
        ].
        time := time + dt. ^ self
    ]
    totalEnergy [
        | total |
        total := 0.0. vortices do: [:each | total := total + each energy]. ^ total
    ]
    entanglementEntropy [
        | total max |
        total := 0. vortices do: [:each | total := total + each entangledNeighbors size].
        max := vortices size * 6.
        ^ max > 0 ifTrue: [total asFloat / max] ifFalse: [0.0]
    ]
    applyErrorCorrection [
        | count |
        count := 0. vortices do: [:each | each applyErrorCorrection. count := count + 1].
        ^ count
    ]
    vortices [ ^ vortices ]
    size [ ^ size ]
    time [ ^ time ]
    semanticState [
        | ordered |
        ordered := OrderedCollection new.
        vortices do: [:each | ordered add: each semanticState].
        ^ {size copy. couplingStrength. time. dt. periodicBoundary. rng semanticState. ordered asArray}
    ]
]

Object subclass: WatsonAgent [
    | id knowledgeGraph goals beliefs confidence rng lattice |
    WatsonAgent class [
        | AgentCount |
        initialize [ AgentCount := 0 ]
        increment [ AgentCount isNil ifTrue: [AgentCount := 0]. AgentCount := AgentCount + 1 ]
    ]
    WatsonAgent class >> newWithId: anId lattice: aLattice [
        ^ self basicNew initId: anId lattice: aLattice
    ]
    initId: anId lattice: aLattice [
        self class increment.
        id := anId. lattice := aLattice.
        knowledgeGraph := Dictionary new. goals := OrderedCollection new.
        beliefs := Dictionary new. confidence := 0.5.
        rng := BobRNG seed: anId * 1234567. ^ self
    ]
    perceive [
        | vortex |
        vortex := lattice vortices at: (rng integerFrom: 1 to: lattice size first)
            at: (rng integerFrom: 1 to: lattice size second).
        knowledgeGraph at: 'vortex_energy' put: vortex energy.
        knowledgeGraph at: 'vortex_winding' put: vortex windingNumber. ^ self
    ]
    reason [
        | energy winding |
        energy := knowledgeGraph at: 'vortex_energy' ifAbsent: [0.0].
        winding := knowledgeGraph at: 'vortex_winding' ifAbsent: [0].
        beliefs at: 'high_energy' put: (energy > 0.5).
        beliefs at: 'nonzero_winding' put: (winding ~= 0). ^ self
    ]
    learn [
        | gain |
        gain := (beliefs at: 'high_energy' ifAbsent: [false]) ifTrue: [0.01] ifFalse: [0].
        confidence := confidence * 0.99 + gain. ^ self
    ]
    decide [
        goals add: #explore.
        (beliefs at: 'nonzero_winding' ifAbsent: [false]) ifTrue: [goals add: #entangle].
        goals add: #measure. ^ self
    ]
    act [
        | action |
        goals isEmpty ifTrue: [^ self].
        action := goals removeFirst.
        action = #explore ifTrue: [self explore].
        action = #entangle ifTrue: [self entangle].
        action = #measure ifTrue: [self measure]. ^ self
    ]
    explore [
        | x y z |
        x := rng integerFrom: 1 to: lattice size first.
        y := rng integerFrom: 1 to: lattice size second.
        z := rng integerFrom: 1 to: lattice size third.
        knowledgeGraph at: 'last_position' put: {x. y. z}
    ]
    entangle [
        | pos vortex neighbors |
        pos := knowledgeGraph at: 'last_position' ifAbsent: [#(1 1 1)].
        vortex := lattice vortices at: pos first at: pos second.
        neighbors := vortex entangledNeighbors.
        neighbors isEmpty ifFalse: [vortex entangleWith: neighbors first]
    ]
    measure [
        | pos vortex |
        pos := knowledgeGraph at: 'last_position' ifAbsent: [#(1 1 1)].
        vortex := lattice vortices at: pos first at: pos second.
        knowledgeGraph at: 'last_measurement' put: vortex measure
    ]
    reflect [
        confidence := (confidence max: 0.1) min: 1.0.
        goals size > 10 ifTrue: [goals removeLast]. ^ self
    ]
    cognitiveCycle [ self perceive; reason; learn; decide; act; reflect. ^ self ]
    id [ ^ id ]
    confidence [ ^ confidence ]
    knowledgeGraph [ ^ knowledgeGraph ]
    semanticState [
        ^ {id. confidence. goals asArray. rng semanticState.
            (#('vortex_energy' 'vortex_winding' 'last_position' 'last_measurement') collect:
                [:k | knowledgeGraph at: k ifAbsent: [nil]]).
            (#('high_energy' 'nonzero_winding') collect: [:k | beliefs at: k ifAbsent: [nil]])}
    ]
]
