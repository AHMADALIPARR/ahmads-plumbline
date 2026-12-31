"SPDX-License-Identifier: AGPL-3.0-only"
| agent checks ensure known evidence goals trace message expected |
checks := 0.
ensure := [:condition :label |
    condition ifFalse: [
        Transcript show: 'WORLD FAIL ' , label; cr.
        ObjectMemory quit: 1 ].
    checks := checks + 1.
    Transcript show: 'WORLD PASS ' , label; cr ].
agent := VortexAgent allInstances detect: [:a | a name = 'agent-2'] ifNone: [ nil ].
ensure value: (agent notNil) value: 'agent-2 identity'.
ensure value: (agent worldEpoch = 1) value: 'agent-2 saved epoch'.
known := agent knowledge.
evidence := agent evidence.
goals := agent goals.
trace := agent reasoningTrace.
ensure value: (known size = 2) value: 'two knowledge records'.
ensure value: (evidence size = 2) value: 'two evidence records'.
ensure value: (goals size = 2) value: 'two goals'.
1 to: 2 do: [:i |
    message := (#(#observe #sealState) at: i).
    ensure value: (((evidence at: i) at: #message) = message) value: ('evidence message ' , message asString).
    ensure value: (((evidence at: i) at: #epoch) = 1) value: ('evidence epoch ' , message asString).
    expected := message asString , '=' , ((evidence at: i) at: #result).
    message = #observe ifTrue: [ expected = 'observe=0' ifFalse: [ ObjectMemory quit: 1 ] ].
    message = #sealState ifTrue: [
        | digest | digest := ((evidence at: i) at: #result).
        ((digest size = 64) and: [ digest allSatisfy: [:digit | '0123456789abcdef' includes: digit] ]) ifFalse: [ ObjectMemory quit: 1 ] ].
    Transcript show: 'WORLD_RECORD ' , expected; cr.
    ensure value: ((known at: i) = expected) value: ('knowledge/result relation ' , message asString).
    ensure value: (((goals at: i) key = message) and: [(goals at: i) value = true]) value: ('completed goal ' , message asString).
    ensure value: (trace includes: ('EVIDENCE ' , message asString)) value: ('trace evidence ' , message asString).
].
Transcript show: 'WORLD_KNOWLEDGE_CHECKS=' , checks asString; cr.
ObjectMemory quit: 0.
