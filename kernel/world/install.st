"SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001"
"Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust."
!VortexAgent methodsFor: 'plumbline symbolic read-only'!
symbolicEval: expr
    | head arg goal |
    (expr isArray and: [ expr size = 2 ]) ifFalse: [ ^ 'reject' ].
    head := expr at: 1.
    arg := expr at: 2.
    head = #knowledge ifTrue: [
        ((arg isInteger) and: [ arg >= 1 and: [ arg <= self knowledge size ] ])
            ifFalse: [ ^ 'reject' ].
        ^ self knowledge at: arg ].
    head = #goal ifTrue: [
        (arg isSymbol) ifFalse: [ ^ 'reject' ].
        goal := self goals detect: [:g | g key = arg] ifNone: [ nil ].
        goal isNil ifTrue: [ ^ 'unanswered' ].
        ^ goal value ifTrue: [ 'true' ] ifFalse: [ 'false' ] ].
    head = #epoch ifTrue: [
        arg = #current ifFalse: [ ^ 'reject' ].
        ^ self worldEpoch asString ].
    ^ 'reject'
!!
!
Smalltalk at: #Plumbline007User put: (VortexAgent allInstances detect: [:a | a name = 'agent-2']).
!
