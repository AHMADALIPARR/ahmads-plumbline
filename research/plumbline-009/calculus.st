"SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001"
"Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust."
!Plumbline008Kernel methodsFor: 'exact polynomial calculus'!
polyNormalize: cs
    | n |
    (cs allSatisfy: [:c | c isNumber]) ifFalse: [self error: 'coefficient'].
    n := cs size.
    [n > 0 and: [(cs at: n) = 0]] whileTrue: [n := n - 1].
    n > 33 ifTrue: [self error: 'limit'].
    ^cs copyFrom: 1 to: n
!
polyAdd: a to: b
    | n out |
    n := a size max: b size.
    out := Array new: n.
    1 to: n do: [:i |
        out at: i put: ((i <= a size ifTrue: [a at: i] ifFalse: [0]) +
                        (i <= b size ifTrue: [b at: i] ifFalse: [0]))].
    ^self polyNormalize: out
!
polyScale: a by: c
    ^self polyNormalize: (a collect: [:x | x * c])
!
polyMul: a by: b
    | out |
    (a isEmpty or: [b isEmpty]) ifTrue: [^#()].
    a size + b size - 1 > 33 ifTrue: [self error: 'limit'].
    out := #().
    a reverseDo: [:c |
        out := self polyAdd: (self polyScale: b by: c) to: ((Array with: 0) , out)].
    ^out
!
polyPower: a exponent: n
    | out |
    (n isInteger and: [n between: 0 and: 32]) ifFalse: [self error: 'exponent'].
    out := #(1).
    n timesRepeat: [out := self polyMul: out by: a].
    ^out
!
polyDerivative: a
    | out |
    a isEmpty ifTrue: [^#()].
    out := Array new: a size - 1.
    2 to: a size do: [:i | out at: i - 1 put: ((a at: i) * (i - 1))].
    ^self polyNormalize: out
!
polyCompose: a with: b
    | out |
    out := #().
    a reverseDo: [:c | out := self polyAdd: (Array with: c) to: (self polyMul: out by: b)].
    ^out
!
formalVariable: v
    ^(self name: v) and: [(self reserved: v) not]
!
calculusHead: h
    ^#('poly' 'normalize' 'differentiate' 'substitute' 'composepoly' 'algebraeq') includes: h
!
polyRead: x variable: v
    | h args out n d |
    self tick.
    x isNumber ifTrue: [^self polyNormalize: (Array with: x)].
    x = v ifTrue: [^#(0 1)].
    x isString ifTrue: [
        ^self polyRead: (definitions at: x ifAbsent: [self error: 'unbound coefficient']) variable: v].
    h := x first.
    args := x copyFrom: 2 to: x size.
    h = 'poly' ifTrue: [
        (args notEmpty and: [args first = v]) ifFalse: [self error: 'variable'].
        ^self polyNormalize: (args copyFrom: 2 to: args size)].
    h = 'add' ifTrue: [
        out := #().
        args := args collect: [:y | self polyRead: y variable: v].
        args do: [:y | out := self polyAdd: out to: y].
        ^out].
    h = 'mul' ifTrue: [
        out := #(1).
        args := args collect: [:y | self polyRead: y variable: v].
        args do: [:y | out := self polyMul: out by: y].
        ^out].
    h = 'div' ifTrue: [
        args size = 2 ifFalse: [self error: 'arity'].
        n := self polyRead: args first variable: v.
        d := self polyRead: args second variable: v.
        d size = 1 ifFalse: [self error: 'nonconstant or zero denominator'].
        ^self polyScale: n by: 1 / d first].
    h = 'pow' ifTrue: [
        args size = 2 ifFalse: [self error: 'arity'].
        ^self polyPower: (self polyRead: args first variable: v) exponent: args second].
    (#('normalize' 'differentiate' 'composepoly' 'substitute') includes: h)
        ifTrue: [^self polyRead: (self calculusEval: x) variable: v].
    self error: 'outside polynomial grammar'
!
calculusEval: x
    | h args v p b |
    h := x first.
    args := x copyFrom: 2 to: x size.
    h = 'poly' ifTrue: [
        (args notEmpty and: [self formalVariable: args first]) ifFalse: [self error: 'variable'].
        ^(Array with: 'poly' with: args first) , (self polyNormalize: (args copyFrom: 2 to: args size))].
    (#('normalize' 'differentiate') includes: h) ifTrue: [
        (args size = 2 and: [self formalVariable: args second]) ifFalse: [self error: 'arity'].
        v := args second.
        p := self polyRead: args first variable: v.
        h = 'differentiate' ifTrue: [p := self polyDerivative: p].
        ^(Array with: 'poly' with: v) , p].
    h = 'substitute' ifTrue: [
        (args size = 3 and: [self formalVariable: args second]) ifFalse: [self error: 'arity'].
        b := Dictionary new.
        b at: args second put: args third.
        ^self substituteTree: args first bindings: b].
    h = 'composepoly' ifTrue: [
        (args size = 3 and: [self formalVariable: args second]) ifFalse: [self error: 'arity'].
        v := args second.
        ^(Array with: 'poly' with: v) , (self polyCompose: (self polyRead: args first variable: v)
                                                      with: (self polyRead: args third variable: v))].
    h = 'algebraeq' ifTrue: [
        (args size = 3 and: [self formalVariable: args third]) ifFalse: [self error: 'arity'].
        v := args third.
        ^(self polyRead: args first variable: v) = (self polyRead: args second variable: v)
            ifTrue: ['equal'] ifFalse: ['different']].
    self error: 'calculus head'
!!
