"SNAKLTALK — NATIVE IMAGE RESTORATION CHECK"
"Run in a FRESH process against the saved image:"
"  gst -I vortex-agent-2-epoch-1.im -f snakltalk-restore-check.st < /dev/null"
""
"GST 3.2.5 image semantics (probed, not assumed): loading an image does"
"NOT resume execution after ObjectMemory snapshot:. The image loads as a"
"fresh base state and the -f file runs against it. The subagent's earlier"
"gst -I hang was the interactive REPL waiting on stdin (no -f file and"
"stdin left open); with -f and stdin from /dev/null the run terminates"
"deterministically via ObjectMemory quit: below."
""
"No SNAKLTALK source is modified by this script. It only inspects the"
"restored objects (found via allInstances), exercises the existing"
"public interface, and saves one new checkpoint at the restored epoch."
"Each check prints PASS or FAIL; the summary prints the counts."
"Exit code is 0 only if every check passes."

| counts check chainOf agents agent agent1 outsider civs civ caps capO capS capR capOther agentCap sealed imgBytes imgHash expectedHash hashStream staleCaps staleRejected sealBefore checkpoint2 img2Bytes img2Hash cycleResumed agent3 deadlockDone deadlockGenuine voteRes capO2 capS2 capV2 tallyFor tallyAgainst membersBefore |
counts := Array with: 0 with: 0.
check := [:name :ok |
    ok ifTrue: [ counts at: 1 put: (counts at: 1) + 1. Transcript show: '  PASS  ' , name; cr. ]
       ifFalse: [ counts at: 2 put: (counts at: 2) + 1. Transcript show: '  FAIL  ' , name; cr. ].
].

"wormChain has no public accessor on VortexAgent/VortexCivilization;"
"find its slot by name (allInstVarNames may hold Symbols or Strings)."
chainOf := [:obj |
    | names idx |
    names := obj class allInstVarNames.
    idx := 0.
    1 to: names size do: [:i | ((names at: i) asString = 'wormChain') ifTrue: [ idx := i ] ].
    idx = 0 ifTrue: [ nil ] ifFalse: [ obj instVarAt: idx ].
].

Transcript show: 'SNAKLTALK — native image restoration check'; cr.

"--- 1. Restored objects are present ---"
agents := VortexAgent allInstances.
check value: 'VortexAgent instances = 3' value: (agents size = 3).
agent := agents detect: [:a | a name = 'agent-2'] ifNone: [ nil ].
check value: 'agent-2 found in restored image' value: (agent notNil).
agent1 := agents detect: [:a | a name = 'agent-1'] ifNone: [ nil ].
check value: 'agent-1 found in restored image' value: (agent1 notNil).
outsider := agents detect: [:a | a name = 'outsider'] ifNone: [ nil ].
check value: 'outsider found in restored image' value: (outsider notNil).

"--- 2. Agent identity preserved ---"
check value: 'agent identity agent-2' value: (agent name = 'agent-2').
check value: 'agent worldEpoch = 1 (saved epoch)' value: (agent worldEpoch = 1).
check value: 'agent hat/role preserved' value: ((agent hat = 'test') & (agent role = 'worker')).

"--- 3. Symbolic knowledge, goals, reasoning history preserved ---"
check value: 'agent knowledge size = 2' value: (agent knowledge size = 2).
check value: 'agent goals = 2, outstanding = 0' value: ((agent goals size = 2) & ((agent goals select: [:g | g value = false]) size = 0)).
check value: 'agent evidence size = 2' value: (agent evidence size = 2).
check value: 'agent reasoningTrace non-empty' value: (agent reasoningTrace size > 10).

"--- 4. Government state preserved ---"
civs := VortexCivilization allInstances.
check value: 'VortexCivilization instances = 1' value: (civs size = 1).
civ := civs at: 1.
check value: 'civilization name test-civ' value: (civ name = 'test-civ').
check value: 'civilization members = 2' value: (civ agents size = 2).
check value: 'agent-2 is a member' value: ((civ agents) includes: agent).
check value: 'agent-1 is a member' value: ((civ agents) includes: agent1).
check value: 'outsider is NOT a member' value: (((civ agents) includes: outsider) = false).
check value: 'civilization wormChain verifies' value: ((chainOf value: civ) verify).

