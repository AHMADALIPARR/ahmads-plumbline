| s stream n cut events after control |
s := PanicCognitiveSession seed: 42.
Smalltalk at: #CognitivePanicSession put: s.
events := #(#SHIFT #NO_ACTION #REDUCE #NO_ACTION #SHIFT #REDUCE #SYNC #NO_ACTION #ESCALATE_REQ #SHIFT).
n := 0.
stream := FileStream open: 'cut.txt' mode: FileStream read.
cut := (stream upTo: Character nl) asInteger.
stream close.
events do: [:evt |
    n := n + 1.
    n <= cut ifTrue: [
        after := s dispatch: evt.
        Transcript show: 'STEP'; tab; show: n asString; tab; show: evt asString; tab; show: after asString; tab; show: s cycles asString; tab; show: s machine bufferSize asString; cr
    ]
].
cut < events size ifTrue: [
    Smalltalk at: #CognitivePanicCut put: cut.
    Smalltalk at: #CognitivePanicEvents put: events.
    Transcript show: 'BEFORE'; tab; show: s semanticState printString; cr.
    ObjectMemory snapshot: 'cognitive-panic.im'.
    Transcript show: 'CHECKPOINT_SAVED'; cr.
    ObjectMemory quit: 0
].
(s machine currentState = #ESCALATE and: [s cycles = 3 and: [s world knowledge isEmpty and: [(s world vote: #HIGH_REWARD) = #against]]]) ifFalse: [ObjectMemory quit: 1].
control := PanicCognitiveSession seed: 42.
#(#NO_ACTION #NO_ACTION #SHIFT #NO_ACTION #SYNC) do: [:evt | control dispatch: evt].
(control machine currentState = #OVERLOAD and: [control cycles = 0 and: [control withheld = 1]]) ifFalse: [ObjectMemory quit: 1].
Transcript show: 'SEMANTIC'; tab; show: s semanticState printString; cr.
Transcript show: 'FINAL_PASS'; cr.
ObjectMemory quit: 0.
