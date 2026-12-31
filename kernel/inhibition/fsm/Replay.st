"SPDX-License-Identifier: AGPL-3.0-only"
| sm stream event before after i beforeCount afterCount recoveries expected trace originalLogCount |
ObjectMemory gcMessage: false.
sm := StateMachine new.
sm initialize.
stream := FileStream open: 'events.txt' mode: FileStream read.
i := 0.
recoveries := 0.
expected := #(#OVERLOAD #RECOVERY #NORMAL #OVERLOAD #RECOVERY #NORMAL #OVERLOAD #OVERLOAD).
trace := OrderedCollection new.
[stream atEnd] whileFalse: [
    event := (stream upTo: Character nl) asSymbol.
    ((event = #NO_ACTION) or: [event = #SYNC]) ifFalse: [ObjectMemory quit: 1].
    i := i + 1.
    before := sm currentState.
    beforeCount := (sm instVarNamed: #log) size.
    sm process: event.
    after := sm currentState.
    afterCount := (sm instVarNamed: #log) size.
    (after = (expected at: i)) ifFalse: [ObjectMemory quit: 1].
    (event = #SYNC and: [before = #RECOVERY and: [after = #NORMAL]]) ifTrue: [recoveries := recoveries + 1].
    trace add: after.
    Transcript show: 'FSM'; tab; show: i asString; tab; show: event asString; tab; show: before asString; tab; show: after asString; tab; show: sm bufferSize asString; tab; show: (afterCount - beforeCount) asString; cr.
].
stream close.
(i = 8 and: [recoveries = 2 and: [sm bufferSize = 0 and: [(sm instVarNamed: #log) size = 7]]]) ifFalse: [ObjectMemory quit: 1].
Transcript show: 'RECOVERY_STEPS=', recoveries asString; cr.
Transcript show: 'RECOVERY_COST=', (sm instVarNamed: #log) size asString; cr.
Transcript show: 'FSM_INPUT_EVENTS=', i asString; cr.
Transcript show: 'FSM_FINAL=', sm currentState asString; cr.
originalLogCount := (sm instVarNamed: #log) size.
sm process: #NO_ACTION.
(sm currentState = #RECOVERY) ifFalse: [ObjectMemory quit: 1].
sm process: #SYNC.
(sm currentState = #NORMAL and: [((sm instVarNamed: #log) size - originalLogCount) = 2]) ifFalse: [ObjectMemory quit: 1].
Transcript show: 'CONTINUATION_EVENTS=2'; cr.
Transcript show: 'CONTINUATION_COST=', ((sm instVarNamed: #log) size - originalLogCount) asString; cr.
Transcript show: 'CONTINUATION_FINAL=', sm currentState asString; cr.
ObjectMemory quit: 0.
