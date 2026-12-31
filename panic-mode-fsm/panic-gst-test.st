"PANIC-MODE FSM — GNU SMALLTALK TEST DRIVER"
"Licensed under the GNU Affero General Public License v3 and the"
"SNAPKITTY OPAQUE SOURCE LICENSE v1.0 (see LICENSE-AGPL-3.0.txt"
"and LICENSE-SNAPKITTY-OPAQUE-1.0). Copyright (C) 2026 SnapKitty"
"West. Part of the panic-mode FSM port (PR #6); provenance and"
"the license audit are in PANIC-MODE-FSM-2026-12-30.md."
"Run via panic-gst-loader.st (GST 3.2.5). Checks the supplied"
"StateMachine.st against spec/transitions.md: the example trace,"
"the deferred buffer + drain, both escalation paths, the ESCALATE"
"terminal property, unknown-transition no-ops, deferLast, and reset."
"GST 'new' does not send 'initialize', so each machine is created"
"with 'StateMachine new' followed by an explicit 'initialize'."
"The log is read via instVarNamed: #log (no public log accessor)."

| counts check sm sm2 sm3 logColl |
counts := Array with: 0 with: 0.
check := [:name :cond |
    cond
        ifTrue: [ counts at: 1 put: (counts at: 1) + 1. Transcript show: '  PASS  ' , name; cr. ]
        ifFalse: [ counts at: 2 put: (counts at: 2) + 1. Transcript show: '  FAIL  ' , name; cr. ] ].

"--- 1. Example trace (spec/transitions.md) ---"
sm := StateMachine new.
sm initialize.
check value: 'initial state NORMAL' value: (sm currentState = #NORMAL).
sm process: #SHIFT.
check value: 'SHIFT in NORMAL stays NORMAL' value: (sm currentState = #NORMAL).
sm process: #SHIFT.
check value: 'second SHIFT stays NORMAL' value: (sm currentState = #NORMAL).
sm process: #NO_ACTION.
check value: 'NO_ACTION in NORMAL -> OVERLOAD' value: (sm currentState = #OVERLOAD).
sm process: #NO_ACTION.
check value: 'NO_ACTION in OVERLOAD -> RECOVERY' value: (sm currentState = #RECOVERY).
sm process: #SYNC.
check value: 'SYNC in RECOVERY -> NORMAL' value: (sm currentState = #NORMAL).
logColl := sm instVarNamed: #log.
check value: 'log has 5 entries after trace' value: (logColl size = 5).
check value: 'log first entry is NORMAL --SHIFT--> NORMAL' value: ((logColl at: 1) = 'NORMAL --SHIFT--> NORMAL').
check value: 'log last entry is RECOVERY --SYNC--> NORMAL' value: ((logColl at: 5) = 'RECOVERY --SYNC--> NORMAL').

"--- 2. Deferred buffer + drain ---"
sm2 := StateMachine new.
sm2 initialize.
sm2 process: #NO_ACTION.
sm2 process: #NO_ACTION.
check value: 'in RECOVERY before buffering' value: (sm2 currentState = #RECOVERY).
sm2 process: #SHIFT.
check value: 'SHIFT in RECOVERY buffered (size 1)' value: (sm2 bufferSize = 1).
sm2 process: #REDUCE.
check value: 'REDUCE in RECOVERY buffered (size 2)' value: (sm2 bufferSize = 2).
check value: 'state still RECOVERY while buffering' value: (sm2 currentState = #RECOVERY).
sm2 process: #SYNC.
check value: 'SYNC drains buffer to 0' value: (sm2 bufferSize = 0).
check value: 'state NORMAL after drain' value: (sm2 currentState = #NORMAL).

"--- 3. Drain re-processing (deferred NO_ACTION fires from NORMAL) ---"
sm3 := StateMachine new.
sm3 initialize.
sm3 process: #NO_ACTION.
sm3 process: #NO_ACTION.
sm3 process: #SHIFT.
sm3 process: #REDUCE.
sm3 process: #NO_ACTION.
check value: 'three tokens buffered in RECOVERY' value: (sm3 bufferSize = 3).
sm3 process: #SYNC.
check value: 'drained NO_ACTION re-processed: ends OVERLOAD' value: (sm3 currentState = #OVERLOAD).
check value: 'buffer empty after drain' value: (sm3 bufferSize = 0).

"--- 4. deferLast (FIFO) ---"
sm2 := StateMachine new.
sm2 initialize.
sm2 process: #NO_ACTION.
sm2 process: #NO_ACTION.
sm2 process: #SHIFT.
sm2 process: #REDUCE.
check value: 'deferLast returns first buffered token' value: ((sm2 deferLast) = #SHIFT).
check value: 'buffer shrinks after deferLast' value: (sm2 bufferSize = 1).

"--- 5. Escalation paths ---"
sm := StateMachine new.
sm initialize.
sm process: #NO_ACTION.
sm process: #ESCALATE_REQ.
check value: 'OVERLOAD + ESCALATE_REQ -> ESCALATE' value: (sm currentState = #ESCALATE).
sm := StateMachine new.
sm initialize.
sm process: #NO_ACTION.
sm process: #NO_ACTION.
sm process: #TIMEOUT.
check value: 'RECOVERY + TIMEOUT -> ESCALATE' value: (sm currentState = #ESCALATE).

"--- 6. ESCALATE is terminal ---"
#(#SHIFT #REDUCE #NO_ACTION #SYNC #TIMEOUT #ESCALATE_REQ) do: [:ev | sm process: ev ].
check value: 'ESCALATE terminal after 6 events' value: (sm currentState = #ESCALATE).

"--- 7. Unknown transitions are no-ops ---"
sm := StateMachine new.
sm initialize.
sm process: #SYNC.
check value: 'SYNC in NORMAL is a no-op' value: (sm currentState = #NORMAL).
sm process: #NO_ACTION.
sm process: #SHIFT.
check value: 'SHIFT in OVERLOAD is a no-op' value: (sm currentState = #OVERLOAD).

"--- 8. reset ---"
sm process: #NO_ACTION.
sm process: #SYNC.
sm reset.
check value: 'reset returns to NORMAL' value: (sm currentState = #NORMAL).
check value: 'reset clears buffer and log' value: ((sm bufferSize = 0) & ((sm instVarNamed: #log) size = 0)).

Transcript show: 'PANIC_CHECKS: ' , (counts at: 1) asString , '/' , ((counts at: 1) + (counts at: 2)) asString; cr.
(counts at: 2) = 0 ifTrue: [ Transcript show: '== panic test: DONE =='; cr. ] ifFalse: [ Transcript show: '== panic test: FAILURES =='; cr. ].
ObjectMemory quit: ((counts at: 2) = 0 ifTrue: [ 0 ] ifFalse: [ 1 ]).