"--- 5. Saved image digest matches the trusted checkpoint ---"
imgBytes := SealedImage readImageBytes: 'vortex-agent-2-epoch-1.im'.
imgHash := SHA256 hashBytes: imgBytes.
hashStream := FileStream open: 'expected-image-hash.txt' mode: FileStream read.
expectedHash := hashStream contents.
hashStream close.
check value: 'image hash is 64 hex' value: (imgHash size = 64).
check value: 'recomputed digest equals trusted checkpoint hash' value: (imgHash = expectedHash).
Transcript show: '  restored imageHash=' , imgHash; cr.
sealed := SealedImage allInstances.
check value: 'no stale in-image seal equals the current image hash' value: ((sealed detect: [:s | s hash = imgHash] ifNone: [ nil ]) isNil).

"--- 6. WORM chain continuity preserved ---"
check value: 'agent wormChain verifies' value: ((chainOf value: agent) verify).
check value: 'agent wormChain length > 0' value: (((chainOf value: agent) length) > 0).
check value: 'agent wormChain lastSeal is 64 hex' value: (((chainOf value: agent) lastSeal) size = 64).

"--- 7. Capabilities held at restore ---"
caps := agent capabilities.
check value: 'agent holds 3 caps' value: (caps size = 3).
capO := caps detect: [:c | c name = 'cap-o'] ifNone: [ nil ].
capS := caps detect: [:c | c name = 'cap-s'] ifNone: [ nil ].
capR := caps detect: [:c | c name = 'cap-r'] ifNone: [ nil ].
check value: 'cap-o held' value: (capO notNil).
check value: 'cap-s held' value: (capS notNil).
check value: 'cap-r held' value: (capR notNil).
check value: 'cap-o consumed by cycle 1' value: (capO isConsumed).
check value: 'cap-s consumed by cycle 2' value: (capS isConsumed).
check value: 'cap-r NOT consumed (no cycle used it)' value: ((capR isConsumed) = false).

