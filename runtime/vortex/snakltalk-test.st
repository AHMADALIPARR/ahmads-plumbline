"SNAKLTALK — VORTEX TEST SCRIPT"
"Load snakltalk.st, then snakltalk-vortex.st, then this file."
"Run under GNU Smalltalk: gst snakltalk.st snakltalk-vortex.st snakltalk-test.st"
"Each check prints PASS or FAIL; the summary prints the counts."
"Exit code is 0 only if every check passes."

| counts check t chain s1 s2 s3 tampered civ agent cap otherCap outsider a b mm a2 t2 verdict wrongSeal agent2 capO capS capR cycle1 cycle2 checkpoint mmCap |
"Counts live in an Array, not in do-it temps: under GST 3.2.5 a block"
"that assigns to a captured temp stops persisting the assignment"
"after the SHA256 + WormChain workload (repro: temp counters freeze"
"at 14 after check 15, while the holder counts all 15). The block"
"mutates the Array object, never assigning the temp."
counts := Array with: 0 with: 0.
check := [:name :ok |
    ok ifTrue: [ counts at: 1 put: (counts at: 1) + 1. Transcript show: '  PASS  ' , name; cr. ]
       ifFalse: [ counts at: 2 put: (counts at: 2) + 1. Transcript show: '  FAIL  ' , name; cr. ].
].

Transcript show: 'SNAKLTALK — vortex corrections test'; cr.

