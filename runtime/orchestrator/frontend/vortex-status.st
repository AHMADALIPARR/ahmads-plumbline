"SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001"
"Read-only inspection of the authenticated existing world. No capability grant or execution."
| agent names index chain outstanding |
agent := Smalltalk at: #Plumbline007User.
names := agent class allInstVarNames.
index := 0.
1 to: names size do: [:i | ((names at: i) asString = 'wormChain') ifTrue: [index := i]].
index = 0 ifTrue: [ObjectMemory quit: 1].
chain := agent instVarAt: index.
(chain verify) ifFalse: [ObjectMemory quit: 1].
outstanding := (agent goals select: [:goal | goal value = false]) size.
Transcript show: 'VORTEX_STATUS epoch=' , agent worldEpoch asString ,
    ' knowledge=' , agent knowledge size asString ,
    ' evidence=' , agent evidence size asString ,
    ' outstanding=' , outstanding asString ,
    ' chain_len=' , chain length asString ,
    ' hash=' , chain lastSeal; cr.
ObjectMemory quit: 0.