"--- 8. Stale, transferred and forged capabilities rejected ---"
staleRejected := 0.
([ agent execute: #observe cap: capO. false ] on: Error do: [:ex | staleRejected := staleRejected + 1. true ])
    ifTrue: [ Transcript show: '  stale consumed cap-o rejected'; cr. ].
agentCap := agent1 capabilities detect: [:c | c name = 'cap-observe'] ifNone: [ nil ].
([ agent execute: #observe cap: agentCap. false ] on: Error do: [:ex | staleRejected := staleRejected + 1. true ])
    ifTrue: [ Transcript show: '  transferred cap-observe rejected'; cr. ].
capOther := KernelCap new initialize: 'cap-forged' computeCap: 'sm_80' memoryReq: 1024 kernelSeal: 'kseal'.
([ agent execute: #observe cap: capOther. false ] on: Error do: [:ex | staleRejected := staleRejected + 1. true ])
    ifTrue: [ Transcript show: '  forged ungranted cap rejected'; cr. ].
check value: 'stale/transferred/forged capabilities rejected = 3' value: (staleRejected = 3).

"--- 9. Restore under a new valid world epoch ---"
agent worldEpoch: 2.
check value: 'agent worldEpoch advanced to 2' value: (agent worldEpoch = 2).
"Consolidation: EVERY epoch-1 capability is stale in the new epoch,"
"including the unconsumed cap-r. Revoke all pre-restore caps, then"
"verify the unconsumed one is rejected too."
staleCaps := agent capabilities copy.
staleCaps do: [:c | agent capabilities remove: c ifAbsent: [ ] ].
check value: 'all epoch-1 caps revoked (3 removed)' value: (staleCaps size = 3).
check value: 'agent holds 0 caps after revocation' value: ((agent capabilities size) = 0).
check value: 'unconsumed epoch-1 cap-r rejected after revocation' value: ([ agent execute: #observe cap: capR. false ] on: Error do: [:ex | true ]).
capO2 := KernelCap new initialize: 'cap-o2' computeCap: 'sm_80' memoryReq: 1024 kernelSeal: 'kseal'.
capS2 := KernelCap new initialize: 'cap-s2' computeCap: 'sm_80' memoryReq: 1024 kernelSeal: 'kseal'.
capV2 := KernelCap new initialize: 'cap-v2' computeCap: 'sm_80' memoryReq: 1024 kernelSeal: 'kseal'.
civ grantCapability: capO2 operations: #(#observe) to: agent.
civ grantCapability: capS2 operations: #(#sealState) to: agent.
civ grantCapability: capV2 operations: #(#actVerifyChain) to: agent.
check value: 'fresh epoch-2 caps granted (3 held)' value: ((agent capabilities size = 3) & ((agent capabilities) includes: capV2)).

"--- 10. Resumed execution from the restored state ---"
agent addGoal: #verifyChain.
cycleResumed := agent runInferenceCycle.
check value: 'resumed cycle continues' value: (cycleResumed = #continue).
check value: 'knowledge grew (2 -> 3)' value: (agent knowledge size = 3).
check value: 'evidence grew (2 -> 3)' value: (agent evidence size = 3).
check value: 'resumed goal verifyChain completed' value: (((agent goals select: [:g | g value = false]) size = 0)).

"--- 11. Second image and seal ---"
sealBefore := (chainOf value: agent) lastSeal.
checkpoint2 := agent saveCheckpoint.
check value: 'second checkpoint worldEpoch = 2' value: ((checkpoint2 at: #worldEpoch) = 2).
check value: 'second checkpoint imageHash is 64 hex' value: (((checkpoint2 at: #imageHash) size) = 64).
check value: 'second imageHash differs from image 1' value: (((checkpoint2 at: #imageHash) = imgHash) = false).
check value: 'second checkpoint previousSeal links the chain' value: ((checkpoint2 at: #previousSeal) = sealBefore).
check value: 'second checkpoint outstandingGoals = 0' value: ((checkpoint2 at: #outstandingGoals) = 0).
img2Bytes := SealedImage readImageBytes: 'vortex-agent-2-epoch-2.im'.
img2Hash := SHA256 hashBytes: img2Bytes.
check value: 'epoch-2 image digest equals second seal' value: (img2Hash = (checkpoint2 at: #imageHash)).
Transcript show: '  second imageHash=' , img2Hash; cr.
check value: 'agent wormChain verifies after second checkpoint' value: ((chainOf value: agent) verify).

"--- 12. Completed goals vs genuine deadlock ---"
deadlockDone := agent runInferenceCycle.
check value: 'cycle with no pending goals completes' value: (deadlockDone = #completed).
check value: 'completed has 0 outstanding goals' value: (((agent goals select: [:g | g value = false]) size) = 0).
agent3 := VortexAgent new initialize: 'agent-3' hat: 'test' role: 'worker'.
civ addAgent: agent3.
agent3 addGoal: #observe.
deadlockGenuine := agent3 runInferenceCycle.
check value: 'agent with goal but no capability deadlocks (genuine)' value: (deadlockGenuine = #deadlock).
check value: 'genuine deadlock has 1 outstanding goal' value: (((agent3 goals select: [:g | g value = false]) size) = 1).
check value: 'completed and deadlock are distinct verdicts' value: ((deadlockDone = #completed) & (deadlockGenuine = #deadlock)).

"--- 13. Government still functions after restore ---"
"Eligibility: a member with no authorizing capability votes against."
check value: 'member without capability votes against' value: ((agent3 vote: #observe) = #against).
"Membership and one-vote-per-member: the tally total must equal the"
"member count (each member votes exactly once)."
tallyFor := (civ agents collect: [:a | a vote: #observe]) count: [:v | v = #for].
tallyAgainst := (civ agents collect: [:a | a vote: #observe]) count: [:v | v = #against].
check value: 'vote tally total equals member count' value: ((tallyFor + tallyAgainst) = (civ agents size)).
check value: 'vote tally is 2 for, 1 against' value: ((tallyFor = 2) & (tallyAgainst = 1)).
"Uniqueness gap (supplied code): VortexCivilization>>addAgent: has no"
"duplicate check, so adding agent-2 a second time counts it twice."
"This check documents the gap; it is expected to FAIL until the"
"supplied addAgent: is corrected (out of scope here — the original"
"must not be rewritten). The failure is a finding, not a restore"
"failure: the restored state itself is verified by the checks above."
membersBefore := civ agents size.
civ addAgent: agent.
check value: 'duplicate addAgent: rejected (vote uniqueness)' value: ((civ agents size) = membersBefore).
voteRes := civ vote: #observe.
check value: 'civilization vote still decides' value: (voteRes = true).
check value: 'civilization wormChain verifies after vote' value: ((chainOf value: civ) verify).

Transcript show: 'RESTORE_CHECKS: ' , (counts at: 1) asString , '/' , ((counts at: 1) + (counts at: 2)) asString; cr.
(counts at: 2) = 0 ifTrue: [ Transcript show: '== restore: DONE =='; cr. ] ifFalse: [ Transcript show: '== restore: FAILURES =='; cr. ].
ObjectMemory quit: ((counts at: 2) = 0 ifTrue: [ 0 ] ifFalse: [ 1 ]).
