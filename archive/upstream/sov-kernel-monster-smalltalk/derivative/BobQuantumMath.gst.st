Object subclass: Complex [
    | real imag |

Complex class >> real: r imaginary: i [
    ^ self basicNew setReal: r imaginary: i; yourself
]

setReal: r imaginary: i [
    real := r. imag := i. ^ self
]

Complex class >> zero [ ^ self real: 0 imaginary: 0 ]
Complex class >> one [ ^ self real: 1 imaginary: 0 ]
Complex class >> i [ ^ self real: 0 imaginary: 1 ]

real [ ^ real ]
imag [ ^ imag ]

+ aComplex [
    ^ Complex real: real + aComplex real imaginary: imag + aComplex imag
]

- aComplex [
    ^ Complex real: real - aComplex real imaginary: imag - aComplex imag
]

* aComplex [
    ^ Complex
        real: (real * aComplex real) - (imag * aComplex imag)
        imaginary: (real * aComplex imag) + (imag * aComplex real)
]

/ aComplex [
    | denom |
    denom := aComplex squaredMagnitude.
    ^ Complex
        real: ((real * aComplex real) + (imag * aComplex imag)) / denom
        imaginary: ((imag * aComplex real) - (real * aComplex imag)) / denom
]

squaredMagnitude [
    ^ (real * real) + (imag * imag)
]

magnitude [
    ^ self squaredMagnitude sqrt
]

conjugate [
    ^ Complex real: real imaginary: imag negated
]

exp [
    | r |
    r := real exp.
    ^ Complex real: r * imag cos imaginary: r * imag sin
]

printOn: aStream [
    aStream nextPutAll: '('; nextPutAll: real printString.
    imag >= 0 ifTrue: [ aStream nextPutAll: '+' ].
    aStream nextPutAll: imag printString; nextPutAll: 'i)'.
]

= aComplex [
    ^ real = aComplex real and: [ imag = aComplex imag ]
]

hash [
    ^ real hash bitXor: imag hash
]

"Matrix Helper (Simple Array of Arrays wrapper)"
]

Object subclass: Matrix [
    | rows columns data |

Matrix class >> rows: r columns: c [
    ^ self basicNew initializeRows: r columns: c
]

initializeRows: r columns: c [
    rows := r. columns := c.
    data := Array new: r * c withAll: Complex zero.
    ^ self
]

at: r at: c [
    ^ data at: ((r - 1) * columns + c)
]

at: r at: c put: val [
    data at: ((r - 1) * columns + c) put: val.
]

row: r [
    | arr |
    arr := Array new: columns.
    1 to: columns do: [ :c | arr at: c put: (self at: r at: c) ].
    ^ arr
]

column: c [
    | arr |
    arr := Array new: rows.
    1 to: rows do: [ :r | arr at: r put: (self at: r at: c) ].
    ^ arr
]

]
