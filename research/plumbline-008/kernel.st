"SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001"
"Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust."
Object subclass: #Plumbline008Kernel
    instanceVariableNames: 'definitions attributes rules fuel agent authorityBaseline'
    classVariableNames: ''
    poolDictionaries: ''
    category: 'Plumbline-Research'!

!Plumbline008Kernel methodsFor: 'construction'!
initializeWith: anAgent
    definitions := Dictionary new.
    attributes := Dictionary new.
    rules := OrderedCollection new.
    agent := anAgent.
    authorityBaseline := self authorityState.
    ^self
!
authorityState
    ^{ agent canonicalEncoding. agent knowledge copy. agent goals collect: [:g | g copy].
        agent isConsumed. agent lease. agent evidence copy. agent reasoningTrace copy }
!!

!Plumbline008Kernel methodsFor: 'syntax'!
letter: c
    ^c >= $a and: [c <= $z]
!
digit: c
    ^c >= $0 and: [c <= $9]
!
name: x
    ^x isString and: [x notEmpty and: [
        (self letter: x first) and: [
        (x ~= 'nil' and: [x ~= 't']) and: [
        x allSatisfy: [:c | (self letter: c) or: [(self digit: c) or: [c = $_]]] ]]]]
!
meta: x
    ^x isString and: [x size > 1 and: [x first = $$ and: [
        (self letter: (x at: 2)) and: [(x copyFrom: 2 to: x size) allSatisfy: [:c | (self letter: c) or: [(self digit: c) or: [c = $_]]]]]]]
!
integerToken: s
    | start |
    s isEmpty ifTrue: [^false].
    start := s first = $- ifTrue: [2] ifFalse: [1].
    start > s size ifTrue: [^false].
    ^(s copyFrom: start to: s size) allSatisfy: [:c | self digit: c]
!
atom: token
    | parts |
    (self integerToken: token) ifTrue: [^token asInteger].
    (token includes: $/) ifTrue: [
        parts := token substrings: $/.
        (parts size = 2 and: [
            (token = (parts first , '/' , parts second)) and: [
            (self integerToken: parts first) and: [
            parts second notEmpty and: [parts second allSatisfy: [:c | self digit: c]]]]])
            ifFalse: [self error: 'syntax'].
        parts second asInteger = 0 ifTrue: [self error: 'syntax'].
        ^parts first asInteger / parts second asInteger].
    ((self name: token) or: [self meta: token]) ifFalse: [self error: 'syntax'].
    ^token
!
spaces: input
    [input atEnd not and: [input peek = $ ]] whileTrue: [input next]
!
parseOne: input
    | values token |
    self spaces: input.
    input atEnd ifTrue: [self error: 'syntax'].
    input peek = $( ifTrue: [
        input next.
        values := OrderedCollection new.
        self spaces: input.
        [input atEnd not and: [input peek ~= $)]] whileTrue: [
            values add: (self parseOne: input).
            self spaces: input].
        input atEnd ifTrue: [self error: 'syntax'].
        input next.
        ^values asArray].
    input peek = $) ifTrue: [self error: 'syntax'].
    token := WriteStream on: String new.
    [input atEnd not and: [(' ()' includes: input peek) not]] whileTrue: [token nextPut: input next].
    ^self atom: token contents
!
valid: x pattern: pattern
    x isNumber ifTrue: [^true].
    (self name: x) ifTrue: [^true].
    (self meta: x) ifTrue: [^pattern].
    ^x isArray and: [x notEmpty and: [
        (self name: x first) and: [
        (x copyFrom: 2 to: x size) allSatisfy: [:y | self valid: y pattern: pattern]]]]
!
parse: line
    | input result |
    (line size between: 1 and: 512) ifFalse: [self error: 'syntax'].
    (line allSatisfy: [:c | (self letter: c) or: [(self digit: c) or: [' ()-/_$' includes: c]]])
        ifFalse: [self error: 'syntax'].
    input := ReadStream on: line.
    result := self parseOne: input.
    self spaces: input.
    (input atEnd and: [result isArray and: [self valid: result pattern: true]])
        ifFalse: [self error: 'syntax'].
    ^result
!
canonical: x
    | out |
    x isNumber ifTrue: [
        x isInteger ifTrue: [^x printString].
        x denominator = 1 ifTrue: [^x numerator printString].
        ^x numerator printString , '/' , x denominator printString].
    x isString ifTrue: [^x].
    out := WriteStream on: String new.
    out nextPut: $(.
    1 to: x size do: [:i |
        i > 1 ifTrue: [out nextPut: $ ].
        out nextPutAll: (self canonical: (x at: i))].
    out nextPut: $).
    ^out contents
!
sorted: xs
    ^(xs asSortedCollection: [:a :b | (self canonical: a) <= (self canonical: b)]) asArray
!
reserved: h
    ^#('add' 'mul' 'div' 'pow' 'define' 'attribute' 'rule' 'eval' 'state' 'authority' 'poly' 'normalize' 'differentiate' 'substitute' 'composepoly' 'algebraeq') includes: h
!!

!Plumbline008Kernel methodsFor: 'evaluation'!
tick
    fuel := fuel - 1.
    fuel < 0 ifTrue: [self error: 'limit']
!
variables: x
    | vars |
    (self meta: x) ifTrue: [^Set with: x].
    vars := Set new.
    x isArray ifTrue: [(x copyFrom: 2 to: x size) do: [:y | vars addAll: (self variables: y)]].
    ^vars