"--- 1. SHA256 standard vectors ---"
check value: 'SHA256 empty' value: ((SHA256 hash: '') = 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855').
check value: 'SHA256 abc' value: ((SHA256 hash: 'abc') = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad').
check value: 'SHA256 abc is 64 hex' value: ((SHA256 hash: 'abc') size = 64).

"--- 2. Tensor seal agrees with the Haskell side ---"
t := Tensor new initialize: #(2 3) dtype: 'f32'.
check value: 'Tensor seal = SHA256([2,3]|f32) = 4b101ed0...' value: (t seal = '4b101ed0b5f90c982f0a3f988e87bf4d273f8202d3b113377725ead29cc3bede').
check value: 'Tensor size = 6' value: (t size = 6).
check value: 'Tensor not consumed at alloc' value: (t isConsumed = false).

"--- 3. WormChain: append, verify, tamper ---"
chain := WormChain new.
s1 := chain append: 'matmul' payload: 'a[2,3]x b[3,4]'.
s2 := chain append: 'seal' payload: 'tensor-a'.
s3 := chain append: 'weird label' payload: 'payload with spaces | and a fake seal inside'.
check value: 'WormChain length = 3' value: (chain length = 3).
check value: 'WormChain lastSeal = third seal' value: (chain lastSeal = s3).
check value: 'WormChain verify untampered' value: chain verify.
tampered := false.
[ | event |
  event := (chain instVarAt: 1) at: 2.
  event at: #payload put: 'TAMPERED'.
  tampered := chain verify not.
] on: Error do: [:ex | tampered := false ].
check value: 'WormChain verify rejects tampered payload' value: tampered.

"--- 4. Capability authorization ---"
civ := VortexCivilization new initialize: 'test-civ'.
agent := VortexAgent new initialize: 'agent-1' hat: 'test' role: 'worker'.
civ addAgent: agent.
cap := KernelCap new initialize: 'cap-observe' computeCap: 'sm_80' memoryReq: 1024 kernelSeal: 'kseal'.
civ grantCapability: cap operations: #(#observe) to: agent.
check value: 'cap authorizes observe' value: (cap authorizes: #observe).
check value: 'cap does not authorize sealState' value: ((cap authorizes: #sealState) = false).
check value: 'execute observe with authorized cap' value: ([ agent execute: #observe cap: cap. true ] on: Error do: [:ex | false ]).
check value: 'execute sealState with unauthorized cap rejected' value: ([ agent execute: #sealState cap: cap. false ] on: Error do: [:ex | true ]).
otherCap := KernelCap new initialize: 'cap-other' computeCap: 'sm_80' memoryReq: 1024 kernelSeal: 'kseal'.
check value: 'execute with cap the agent does not hold rejected' value: ([ agent execute: #observe cap: otherCap. false ] on: Error do: [:ex | true ]).

"--- 5. Self-grant rejected ---"
check value: 'addCapability: by the agent itself rejected' value: ([ agent addCapability: otherCap. false ] on: Error do: [:ex | true ]).
check value: 'grant with disallowed operation rejected' value: ([ civ grantCapability: otherCap operations: #(#grantSelf) to: agent. false ] on: Error do: [:ex | true ]).
outsider := VortexAgent new initialize: 'outsider' hat: 'test' role: 'worker'.
check value: 'grant to non-member rejected' value: ([ civ grantCapability: otherCap operations: #(#observe) to: outsider. false ] on: Error do: [:ex | true ]).

"--- 6. Vote ---"
check value: 'vote for authorized proposal' value: ((agent vote: #observe) = #for).
check value: 'vote against unauthorized proposal' value: ((agent vote: #sealState) = #against).
check value: 'civilization vote collects agent votes' value: ([ civ vote: #observe. true ] on: Error do: [:ex | false ]).

"--- 7. TensorOps: matmul guard + seal round-trip ---"
mmCap := KernelCap new initialize: 'cap-mm' computeCap: 'sm_80' memoryReq: 1024 kernelSeal: 'kseal'.
a := Tensor new initialize: #(2 3) dtype: 'f32'.
b := Tensor new initialize: #(3 4) dtype: 'f32'.
mm := TensorOps matmul: mmCap a: a b: b.
check value: 'matmul [2,3]x[3,4] -> [2,4]' value: (mm shape = #(2 4)).
a2 := Tensor new initialize: #(2 3) dtype: 'f32'.
check value: 'matmul incompatible inner dims rejected' value: ([ TensorOps matmul: mmCap a: a2 b: a2. false ] on: Error do: [:ex | true ]).
t2 := Tensor new initialize: #(2 3) dtype: 'f32'.
verdict := TensorOps sealTensor: t2.
check value: 'sealTensor returns evidence' value: (verdict type = #evidence).
check value: 'verifySeal accepts the real seal' value: (TensorOps verifySeal: t2 expected: verdict value).
wrongSeal := Seal new initialize: '0000000000000000000000000000000000000000000000000000000000000000' steps: 6 artifact: 'x' timestamp: 't' signature: 's'.
check value: 'verifySeal rejects a forged seal' value: ((TensorOps verifySeal: t2 expected: wrongSeal) = false).

"--- 8. Inference cycle + checkpoint ---"
agent2 := VortexAgent new initialize: 'agent-2' hat: 'test' role: 'worker'.
civ addAgent: agent2.
capO := KernelCap new initialize: 'cap-o' computeCap: 'sm_80' memoryReq: 1024 kernelSeal: 'kseal'.
capS := KernelCap new initialize: 'cap-s' computeCap: 'sm_80' memoryReq: 1024 kernelSeal: 'kseal'.
capR := KernelCap new initialize: 'cap-r' computeCap: 'sm_80' memoryReq: 1024 kernelSeal: 'kseal'.
civ grantCapability: capO operations: #(#observe) to: agent2.
civ grantCapability: capS operations: #(#sealState) to: agent2.
civ grantCapability: capR operations: #(#reportStatus) to: agent2.
agent2 addGoal: #observe.
agent2 addGoal: #sealState.
cycle1 := agent2 runInferenceCycle.
check value: 'inference cycle 1 continues' value: (cycle1 = #continue).
cycle2 := agent2 runInferenceCycle.
check value: 'inference cycle 2 continues' value: (cycle2 = #continue).
check value: 'inference cycle 3 completes (goals exhausted)' value: ((agent2 runInferenceCycle) = #completed).
checkpoint := agent2 saveCheckpoint.
check value: 'checkpoint has worldImage' value: ((checkpoint at: #worldImage) = 'vortex-agent-2-epoch-1.im').
check value: 'checkpoint imageHash is 64 hex' value: ((checkpoint at: #imageHash) size = 64).
check value: 'checkpoint agentIdentity' value: ((checkpoint at: #agentIdentity) = 'agent-2').
check value: 'checkpoint worldEpoch = 1' value: ((checkpoint at: #worldEpoch) = 1).
check value: 'checkpoint outstandingGoals = 0' value: ((checkpoint at: #outstandingGoals) = 0).
check value: 'checkpoint outstandingDebt = 156' value: ((checkpoint at: #outstandingDebt) = 156).
check value: 'checkpoint previousSeal is 64 hex' value: ((checkpoint at: #previousSeal) size = 64).
check value: 'checkpoint reasoningTrace non-empty' value: ((checkpoint at: #reasoningTrace) size > 0).
check value: 'checkpoint executionEvidence non-empty' value: ((checkpoint at: #executionEvidence) size > 0).

Transcript show: 'SNAKLTALK_CHECKS: ' , (counts at: 1) asString , '/' , ((counts at: 1) + (counts at: 2)) asString; cr.
(counts at: 2) = 0 ifTrue: [ Transcript show: '== snakltalk test: DONE =='; cr. ] ifFalse: [ Transcript show: '== snakltalk test: FAILURES =='; cr. ].
ObjectMemory quit: ((counts at: 2) = 0 ifTrue: [ 0 ] ifFalse: [ 1 ]).
