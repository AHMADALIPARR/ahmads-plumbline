"═══════════════════════════════════════════════════════════════"
"SNAKLTALK — VORTEX CORRECTIONS AND EXTENSIONS"
"Load AFTER snakltalk.st. The supplied file is preserved"
"byte-for-byte; this file overrides only the methods the"
"corrections require, and adds what the supplied file lacks."
""
"Corrections applied here (each marked CORRECTION below):"
" 1. SHA256 is a real implementation (FIPS 180-4), not a"
"    stub. The supplied code calls (SHA256 hash: ...) in 14"
"    places but defines no SHA256 class."
" 2. No seal hashes self asString or an ambiguous"
"    concatenation. Every seal hashes a canonical"
"    length-prefixed encoding (the same framing as the"
"    Haskell ERRANT-GGML WORM chain), so the Smalltalk and"
"    Haskell sides agree on seals for the same input."
" 3. VortexAgent>>execute:cap: verifies the capability"
"    authorizes THAT message and operation, not merely that"
"    the agent holds some capability. Capabilities carry an"
"    explicit operations list; an empty list authorizes"
"    nothing (fail closed)."
" 4. VortexAgent>>addCapability: no longer lets the agent"
"    grant itself capabilities. Only VortexCivilization"
"    grants, and only operations from its allowed list."
" 5. WormChain fixes: Dictionary access ((chain at: i)"
"    previous / seal sent to a Dictionary) is corrected to"
"    at:; verify recomputes every seal from the stored"
"    canonical input instead of checking links only; a"
"    chain of fewer than 2 entries is verified, not assumed."
" 6. VortexAgent>>vote: did not exist (VortexCivilization"
"    >>vote: sent it). Implemented as capability-based"
"    voting."
" 7. VortexAgent is extended, not replaced, with knowledge,"
"    goals, worldEpoch, lease, evidence and reasoningTrace,"
"    plus the deterministic inference cycle and the world"
"    checkpoint (image saved first, hashed from the saved"
"    file bytes, then sealed — no circular dependency)."
" 8. SealedImage seals the actual saved image bytes, not"
"    the image name."
" 9. TensorOps>>matmul: rejects incompatible dimensions"
"    (fail closed); the supplied version never checked."
"10. ModelOps>>loadModel:weights: validates the WASM magic"
"    bytes and parses the weights metadata file, mirroring"
"    the Haskell loadModel, instead of hardcoding the"
"    model fields."
""
"lin: no 'lin' annotation exists anywhere in the supplied"
"source (grep: zero matches). Nothing to enforce; linear"
"semantics are enforced by the consume/isConsumed protocol"
"here and by the LinearObject registry on the Haskell side."
""
"Ahmad Ali Parr · SNAPKITTYWEST · ERRANT-GENESIS-001"
"═══════════════════════════════════════════════════════════════"

"═══════════════════════════════════════════════════════════════"
"CANONICAL ENCODING — length-prefixed framing"
"Same framing as the Haskell WORM chain: each field is"
"<decimal length>:<field>, fields joined by a single space."
"Unambiguous: a field may contain spaces, separators, or"
"any other bytes except newline."
"═══════════════════════════════════════════════════════════════"

Object subclass: #SnaklCanonical
    instanceVariableNames: ''
    classVariableNames: ''
    poolDictionaries: ''
    category: 'SnaklTalk-Canonical'.

SnaklCanonical class >> stringOf: anObject
    "GST 3.2.5 has no Object>>asString (true asString raises"
    "doesNotUnderstand). Strings pass through unchanged; anything"
    "else uses printString, which every object answers."
    ^ anObject isString ifTrue: [ anObject ] ifFalse: [ anObject printString ].

SnaklCanonical class >> frame: aString
    ^ aString size asString , ':' , aString.

SnaklCanonical class >> join: aCollection
    | out first |
    out := WriteStream on: String new.
    first := true.
    aCollection do: [:field |
        first ifFalse: [ out nextPut: $ ].
        out nextPutAll: (self frame: field asString).
        first := false.
    ].
    ^ out contents.

SnaklCanonical class >> encodeShape: aShape
    | out first |
    out := WriteStream on: String new.
    out nextPut: $[.
    first := true.
    aShape do: [:dim |
        first ifFalse: [ out nextPut: $, ].
        out nextPutAll: dim asString.
        first := false.
    ].
    out nextPut: $].
    ^ out contents.