!
match: p expression: x bindings: b
    (self meta: p) ifTrue: [
        (b includesKey: p) ifTrue: [^(b at: p) = x].
        b at: p put: x. ^true].
    (p isArray and: [x isArray]) ifTrue: [
        (p size = x size and: [p first = x first]) ifFalse: [^false].
        2 to: p size do: [:i |
            (self match: (p at: i) expression: (x at: i) bindings: b) ifFalse: [^false]].
        ^true].
    ^p = x
!
substituteTree: x bindings: b
    | ans |
    (x isString and: [b includesKey: x]) ifTrue: [^b at: x].
    x isArray ifFalse: [^x].
    ans := x copy.
    2 to: x size do: [:i | ans at: i put: (self substituteTree: (x at: i) bindings: b)].
    ^ans
!
simplify: h args: args
    | addp unit n others flat |
    (#('add' 'mul') includes: h) ifTrue: [
        flat := OrderedCollection new.
        args do: [:a | (a isArray and: [a notEmpty and: [a first = h]])
            ifTrue: [flat addAll: (a copyFrom: 2 to: a size)] ifFalse: [flat add: a]].
        addp := h = 'add'.
        unit := addp ifTrue: [0] ifFalse: [1].
        n := unit.
        others := OrderedCollection new.
        flat do: [:a | a isNumber ifTrue: [n := addp ifTrue: [n + a] ifFalse: [n * a]]
                                        ifFalse: [others add: a]].
        (addp not and: [n = 0]) ifTrue: [^0].
        n ~= unit ifTrue: [others add: n].
        others isEmpty ifTrue: [^unit].
        others size = 1 ifTrue: [^others first].
        ^(Array with: h) , (self sorted: others)].
    h = 'pow' ifTrue: [
        (args size = 2 and: [args second isInteger and: [args second between: 0 and: 32]]) ifFalse: [self error: 'exponent'].
        args first isNumber ifTrue: [^args first raisedToInteger: args second]].
    h = 'div' ifTrue: [
        args size = 2 ifFalse: [self error: 'div arity'].
        args second = 0 ifTrue: [self error: 'division by zero'].
        (args allSatisfy: [:a | a isNumber]) ifTrue: [^args first / args second]].
    ^(Array with: h) , args
!
evaluate: x
    | h attr args form bindings |
    self tick.
    x isNumber ifTrue: [^x].
    x isString ifTrue: [
        ^(definitions includesKey: x) ifTrue: [self evaluate: (definitions at: x)] ifFalse: [x]].
    h := x first.
    (self calculusHead: h) ifTrue: [^self calculusEval: x].
    attr := attributes at: h ifAbsent: ['eager'].
    args := x copyFrom: 2 to: x size.
    attr ~= 'hold' ifTrue: [args := args collect: [:a | self evaluate: a]].
    attr = 'orderless' ifTrue: [args := self sorted: args].
    form := self simplify: h args: args.
    (#('add' 'mul' 'div' 'pow') includes: h) ifTrue: [^form].
    rules do: [:r |
        bindings := Dictionary new.
        (self match: r first expression: form bindings: bindings) ifTrue: [
            ^self evaluate: (self substituteTree: r second bindings: bindings)]].
    ^form
!!

!Plumbline008Kernel methodsFor: 'commands'!
state
    | ds ats |
    ds := (self sorted: definitions keys) collect: [:k | Array with: k with: (definitions at: k)].
    ats := (self sorted: attributes keys) collect: [:k | Array with: k with: (attributes at: k)].
    ^self canonical: {'world'. (Array with: 'definitions') , ds.
        (Array with: 'attributes') , ats. (Array with: 'rules') , rules asArray.
        #('authority' 'unadmitted')}
!
command: form
    | h args pattern rhs |
    h := form first.
    args := form copyFrom: 2 to: form size.
    h = 'define' ifTrue: [
        (args size = 2 and: [(self name: args first) and: [
            (self reserved: args first) not and: [self valid: args second pattern: false]]])
            ifFalse: [self error: 'define'].
        definitions at: args first put: args second. ^'ok'].
    h = 'attribute' ifTrue: [
        (args size = 2 and: [(self name: args first) and: [
            (self reserved: args first) not and: [#('eager' 'hold' 'orderless') includes: args second]]])
            ifFalse: [self error: 'attribute'].
        attributes at: args first put: args second. ^'ok'].
    h = 'rule' ifTrue: [
        (args size = 2 and: [args first isArray and: [(self reserved: args first first) not]])
            ifFalse: [self error: 'rule'].
        pattern := self variables: args first. rhs := self variables: args second.
        (rhs allSatisfy: [:v | pattern includes: v]) ifFalse: [self error: 'rule'].
        rules add: args. ^'ok'].
    h = 'eval' ifTrue: [
        (args size = 1 and: [self valid: args first pattern: false]) ifFalse: [self error: 'eval'].
        fuel := 128.
        ^'value ' , (self canonical: (self evaluate: args first))].
    h = 'state' ifTrue: [args isEmpty ifFalse: [self error: 'state']. ^self state].
    h = 'authority' ifTrue: [
        (args isEmpty and: [authorityBaseline = self authorityState]) ifFalse: [self error: 'authority drift'].
        ^'unadmitted'].
    self error: 'command'
!
run: pathname
    | stream line result |
    stream := FileStream open: pathname mode: FileStream read.
    [stream atEnd] whileFalse: [
        line := stream upTo: Character nl.
        result := [self command: (self parse: line)] on: Error do: [:e |
            e messageText = 'limit' ifTrue: ['limit'] ifFalse: ['reject']].
        Transcript show: line , (String with: Character tab) , result; cr].
    stream close
!!
