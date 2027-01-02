"GNU Smalltalk image-resident port of the archived BOB Fortran
bob_rng_state splitmix64/xoshiro256** recurrence. No host randomness or
native pointers. Integer outputs replay exactly across image restoration."
Object subclass: BobRNG [
    | words calls |
    BobRNG class >> seed: anInteger [ ^ self basicNew seed: anInteger ]
    mask [ ^ 18446744073709551615 ]
    u64: x [ ^ x bitAnd: self mask ]
    mix: x [
        | z |
        z := self u64: x + 16r9E3779B97F4A7C15.
        z := self u64: ((z bitXor: (z bitShift: -30)) * 16rBF58476D1CE4E5B9).
        z := self u64: ((z bitXor: (z bitShift: -27)) * 16r94D049BB133111EB).
        ^ z bitXor: (z bitShift: -31)
    ]
    rotl: x by: n [
        ^ (self u64: (x bitShift: n)) bitOr: (x bitShift: n - 64)
    ]
    seed: s [
        words := Array new: 4.
        words at: 1 put: (self mix: (self u64: s)).
        2 to: 4 do: [:i | words at: i put: (self mix: (words at: i - 1))].
        calls := 0.
        ^ self
    ]
    nextWord [
        | a b c d t r |
        a := words at: 1. b := words at: 2.
        c := words at: 3. d := words at: 4.
        r := self u64: ((self rotl: (self u64: b * 5) by: 7) * 9).
        t := self u64: (b bitShift: 17).
        c := c bitXor: a. d := d bitXor: b.
        b := b bitXor: c. a := a bitXor: d.
        c := c bitXor: t. d := self rotl: d by: 45.
        words := {a. b. c. d}.
        calls := calls + 1.
        ^ r
    ]
    next53 [ ^ self nextWord bitShift: -11 ]
    uniform [ ^ self next53 asFloat / 9007199254740992.0 ]
    integerFrom: lo to: hi [
        (lo > hi) ifTrue: [self error: 'invalid RNG range'].
        ^ lo + (self uniform * (hi - lo + 1)) truncated
    ]
    normal [
        | u v |
        u := self uniform.
        [u = 0.0] whileTrue: [u := self uniform].
        v := self uniform.
        ^ ((-2.0 * u ln) sqrt) * (6.283185307179586 * v) cos
    ]
    semanticState [ ^ {words copy. calls} ]
]