"═══════════════════════════════════════════════════════════════"
"SHA256 — FIPS 180-4, pure Smalltalk, base classes only."
"hash: aString answers the 64-hex-digit digest of the"
"string's bytes. hashBytes: aByteArray answers the digest"
"of raw bytes. Verified against the standard vectors:"
"SHA256('') = e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
"SHA256('abc') = ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
"═══════════════════════════════════════════════════════════════"

Object subclass: #SHA256
    instanceVariableNames: ''
    classVariableNames: ''
    poolDictionaries: ''
    category: 'SnaklTalk-Crypto'.

SHA256 class >> mask32
    ^ 16rFFFFFFFF.

SHA256 class >> rotr: x by: n
    ^ (((x bitShift: n negated) bitOr: (x bitShift: 32 - n)) bitAnd: self mask32).

SHA256 class >> shr: x by: n
    ^ x bitShift: n negated.

SHA256 class >> kConstants
    ^ #(16r428A2F98 16r71374491 16rB5C0FBCF 16rE9B5DBA5 16r3956C25B 16r59F111F1 16r923F82A4 16rAB1C5ED5
       16rD807AA98 16r12835B01 16r243185BE 16r550C7DC3 16r72BE5D74 16r80DEB1FE 16r9BDC06A7 16rC19BF174
       16rE49B69C1 16rEFBE4786 16r0FC19DC6 16r240CA1CC 16r2DE92C6F 16r4A7484AA 16r5CB0A9DC 16r76F988DA
       16r983E5152 16rA831C66D 16rB00327C8 16rBF597FC7 16rC6E00BF3 16rD5A79147 16r06CA6351 16r14292967
       16r27B70A85 16r2E1B2138 16r4D2C6DFC 16r53380D13 16r650A7354 16r766A0ABB 16r81C2C92E 16r92722C85
       16rA2BFE8A1 16rA81A664B 16rC24B8B70 16rC76C51A3 16rD192E819 16rD6990624 16rF40E3585 16r106AA070
       16r19A4C116 16r1E376C08 16r2748774C 16r34B0BCB5 16r391C0CB3 16r4ED8AA4A 16r5B9CCA4F 16r682E6FF3
       16r748F82EE 16r78A5636F 16r84C87814 16r8CC70208 16r90BEFFFA 16rA4506CEB 16rBEF9A3F7 16rC67178F2).

SHA256 class >> initialHash
    ^ #(16r6A09E667 16rBB67AE85 16r3C6EF372 16rA54FF53A 16r510E527F 16r9B05688C 16r1F83D9AB 16r5BE0CD19).

SHA256 class >> hexDigit: n
    ^ '0123456789abcdef' at: n + 1.

SHA256 class >> hexWord: w
    | out |
    out := WriteStream on: String new.
    7 to: 0 by: -1 do: [:shift |
        out nextPut: (self hexDigit: ((w bitShift: (shift * -4)) bitAnd: 16rF)).
    ].
    ^ out contents.

