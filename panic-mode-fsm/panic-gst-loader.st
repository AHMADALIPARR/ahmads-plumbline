"PANIC-MODE FSM — GNU SMALLTALK LOADER"
"Licensed under the GNU Affero General Public License v3 and the"
"SNAPKITTY OPAQUE SOURCE LICENSE v1.0 (see LICENSE-AGPL-3.0.txt"
"and LICENSE-SNAPKITTY-OPAQUE-1.0). Copyright (C) 2026 SnapKitty"
"West. Part of the panic-mode FSM port (PR #6); provenance and"
"the license audit are in PANIC-MODE-FSM-2026-12-30.md."
"Run from the panic-mode-fsm directory: gst panic-gst-loader.st"
""
"GST 3.2.5 files in methods only in the !Class methodsFor: 'category'!"
"chunk format. The supplied StateMachine.st uses Squeak-style"
"Class >> method syntax, which GST parses as an ordinary message send,"
"not a method definition. This loader rewrites each method into a"
"methodsFor chunk in a scratch copy under /tmp and files that copy in."
"The supplied file is never modified; the converted copy is ephemeral."
"Pattern reused from the SNAKLTALK loader (errant-ggml), adapted for"
"this file: its class definition ends at the 'category:' line (no"
"trailing period), and the trailing 'Usage example' block is"
"documentation, not code — it is not filed in."
""
"GST 3.2.5 dialect notes (all probed, not assumed):"
"- Symbol>>',' concatenates to a String ('NORMALSHIFT'), not an Array."
"  The FSM still works: both the table keys in initialize and the"
"  lookup keys in process: are built the same way, so they match."
"  All 8 defined pairs concatenate distinctly; undefined pairs"
"  (e.g. 'NORMALSYNC') correctly find nothing."
"- Object has no >>initialize (Object new respondsTo: #initialize is"
"  false), so the supplied 'super initialize' would fail. This loader"
"  defines Object>>initialize as a no-op first (the Squeak behavior)."
"- GST 'new' does not send 'initialize'; the test calls it explicitly."
"- Transcript>>showCr: exists; Dictionary>>at:ifAbsent: and"
"  OrderedCollection>>removeFirst exist."

| splitLines isMethodHeader classNameOf isClassSide isClassDef endsWithPeriod convertFile |

splitLines := [:text |
    | stream lines |
    stream := ReadStream on: text.
    lines := OrderedCollection new.
    [ stream atEnd ] whileFalse: [ lines add: (stream upTo: Character nl) ].
    lines ].

isMethodHeader := [:line |
    | arrow head words |
    "The FSM file writes headers as Class>>method (no spaces); the"
    "SNAKLTALK files use Class >> method. Search for '>>' plain."
    arrow := line indexOfSubCollection: '>>'.
    arrow = 0
        ifTrue: [ false ]
        ifFalse: [
            head := line copyFrom: 1 to: arrow - 1.
            (head size > 0 and: [ head first isUppercase ]) and: [
                words := head substrings: $ .
                (words size = 1 and: [ (words at: 1) allSatisfy: [:c | c isLetter or: [ c isDigit ] ] ])
                    or: [ words size = 2 and: [ (words at: 2) = 'class' and: [ (words at: 1) allSatisfy: [:c | c isLetter or: [ c isDigit ] ] ] ] ] ] ] ].

classNameOf := [:line |
    | arrow head classIdx |
    arrow := line indexOfSubCollection: '>>'.
    head := line copyFrom: 1 to: arrow - 1.
    classIdx := head indexOfSubCollection: ' class'.
    classIdx = 0
        ifTrue: [ head ]
        ifFalse: [ head copyFrom: 1 to: classIdx - 1 ] ].

isClassSide := [:line | (line indexOfSubCollection: ' class>>') > 0 or: [ (line indexOfSubCollection: ' class >> ') > 0 ] ].

isClassDef := [:line |
    | idx |
    idx := line indexOfSubCollection: ' subclass: #'.
    idx > 0 and: [ line first isUppercase ] ].

