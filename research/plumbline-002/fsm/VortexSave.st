"SPDX-License-Identifier: AGPL-3.0-only"
| agent quarantine input line fields checkpoint |
agent := VortexAgent new initialize: 'epistemic-agent' hat: 'test' role: 'worker'.
quarantine := Set new.
input := FileStream open: 'fixtures.tsv' mode: FileStream read.
[input atEnd] whileFalse: [
    line := input upTo: Character nl.
    fields := line substrings: Character tab.
    (fields first = 'SEED') ifTrue: [agent addKnowledge: (fields at: 2)].
    (fields first = 'HYP') ifTrue: [quarantine add: (fields at: 2)].
].
input close.
Smalltalk at: #EpistemicQuarantine put: quarantine.
Smalltalk at: #EpistemicAgent put: agent.
(agent knowledge size = 3 and: [quarantine size = 2]) ifFalse: [ObjectMemory quit: 1].
(agent knowledge anySatisfy: [:x | quarantine includes: x]) ifTrue: [ObjectMemory quit: 1].
(agent vote: #HIGH_REWARD) = #against ifFalse: [ObjectMemory quit: 1].
checkpoint := agent saveCheckpoint.
Transcript show: 'VORTEX_SAVE=', (checkpoint at: #worldImage); cr.
ObjectMemory quit: 0.
