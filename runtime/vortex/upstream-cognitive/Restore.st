| s n events after |
s := Smalltalk at: #CognitivePanicSession.
n := Smalltalk at: #CognitivePanicCut.
events := Smalltalk at: #CognitivePanicEvents.
Transcript show: 'BEFORE'; tab; show: s semanticState printString; cr.
n + 1 to: events size do: [:i |
    | evt |
    evt := events at: i.
    after := s dispatch: evt.
    Transcript show: 'STEP'; tab; show: i asString; tab; show: evt asString; tab; show: after asString; tab; show: s cycles asString; tab; show: s machine bufferSize asString; cr
].
(s machine currentState = #ESCALATE and: [s cycles = 3 and: [s withheld = 0 and: [s world knowledge isEmpty and: [(s world vote: #HIGH_REWARD) = #against]]]]) ifFalse: [ObjectMemory quit: 1].
Transcript show: 'SEMANTIC'; tab; show: s semanticState printString; cr.
Transcript show: 'FINAL_PASS'; cr.
ObjectMemory quit: 0.