endsWithPeriod := [:line | line size > 0 and: [ line last = $. ] ].

convertFile := [:inPath :outPath |
    | inStream text lines outStream inMethod inClassDef methods stopped |
    inStream := FileStream open: inPath mode: FileStream read.
    text := inStream contents.
    inStream close.
    lines := splitLines value: text.
    outStream := FileStream open: outPath mode: FileStream write.
    "Dialect shim: Object>>initialize as a no-op (Squeak behavior;"
    "GST 3.2.5 has no Object>>initialize, so 'super initialize'"
    "in the supplied file would fail without it)."
    outStream nextPutAll: '!Object methodsFor: ''panic-mode-fsm''!'; nextPut: Character nl.
    outStream nextPutAll: 'initialize'; nextPut: Character nl.
    outStream nextPutAll: '    ^ self.'; nextPut: Character nl.
    outStream nextPutAll: '!!'; nextPut: Character nl.
    inMethod := false.
    inClassDef := false.
    methods := 0.
    stopped := false.
    lines do: [:line |
        | isCol0 |
        stopped ifFalse: [
            ((line indexOfSubCollection: 'Usage example') > 0) ifTrue: [
                stopped := true ]
            ifFalse: [
                isCol0 := line size > 0 and: [ (line first = $ ) not and: [ (line first = Character tab) not ] ].
                (inMethod and: [ isCol0 ]) ifTrue: [
                    outStream nextPutAll: '!!'; nextPut: Character nl.
                    inMethod := false ].
                inMethod
                    ifTrue: [ outStream nextPutAll: line; nextPut: Character nl ]
                    ifFalse: [
                        inClassDef
                            ifTrue: [
                                outStream nextPutAll: line; nextPut: Character nl.
                                ((line indexOfSubCollection: 'category:') > 0) ifTrue: [
                                    outStream nextPutAll: '!'; nextPut: Character nl.
                                    inClassDef := false ] ]
                            ifFalse: [
                                (isMethodHeader value: line)
                                    ifTrue: [
                                        methods := methods + 1.
                                        outStream nextPutAll: '!' , (classNameOf value: line) , ((isClassSide value: line) ifTrue: [ ' class' ] ifFalse: [ '' ]) , ' methodsFor: ' , (String with: $') , 'panic-mode-fsm' , (String with: $') , '!'; nextPut: Character nl.
                                        outStream nextPutAll: (line copyFrom: ((line indexOfSubCollection: '>>') + 2) to: line size); nextPut: Character nl.
                                        inMethod := true ]
                                    ifFalse: [
                                        (isClassDef value: line)
                                            ifTrue: [
                                                outStream nextPutAll: line; nextPut: Character nl.
                                                ((line indexOfSubCollection: 'category:') > 0)
                                                    ifTrue: [ outStream nextPutAll: '!'; nextPut: Character nl ]
                                                    ifFalse: [ inClassDef := true ] ]
                                            ifFalse: [ outStream nextPutAll: line; nextPut: Character nl ] ] ] ] ] ] ].
    inMethod ifTrue: [ outStream nextPutAll: '!!'; nextPut: Character nl ].
    outStream close.
    Transcript show: 'loader: converted ' , inPath , ' -> ' , outPath , ' (' , methods asString , ' methods)'; cr.
    methods ].

Transcript show: 'PANIC-MODE GST loader: converting StateMachine.st to GST methodsFor format'; cr.
convertFile value: 'smalltalk/StateMachine.st' value: '/tmp/panic-gst.st'.
Transcript show: 'loader: filing in converted StateMachine.st'; cr.
FileStream fileIn: '/tmp/panic-gst.st'.
Transcript show: 'loader: StateMachine instance methods=' , (StateMachine methodDictionary size) asString; cr.
Transcript show: 'loader: filing in panic-gst-test.st'; cr.
FileStream fileIn: 'panic-gst-test.st'.
