"SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001"
"Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust."
| user stream path line words value arg expr |
user := Smalltalk at: #Plumbline007User.
path := Smalltalk getenv: 'PLUMBLINE_QUERY'.
stream := FileStream open: path mode: FileStream read.
[stream atEnd] whileFalse: [
    line := stream upTo: Character nl.
    value := 'reject'.
    ((line size >= 3) and: [line size <= 256 and: [line first = $( and: [line last = $)]]]) ifTrue: [
        words := (line copyFrom: 2 to: line size - 1) substrings: $ .
        (words size = 3 and: [(words at: 1) = 'agent']) ifTrue: [
            ((words at: 2) allSatisfy: [:c | c isLetter]) ifTrue: [
                arg := words at: 3.
                (arg allSatisfy: [:c | c isDigit]) ifTrue: [arg := arg asInteger]
                    ifFalse: [(arg allSatisfy: [:c | c isLetter]) ifTrue: [arg := arg asSymbol]].
                expr := Array with: (words at: 2) asSymbol with: arg.
                value := user symbolicEval: expr
            ]
        ]
    ].
    Transcript show: line , (String with: Character tab) , value; cr
].
stream close.
ObjectMemory quit: 0.
