| s stream event n seedStream seed allowed |
seedStream := FileStream open: 'seed.txt' mode: FileStream read.
seed := (seedStream upTo: Character nl) asInteger. seedStream close.
s := PanicCognitiveSession seed: seed.
Smalltalk at: #CognitivePanicSession put: s.
allowed := #(#SHIFT #REDUCE #NO_ACTION #SYNC #TIMEOUT #ESCALATE_REQ).
stream := FileStream open: 'events.txt' mode: FileStream read.
n := 0.
[stream atEnd] whileFalse: [
    event := (stream upTo: Character nl) asSymbol.
    (allowed includes: event) ifFalse: [stream close. ObjectMemory quit: 2].
    n := n + 1.
    n > 1024 ifTrue: [stream close. ObjectMemory quit: 2].
    Transcript show: 'STEP'; tab; show: n asString; tab; show: event asString; tab;
        show: (s dispatch: event) asString; tab; show: s cycles asString; tab;
        show: s machine bufferSize asString; cr
].
stream close.
Transcript show: 'SEMANTIC'; tab; show: s semanticState printString; cr.
Transcript show: 'DISPATCH_COMPLETE'; cr.
ObjectMemory quit: 0.