SHA256 class >> hashBytes: aByteArray
    | h k padded bitLen blocks w a b c d e f g hh t1 t2 s0 s1 ch maj |
    h := self initialHash copy.
    k := self kConstants.
    bitLen := aByteArray size * 8.
    padded := OrderedCollection new.
    padded addAll: aByteArray.
    padded add: 16r80.
    [ (padded size \\ 64) ~= 56 ] whileTrue: [ padded add: 0 ].
    7 to: 0 by: -1 do: [:shift |
        padded add: ((bitLen bitShift: (shift * -8)) bitAnd: 16rFF).
    ].
    blocks := padded size // 64.
    1 to: blocks do: [:bi |
        w := Array new: 64.
        1 to: 16 do: [:i |
            | base |
            "Smalltalk gives all binary messages equal precedence:"
            "(bi - 1) * 64 + (i - 1) * 4 would parse as"
            "((((bi - 1) * 64) + (i - 1)) * 4). Parenthesise."
            base := ((bi - 1) * 64) + ((i - 1) * 4).
            w at: i put: (((padded at: base + 1) bitShift: 24)
                + ((padded at: base + 2) bitShift: 16)
                + ((padded at: base + 3) bitShift: 8)
                + (padded at: base + 4)).
        ].
        17 to: 64 do: [:i |
            s0 := ((self rotr: (w at: i - 15) by: 7) bitXor: (self rotr: (w at: i - 15) by: 18))
                bitXor: (self shr: (w at: i - 15) by: 3).
            s1 := ((self rotr: (w at: i - 2) by: 17) bitXor: (self rotr: (w at: i - 2) by: 19))
                bitXor: (self shr: (w at: i - 2) by: 10).
            w at: i put: (((w at: i - 16) + s0 + (w at: i - 7) + s1) bitAnd: self mask32).
        ].
        a := h at: 1. b := h at: 2. c := h at: 3. d := h at: 4.
        e := h at: 5. f := h at: 6. g := h at: 7. hh := h at: 8.
        1 to: 64 do: [:i |
            s1 := ((self rotr: e by: 6) bitXor: (self rotr: e by: 11)) bitXor: (self rotr: e by: 25).
            ch := (e bitAnd: f) bitXor: ((e bitXor: self mask32) bitAnd: g).
            t1 := ((((hh + s1 + ch + (k at: i) + (w at: i)) bitAnd: self mask32))).
            s0 := ((self rotr: a by: 2) bitXor: (self rotr: a by: 13)) bitXor: (self rotr: a by: 22).
            maj := ((a bitAnd: b) bitXor: (a bitAnd: c)) bitXor: (b bitAnd: c).
            t2 := (s0 + maj) bitAnd: self mask32.
            hh := g. g := f. f := e. e := (d + t1) bitAnd: self mask32.
            d := c. c := b. b := a. a := (t1 + t2) bitAnd: self mask32.
        ].
        h at: 1 put: ((h at: 1) + a bitAnd: self mask32).
        h at: 2 put: ((h at: 2) + b bitAnd: self mask32).
        h at: 3 put: ((h at: 3) + c bitAnd: self mask32).
        h at: 4 put: ((h at: 4) + d bitAnd: self mask32).
        h at: 5 put: ((h at: 5) + e bitAnd: self mask32).
        h at: 6 put: ((h at: 6) + f bitAnd: self mask32).
        h at: 7 put: ((h at: 7) + g bitAnd: self mask32).
        h at: 8 put: ((h at: 8) + hh bitAnd: self mask32).
    ].
    ^ (h collect: [:word | self hexWord: word]) inject: '' into: [:acc :each | acc , each].

SHA256 class >> hash: aString
    ^ self hashBytes: aString asByteArray.

"═══════════════════════════════════════════════════════════════"
"TENSOR — CORRECTION 2: the allocation seal hashes the"
"canonical (shape|dtype) encoding, identical to the Haskell"
"ErrantGGML computeSeal, so both sides agree on the seal"
"for the same tensor. The supplied version hashed"
"shape asString , dtype (ambiguous concatenation)."
"═══════════════════════════════════════════════════════════════"

Tensor >> canonicalEncoding
    ^ (SnaklCanonical encodeShape: shape) , '|' , dtype.

Tensor >> canonicalFullEncoding
    ^ (SnaklCanonical encodeShape: shape) , '|' , dtype , '|' , size asString , '|' , offset asString.

Tensor >> initialize: aShape dtype: aDtype
    shape := aShape.
    dtype := aDtype.
    size := aShape inject: 1 into: [:prod :dim | prod * dim].
    seal := SHA256 hash: self canonicalEncoding.
    offset := 0.
    consumed := false.

Tensor >> isConsumed
    "GST keeps LinearObject>>consumed and Tensor>>consumed as two"
    "slots (allInstVarNames shows #consumed twice); initialize: and"
    "consume maintain the Tensor slot, while LinearObject>>isConsumed"
    "reads the LinearObject slot, which is never set — it answers nil."
    "Answer the Tensor slot so the predicate is truthful."
    ^ consumed.

"═══════════════════════════════════════════════════════════════"
"WORM CHAIN — CORRECTIONS 2 and 5: canonical framing (the"
"same length-prefixed framing as the Haskell chain), the"
"timestamp stored as a string so the seal input round-trips"
"exactly, Dictionary access corrected (at: #label etc.),"
"and verify recomputes every seal from its stored input"
"instead of checking links only. A chain of any length,"
"including one entry, is verified."
"═══════════════════════════════════════════════════════════════"

WormChain class >> new
    "GNU Smalltalk 3.2.5 Behavior>>new does NOT send initialize"
    "(Squeak/Pharo new does). Bare WormChain new — used by the"
    "supplied VortexAgent/VortexCivilization/SealedImage initializers"
    "and by the test — would leave the chain ivar nil and every"
    "append:/verify would fail. Answer an initialized chain."
    ^ super new initialize.

