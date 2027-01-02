Eval [
    | z w p q m |
    z := Complex real: 3 imaginary: 4.
    w := Complex real: 1 imaginary: 2.
    ((z squaredMagnitude = 25) and: [z magnitude = 5]) ifFalse: [self error: 'magnitude'].
    p := z * w.
    ((p real = -5) and: [p imag = 10]) ifFalse: [self error: 'product'].
    q := p / w.
    (q = z) ifFalse: [self error: 'division'].
    ((z conjugate imag = -4) and: [(z + w) real = 4]) ifFalse: [self error: 'complex arithmetic'].
    m := Matrix rows: 2 columns: 3.
    m at: 1 at: 2 put: z.
    m at: 2 at: 2 put: w.
    (((m column: 2) size = 2) and: [((m column: 2) at: 1) = z and: [((m column: 2) at: 2) = w]]) ifFalse: [self error: 'column'].
    (((m row: 2) size = 3) and: [((m row: 2) at: 2) = w]) ifFalse: [self error: 'row'].
    'PURE_MATH_PASS 6/6' printNl.
]
