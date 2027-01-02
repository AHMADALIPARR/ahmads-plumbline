"Connect recovered cognitive classes to the existing Panic FSM and VortexAgent.
Only accepted NORMAL work transitions permit modeled cognition. Local
observations are not authenticated facts; no capability, World Tick or WORM
commit is granted by this bridge."
Object subclass: PanicCognitiveSession [
    | machine lattice watson world cycles withheld |
    PanicCognitiveSession class >> seed: s [
        ^ self basicNew initializeSeed: s
    ]
    initializeSeed: s [
        machine := StateMachine new. machine initialize.
        lattice := VortexLattice nx: 2 ny: 3 nz: 1 coupling: 0.1 seed: s periodic: true.
        watson := WatsonAgent newWithId: 1 lattice: lattice.
        world := VortexAgent new initialize: 'cognitive-panic' hat: 'research' role: 'observer'.
        cycles := 0. withheld := 0. ^ self
    ]
    dispatch: anEvent [
        | log start after |
        log := machine instVarNamed: #log.
        start := log size.
        machine process: anEvent.
        after := machine currentState.
        "A SYNC can drain one or more original buffered events. Count actual
        accepted work log entries rather than blindly dispatching twice."
        start + 1 to: log size do: [:i |
            | entry |
            entry := log at: i.
            ((entry = 'NORMAL --SHIFT--> NORMAL') or: [entry = 'NORMAL --REDUCE--> NORMAL']) ifTrue: [
                after = #NORMAL
                    ifTrue: [
                        lattice evolve: 0.01.
                        lattice applyErrorCorrection.
                        watson cognitiveCycle.
                        cycles := cycles + 1
                    ]
                    ifFalse: [ withheld := withheld + 1 ]
            ]
        ].
        ^ after
    ]
    machine [ ^ machine ]
    world [ ^ world ]
    lattice [ ^ lattice ]
    watson [ ^ watson ]
    cycles [ ^ cycles ]
    withheld [ ^ withheld ]
    exactPrintable: x [
        "Avoid locale-dependent Float printing (including old GST's
        decimal printer); preserve exact binary floating values as ratios."
        (x isKindOf: Float) ifTrue: [
            x isFinite ifFalse: [self error: 'nonfinite simulation state'].
            ^ x asExactFraction
        ].
        (x isKindOf: Array) ifTrue: [^ x collect: [:a | self exactPrintable: a]].
        ^ x
    ]
    semanticState [
        ^ self exactPrintable: {machine currentState. (machine instVarNamed: #buffer) asArray.
            (machine instVarNamed: #log) asArray. cycles. withheld.
            lattice semanticState. watson semanticState.
            world worldEpoch. world knowledge asArray. (world vote: #HIGH_REWARD)}
    ]
]