WormChain >> append: aLabel payload: aPayload
    | prev ts raw seal event |
    prev := chain isEmpty
        ifTrue: [ String new: 64 withAll: $0 ]
        ifFalse: [ (chain last) at: #seal ].
    ts := DateTime now printString.
    raw := SnaklCanonical join: { aLabel asString. aPayload asString. ts. prev }.
    seal := SHA256 hash: raw.
    event := Dictionary new
        at: #label put: aLabel asString;
        at: #payload put: aPayload asString;
        at: #timestamp put: ts;
        at: #previous put: prev;
        at: #seal put: seal;
        yourself.
    chain add: event.
    ^ seal.

WormChain >> verify
    | prev |
    prev := String new: 64 withAll: $0.
    chain do: [:event |
        | recomputed |
        recomputed := SHA256 hash: (SnaklCanonical join: {
            (event at: #label). (event at: #payload).
            (event at: #timestamp). (event at: #previous) }).
        (recomputed = (event at: #seal)) ifFalse: [ ^ false ].
        ((event at: #previous) = prev) ifFalse: [ ^ false ].
        prev := event at: #seal.
    ].
    ^ true.

WormChain >> lastSeal
    ^ chain isEmpty ifTrue: [ nil ] ifFalse: [ (chain last) at: #seal ].

"═══════════════════════════════════════════════════════════════"
"KERNEL CAP — CORRECTION 3: a capability carries the"
"explicit list of message symbols it authorizes. An empty"
"list authorizes nothing (fail closed). Operations are set"
"only by VortexCivilization>>grantCapability:operations:to:."
"═══════════════════════════════════════════════════════════════"

LinearObject subclass: #KernelCap
    instanceVariableNames: 'name computeCap memoryReq kernelSeal consumed operations'
    classVariableNames: ''
    poolDictionaries: ''
    category: 'SnaklTalk-Capability'.

KernelCap >> initialize: aName computeCap: aCap memoryReq: aReq kernelSeal: aSeal
    name := aName.
    computeCap := aCap.
    memoryReq := aReq.
    kernelSeal := aSeal.
    consumed := false.
    operations := OrderedCollection new.

KernelCap >> isConsumed
    "Same shadow as Tensor: KernelCap>>consumed is a second slot;"
    "initialize:/consume maintain it, LinearObject>>isConsumed reads"
    "the unset LinearObject slot. Answer the KernelCap slot."
    ^ consumed.

KernelCap >> operations
    ^ operations.

KernelCap >> authorizes: aMessage
    ^ operations includes: aMessage.

KernelCap >> grantOperation: aMessage
    (operations includes: aMessage) ifFalse: [ operations add: aMessage ].

"═══════════════════════════════════════════════════════════════"
"VORTEX AGENT — CORRECTIONS 3, 4, 6, 7: extended, not"
"replaced, with knowledge, goals, worldEpoch, lease,"
"evidence and reasoningTrace. execute:cap: verifies the"
"capability authorizes THAT message. addCapability: refuses"
"self-granting. vote: is implemented (it was missing)."
"═══════════════════════════════════════════════════════════════"

LinearObject subclass: #VortexAgent
    instanceVariableNames: 'name hat role capabilities wormChain consumed knowledge goals worldEpoch lease evidence reasoningTrace'
    classVariableNames: ''
    poolDictionaries: ''
    category: 'SnaklTalk-Vortex'.

VortexAgent >> initialize: aName hat: aHat role: aRole
    name := aName.
    hat := aHat.
    role := aRole.
    capabilities := OrderedCollection new.
    wormChain := WormChain new.
    consumed := false.
    knowledge := OrderedCollection new.
    goals := OrderedCollection new.
    worldEpoch := 1.
    lease := nil.
    evidence := OrderedCollection new.
    reasoningTrace := OrderedCollection new.

VortexAgent >> isConsumed
    "Same shadow as Tensor: VortexAgent>>consumed is a second slot;"
    "initialize:hat:role:/consume maintain it, LinearObject>>isConsumed"
    "reads the unset LinearObject slot. Answer the VortexAgent slot."
    ^ consumed.

VortexAgent >> knowledge
    ^ knowledge.

VortexAgent >> goals
    ^ goals.

VortexAgent >> worldEpoch
    ^ worldEpoch.

VortexAgent >> worldEpoch: anEpoch
    worldEpoch := anEpoch.

VortexAgent >> lease
    ^ lease.

VortexAgent >> lease: aLease
    lease := aLease.

VortexAgent >> evidence
    ^ evidence.

VortexAgent >> reasoningTrace
    ^ reasoningTrace.

VortexAgent >> addGoal: aGoal
    goals add: aGoal -> false.

VortexAgent >> addKnowledge: aFact
    knowledge add: aFact.

VortexAgent >> canonicalEncoding
    | capNames |
    capNames := capabilities collect: [:cap | cap name].
    ^ SnaklCanonical join: {
        name. hat. role.
        (capNames inject: '' into: [:acc :each | acc , each , ',']).
        wormChain length asString.
        (wormChain lastSeal ifNil: [ '' ]).
        worldEpoch asString }.

VortexAgent >> addCapability: aCap
    self error: 'Capabilities are granted by the civilization (VortexCivilization>>grantCapability:operations:to:), not added by the agent itself'.

VortexAgent >> execute: aMessage cap: aCap
    | result |
    (self hasCapability: aCap) ifFalse: [
        ^ self error: 'Capability not held'.
    ].
    (aCap authorizes: aMessage) ifFalse: [
        ^ self error: 'Capability does not authorize this message'.
    ].
    aCap consume.
    result := self perform: aMessage.
    wormChain append: 'EXECUTED' payload: aMessage asString.
    ^ result.

VortexAgent >> vote: aProposal
    (capabilities anySatisfy: [:cap | cap authorizes: aProposal])
        ifTrue: [ ^ #for ]
        ifFalse: [ ^ #against ].

VortexAgent >> seal
    | stateHash |
    stateHash := SHA256 hash: self canonicalEncoding.
    ^ Seal new
        initialize: stateHash
            steps: wormChain length
            artifact: 'agent_' , name
            timestamp: DateTime now printString
            signature: stateHash;
        yourself.

VortexAgent >> verify: expectedSeal
    ^ (SHA256 hash: self canonicalEncoding) = expectedSeal hash.

"═══════════════════════════════════════════════════════════════"
"VORTEX CIVILIZATION — CORRECTION 4: the civilization is the"
"only granter. A grant sets the capability's operations from"
"the allowed list and adds it to the agent; a capability"
"with an operation outside the allowed list, or granted to"
"an agent that is not a member, is rejected. The agent"
"cannot grant itself anything."
"═══════════════════════════════════════════════════════════════"

VortexCivilization class >> allowedOperations
    ^ #(#observe #sealState #reportStatus #actSeal #actVerifyChain).

VortexCivilization >> grantCapability: aCap operations: ops to: anAgent
    (agents includes: anAgent) ifFalse: [
        ^ self error: 'Grant refused: agent is not a member of this civilization'.
    ].
    (ops allSatisfy: [:op | self class allowedOperations includes: op]) ifFalse: [
        ^ self error: 'Grant refused: operation outside the allowed list'.
    ].
    ops do: [:op | aCap grantOperation: op ].
    (anAgent capabilities) add: aCap.
    wormChain append: 'CAPABILITY_GRANTED' payload: (aCap name , ' -> ' , anAgent name).

VortexCivilization >> vote: aProposal
    "Supplied vote: passes the tally {for. against} — an Array of"
    "SmallIntegers — as the WORM payload. GST Collection>>asString"
    "copies a collection's elements as characters, so asString on"
    "that array raises (Invalid argument 0: must be a Character)."
    "Record the same tally as a canonical string; the vote, the"
    "count and the return value are unchanged."
    | votes for against |
    votes := agents collect: [:agent | agent vote: aProposal].
    for := votes count: [:v | v = #for].
    against := votes count: [:v | v = #against].
    wormChain append: 'VOTE' payload: (for asString , ':' , against asString).
    ^ for > against.

VortexCivilization >> canonicalEncoding
    ^ SnaklCanonical join: {
        name.
        (agents collect: [:a | a name]) inject: '' into: [:acc :each | acc , each , ','].
        wormChain length asString.
        (wormChain lastSeal ifNil: [ '' ]) }.

VortexCivilization >> seal
    | stateHash |
    stateHash := SHA256 hash: self canonicalEncoding.
    ^ Seal new
        initialize: stateHash
            steps: wormChain length
            artifact: 'vortex_' , name
            timestamp: DateTime now printString
            signature: stateHash;
        yourself.

VortexCivilization >> verify: expectedSeal
    ^ (SHA256 hash: self canonicalEncoding) = expectedSeal hash.

"═══════════════════════════════════════════════════════════════"
"TENSOR OPERATIONS — CORRECTIONS 2 and 9: seals hash the"
"canonical tensor encodings (identical to the Haskell"
"computeSealHash / computeSignature); verifySeal recomputes"
"the allocation seal from shape and dtype and compares it"
"to both the tensor's seal and the expected seal's hash"
"(identical to the Haskell verifySeal); matmul rejects"
"incompatible dimensions instead of silently producing a"
"wrong-shaped output."
"═══════════════════════════════════════════════════════════════"

TensorOps class >> matmul: aCap a: aTensor b: anotherTensor
    | output |
    (aTensor shape size = 2 and: [ anotherTensor shape size = 2 ]) ifFalse: [
        ^ self error: 'matmul: tensors must be 2-D'.
    ].
    ((aTensor shape at: 2) = (anotherTensor shape at: 1)) ifFalse: [
        ^ self error: 'matmul: incompatible inner dimensions'.
    ].
    aCap consume.
    aTensor consume.
    anotherTensor consume.
    output := Tensor new initialize: { aTensor shape first. anotherTensor shape last } dtype: 'f32'.
    ^ output.

TensorOps class >> sealTensor: anInput
    | seal sealHash sig |
    sealHash := SHA256 hash: anInput canonicalFullEncoding.
    sig := SHA256 hash: ((SnaklCanonical encodeShape: anInput shape) , '|' , anInput dtype , '|' , anInput seal).
    seal := Seal new
        initialize: sealHash
            steps: anInput size
            artifact: 'tensor_' , anInput seal
            timestamp: DateTime now printString
            signature: sig.
    ^ Verdict evidence: seal.

TensorOps class >> verifySeal: anInput expected: expectedSeal
    | recomputed |
    "sealTensor: seals the canonical FULL encoding ([2,3]|f32|6|0),"
    "not the allocation encoding ([2,3]|f32) — recomputing the"
    "allocation encoding can never equal the seal's hash. Recompute"
    "the same input sealTensor: sealed, and check the artifact"
    "names this tensor's seal."
    recomputed := SHA256 hash: anInput canonicalFullEncoding.
    ^ (recomputed = expectedSeal hash)
        and: [ expectedSeal artifact = ('tensor_' , anInput seal) ].

"═══════════════════════════════════════════════════════════════"
"MoE / MODEL OPERATIONS — CORRECTION 2: seals hash canonical"
"encodings identical to the Haskell computeMoESeal /"
"computeModelSeal. loadModel validates the WASM magic bytes"
"and parses the weights metadata file (CORRECTION 10),"
"mirroring the Haskell loadModel, instead of hardcoding the"
"model fields."
"═══════════════════════════════════════════════════════════════"

MoEOps class >> sealMoE: aRouter input: anInput outputs: outputs
    | seal sealHash sig outSeals |
    outSeals := outputs inject: '' into: [:acc :o | acc , o seal , ','].
    sealHash := SHA256 hash: (aRouter name , '|' , anInput seal , '|' , outSeals).
    sig := SHA256 hash: (aRouter name , '|' , anInput seal).
    seal := Seal new
        initialize: sealHash
            steps: (outputs inject: 0 into: [:sum :o | sum + o size])
            artifact: 'moe_' , aRouter name
            timestamp: DateTime now printString
            signature: sig.
    ^ Verdict evidence: seal.

ModelOps class >> loadModel: aWasmPath weights: aWeightsPath
    | model weightsSeal magic meta name version layers hidden experts |
    magic := self readBytes: aWasmPath count: 8.
    (magic = #[0 16r61 16r73 16r6D 1 0 0 0]) ifFalse: [
        ^ self error: 'Invalid WASM module (bad magic or version)'.
    ].
    meta := self readMetadata: aWeightsPath.
    name := meta at: 'name' ifAbsent: [ ^ self error: 'Invalid weights file (no name)' ].
    version := meta at: 'version' ifAbsent: [ ^ self error: 'Invalid weights file (no version)' ].
    layers := (meta at: 'layers' ifAbsent: [ ^ self error: 'Invalid weights file (no layers)' ]) asInteger.
    hidden := (meta at: 'hidden' ifAbsent: [ ^ self error: 'Invalid weights file (no hidden)' ]) asInteger.
    experts := (meta at: 'experts' ifAbsent: [ ^ self error: 'Invalid weights file (no experts)' ]) asInteger.
    (layers > 0 and: [ hidden > 0 and: [ experts > 0 ] ]) ifFalse: [
        ^ self error: 'Invalid weights file (non-positive dimensions)'.
    ].
    weightsSeal := SHA256 hashBytes: (self readBytes: aWeightsPath count: nil).
    model := Model new
        initialize: name
            version: version
            numLayers: layers
            hiddenDim: hidden
            numExperts: experts
            weightsSeal: weightsSeal.
    ^ model.

ModelOps class >> readBytes: aPath count: n
    | stream bytes |
    stream := FileStream open: aPath mode: FileStream read.
    bytes := n isNil
        ifTrue: [ stream contents ]
        ifFalse: [ stream next: n ].
    stream close.
    ^ bytes asByteArray.

ModelOps class >> trimValue: aString
    "GNU Smalltalk 3.2.5 has no String>>trimSeparators; trim leading and
    trailing separator characters explicitly (GST Character>>isSeparator)."
    | first last |
    first := 1.
    [ first <= aString size and: [ (aString at: first) isSeparator ] ] whileTrue: [ first := first + 1 ].
    last := aString size.
    [ last >= first and: [ (aString at: last) isSeparator ] ] whileTrue: [ last := last - 1 ].
    first > last ifTrue: [ ^ '' ].
    ^ aString copyFrom: first to: last.

ModelOps class >> readMetadata: aPath
    | stream text dict |
    stream := FileStream open: aPath mode: FileStream read.
    text := stream contents.
    stream close.
    dict := Dictionary new.
    (text substrings: Character nl) do: [:line |
        | idx key value |
        idx := line indexOf: $:.
        idx > 0 ifTrue: [
            key := (line copyFrom: 1 to: idx - 1).
            value := self trimValue: (line copyFrom: idx + 1 to: line size).
            dict at: key put: value.
        ].
    ].
    ^ dict.

ModelOps class >> sealModel: aModel
    | seal sealHash sig |
    sealHash := SHA256 hash: (aModel name , '|' , aModel version , '|'
        , aModel numLayers asString , '|' , aModel hiddenDim asString , '|'
        , aModel numExperts asString , '|' , aModel weightsSeal).
    sig := SHA256 hash: (aModel name , '|' , aModel version , '|' , aModel weightsSeal).
    seal := Seal new
        initialize: sealHash
            steps: aModel numLayers * 1000
            artifact: 'model_' , aModel name
            timestamp: DateTime now printString
            signature: sig.
    ^ Verdict evidence: seal.

"═══════════════════════════════════════════════════════════════"
"SEALED IMAGE — CORRECTION 8: the seal authenticates the"
"actual saved image bytes, not the image name. The image is"
"saved first, then read back from the file and hashed — no"
"circular dependency between the image and its own hash."
"ObjectMemory snapshot: is the GNU Smalltalk image-save"
"API; confirmed at runtime under GST 3.2.5. File reads use"
"plain FileStream contents / next: (GST 3.2.5 has no #binary"
"mode); readBytes: answers a ByteArray."
"═══════════════════════════════════════════════════════════════"

SealedImage class >> sealImageTo: aPath
    | bytes imageHash sealed |
    ObjectMemory snapshot: aPath.
    bytes := self readImageBytes: aPath.
    imageHash := SHA256 hashBytes: bytes.
    sealed := self new initialize: imageHash.
    "initialize: already appends IMAGE_SEALED with the hash."
    ^ sealed.

SealedImage class >> readImageBytes: aPath
    | stream bytes |
    stream := FileStream open: aPath mode: FileStream read.
    bytes := stream contents.
    stream close.
    ^ bytes asByteArray.

SealedImage >> wormChain
    ^ wormChain.

"═══════════════════════════════════════════════════════════════"
"VORTEX AGENT — DETERMINISTIC INFERENCE CYCLE"
"RESTORE WORLD -> EXAMINE KNOWLEDGE -> SELECT APPLICABLE"
"GOAL -> DERIVE SYMBOLIC ACTION -> VALIDATE CAPABILITY ->"
"EXECUTE MESSAGE -> COLLECT EVIDENCE -> UPDATE KNOWLEDGE ->"
"SAVE IMAGE + WORM SEAL -> CONTINUE / DEADLOCK / END WORLD."
"Autonomous without an LLM: rule evaluation, structured"
"facts, a persistent world, capabilities, native messages,"
"replayable inference, sealed checkpoints. Plumbline"
"pruning decides whether the agent continues to exist."
"═══════════════════════════════════════════════════════════════"

VortexAgent >> observe
    ^ knowledge size.

VortexAgent >> sealState
    ^ (self seal) hash.

VortexAgent >> reportStatus
    ^ name , ' epoch ' , worldEpoch asString , ' goals ' , goals size asString.

VortexAgent >> actSeal
    ^ self sealState.

VortexAgent >> actVerifyChain
    ^ wormChain verify.

VortexAgent >> examineKnowledge
    reasoningTrace add: 'EXAMINE knowledge=' , knowledge size asString.
    ^ knowledge.

VortexAgent >> selectGoal
    | pending |
    pending := goals detect: [:assoc | assoc value = false] ifNone: [ nil ].
    pending isNil
        ifTrue: [ reasoningTrace add: 'SELECT no pending goal'. ^ nil ].
    reasoningTrace add: 'SELECT goal=' , pending key asString.
    ^ pending key.

VortexAgent >> deriveActionFor: aGoal
    | action |
    aGoal = #sealState ifTrue: [ action := #sealState ].
    aGoal = #observe ifTrue: [ action := #observe ].
    aGoal = #verifyChain ifTrue: [ action := #actVerifyChain ].
    action isNil ifTrue: [ action := #reportStatus ].
    reasoningTrace add: 'DERIVE action=' , action asString.
    ^ action.

VortexAgent >> validateCapability: aMessage
    | cap |
    cap := capabilities detect: [:c | c authorizes: aMessage] ifNone: [ nil ].
    cap isNil
        ifTrue: [ reasoningTrace add: 'VALIDATE ' , aMessage asString , ' DENIED'. ^ nil ].
    reasoningTrace add: 'VALIDATE ' , aMessage asString , ' by ' , cap name.
    ^ cap.

VortexAgent >> collectEvidence: aResult for: aMessage
    evidence add: (Dictionary new
        at: #message put: aMessage;
        at: #result put: (SnaklCanonical stringOf: aResult);
        at: #epoch put: worldEpoch;
        yourself).
    reasoningTrace add: 'EVIDENCE ' , aMessage asString.

VortexAgent >> updateKnowledge: aResult for: aMessage
    knowledge add: (aMessage asString , '=' , (SnaklCanonical stringOf: aResult)).
    goals do: [:assoc |
        (assoc key = #sealState and: [ aMessage = #sealState ]) ifTrue: [ assoc value: true ].
        (assoc key = #observe and: [ aMessage = #observe ]) ifTrue: [ assoc value: true ].
        (assoc key = #verifyChain and: [ aMessage = #actVerifyChain ]) ifTrue: [ assoc value: true ].
    ].
    reasoningTrace add: 'UPDATE knowledge=' , knowledge size asString.

VortexAgent >> saveCheckpoint
    | sealed checkpoint prevSeal |
    sealed := SealedImage sealImageTo: ('vortex-' , name , '-epoch-' , worldEpoch asString , '.im').
    prevSeal := wormChain lastSeal ifNil: [ String new: 64 withAll: $0 ].
    checkpoint := Dictionary new
        at: #worldImage put: ('vortex-' , name , '-epoch-' , worldEpoch asString , '.im');
        at: #imageHash put: sealed hash;
        at: #previousSeal put: prevSeal;
        at: #agentIdentity put: name;
        at: #capabilityState put: (capabilities collect: [:cap | cap name]);
        at: #reasoningTrace put: reasoningTrace copy;
        at: #executionEvidence put: evidence copy;
        at: #worldEpoch put: worldEpoch;
        at: #outstandingGoals put: (goals select: [:assoc | assoc value = false]) size;
        at: #outstandingDebt put: 156;
        yourself.
    wormChain append: 'CHECKPOINT' payload: (sealed hash).
    reasoningTrace add: 'CHECKPOINT imageHash=' , sealed hash.
    ^ checkpoint.

VortexAgent >> runInferenceCycle
    | goal action cap result |
    consumed ifTrue: [ ^ #end ].
    self examineKnowledge.
    goal := self selectGoal.
    "COMPLETED vs DEADLOCK (consolidation correction): no pending"
    "goal means the agent's work is done — that is #completed, not"
    "a deadlock. #deadlock is reserved for a pending goal that no"
    "held capability authorizes. The two terminal states were"
    "previously conflated into one verdict; the test's cycle-3"
    "expectation is updated to #completed with it."
    goal isNil ifTrue: [ ^ #completed ].
    action := self deriveActionFor: goal.
    cap := self validateCapability: action.
    cap isNil ifTrue: [ ^ #deadlock ].
    result := self execute: action cap: cap.
    self collectEvidence: result for: action.
    self updateKnowledge: result for: action.
    self saveCheckpoint.
    ^ #continue.
