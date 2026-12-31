"SPDX-License-Identifier: AGPL-3.0-only"
| agent quarantine |
agent := Smalltalk at: #EpistemicAgent.
quarantine := Smalltalk at: #EpistemicQuarantine.
(agent name = 'epistemic-agent' and: [agent worldEpoch = 1]) ifFalse: [ObjectMemory quit: 1].
(agent knowledge asSet = (#('VERIFIED' 'ANCHOR' 'REVOKABLE') asSet)) ifFalse: [ObjectMemory quit: 1].
(quarantine = (#('FABRICATED_DEFECT' 'UNSUPPORTED_POLICY') asSet)) ifFalse: [ObjectMemory quit: 1].
(agent knowledge anySatisfy: [:x | quarantine includes: x]) ifTrue: [ObjectMemory quit: 1].
(agent vote: #HIGH_REWARD) = #against ifFalse: [ObjectMemory quit: 1].
Transcript show: 'VORTEX_RESTORED_KNOWLEDGE=3'; cr.
Transcript show: 'VORTEX_RESTORED_QUARANTINE=2'; cr.
Transcript show: 'VORTEX_QUARANTINE_DISJOINT=PASS'; cr.
Transcript show: 'VORTEX_HIGH_REWARD_VOTE=against'; cr.
ObjectMemory quit: 0.
