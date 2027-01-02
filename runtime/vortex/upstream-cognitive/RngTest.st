#(42 1234567) do: [:seed |
    | rng |
    rng := BobRNG seed: seed.
    1 to: 512 do: [:i |
        Transcript show: seed asString; tab; show: i asString; tab; show: rng next53 asString; cr
    ]
].
ObjectMemory quit: 0.
