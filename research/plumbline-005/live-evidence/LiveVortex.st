"SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001"
"Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust."
| agent civ cap args input op epoch vote output |
input := FileStream open: 'request.txt' mode: FileStream read.
args := input contents substrings: Character nl.
input close.
(args size = 2) ifFalse: [ObjectMemory quit: 1].
epoch := args first asInteger.
op := args last asSymbol.
agent := VortexAgent new initialize: 'plumbline-005' hat: 'test' role: 'worker'.
agent worldEpoch: epoch.
civ := VortexCivilization new initialize: 'plumbline-005-civ'.
civ addAgent: agent.
cap := KernelCap new initialize: 'cap-observe' computeCap: 'sm_80' memoryReq: 1024 kernelSeal: 'kseal'.
civ grantCapability: cap operations: #(#observe) to: agent.
vote := (agent vote: op) = #for and: [civ vote: op].
agent collectEvidence: vote for: op.
output := FileStream open: 'vote.txt' mode: FileStream write.
output nextPutAll: agent worldEpoch asString; nl.
output nextPutAll: op asString; nl.
output nextPutAll: (vote ifTrue: ['1'] ifFalse: ['0']); nl.
output nextPutAll: ((agent evidence last) at: #result); nl.
output nextPutAll: ((agent evidence last) at: #epoch) asString; nl.
output close.
ObjectMemory quit: 0.
