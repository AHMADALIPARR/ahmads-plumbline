"SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001"
"Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust."
FileStream fileIn: (Smalltalk getenv: 'PLUMBLINE_KERNEL').
FileStream fileIn: 'research/plumbline-009/calculus.st'.
Smalltalk at: #Plumbline008World put: (Plumbline008Kernel new initializeWith: (Smalltalk at: #Plumbline007User)).
(Smalltalk at: #Plumbline008World) run: (Smalltalk getenv: 'PLUMBLINE_PREFIX').
(Smalltalk getenv: 'PLUMBLINE_MODE') = 'save'
    ifTrue: [ObjectMemory snapshot: (Smalltalk getenv: 'PLUMBLINE_IMAGE')]
    ifFalse: [(Smalltalk at: #Plumbline008World) run: (Smalltalk getenv: 'PLUMBLINE_FRESH')].
ObjectMemory quit: 0.
