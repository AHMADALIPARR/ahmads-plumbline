"SNAKLTALK — GNU SMALLTALK LOADER"
"Run from the errant-ggml directory: gst snakltalk-gst-loader.st"
""
"GNU Smalltalk 3.2.5 files in methods only in the"
"!Class methodsFor: 'category'! ... ! ! chunk format. The SNAKLTALK"
"sources use the Squeak-style Class >> method syntax, which GST 3.2.5"
"parses as an ordinary message send (compiled-method lookup), not a"
"method definition — so filing them in directly defines no methods."
"This loader rewrites each method into a methodsFor chunk in a scratch"
"copy under /tmp and files that copy in. The supplied snakltalk.st is"
"never modified; the converted copies are ephemeral."
"(Not the Pharo loader snakltalk-loader.st in this directory — that one"
"is Pharo syntax and is a different file.)"
""
"GST 3.2.5 dialect notes (all probed, not assumed):"
"- Literal arrays need #(#symbol) for symbols; #(symbol) is a parse"
"  error ('expected true, false or nil'). Fixed in snakltalk-vortex.st"
"  and snakltalk-test.st; the supplied file uses strings only."
"- No DateAndTime class (use DateTime now printString); no"
"  String>>trimSeparators (see ModelOps>>trimValue:); no FileStream"
"  #binary mode (reads are raw bytes on Linux); readBytes: answers a"
"  ByteArray. All fixed in snakltalk-vortex.st."
"- Unknown globals compile fine (fail only if executed); every supplied"
"  method that references SHA256 or DateAndTime is overridden by the"
"  vortex file before it can run."

| splitLines isMethodHeader classNameOf isClassSide isClassDef endsWithPeriod convertFile reportMethods |

splitLines := [:text |
    | stream lines |
    stream := ReadStream on: text.
    lines := OrderedCollection new.
    [ stream atEnd ] whileFalse: [ lines add: (stream upTo: Character nl) ].
    lines ].

isMethodHeader := [:line |
    | arrow head words |
    arrow := line indexOfSubCollection: ' >> '.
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
    arrow := line indexOfSubCollection: ' >> '.
    head := line copyFrom: 1 to: arrow - 1.
    classIdx := head indexOfSubCollection: ' class'.
    classIdx = 0
        ifTrue: [ head ]
        ifFalse: [ head copyFrom: 1 to: classIdx - 1 ] ].

isClassSide := [:line | (line indexOfSubCollection: ' class >> ') > 0 ].

isClassDef := [:line |
    | idx |
    idx := line indexOfSubCollection: ' subclass: #'.
    idx > 0 and: [ line first isUppercase ] ].

endsWithPeriod := [:line | line size > 0 and: [ line last = $. ] ].

convertFile := [:inPath :outPath |
    | inStream text lines outStream inMethod inClassDef methods |
    inStream := FileStream open: inPath mode: FileStream read.
    text := inStream contents.
    inStream close.
    lines := splitLines value: text.
    outStream := FileStream open: outPath mode: FileStream write.
    inMethod := false.
    inClassDef := false.
    methods := 0.
    lines do: [:line |
        | isCol0 |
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
                        (endsWithPeriod value: line) ifTrue: [
                            outStream nextPutAll: '!'; nextPut: Character nl.
                            inClassDef := false ] ]
                    ifFalse: [
                        (isMethodHeader value: line)
                            ifTrue: [
                                methods := methods + 1.
                                outStream nextPutAll: '!' , (classNameOf value: line) , ((isClassSide value: line) ifTrue: [ ' class' ] ifFalse: [ '' ]) , ' methodsFor: ' , (String with: $') , 'snakltalk' , (String with: $') , '!'; nextPut: Character nl.
                                "GST chunk format: the method header has NO 'Class >> '"
                                "prefix — that prefix is Squeak fileout syntax and GST"
                                "parses it as a message send. Emit only the source"
                                "after the first ' >> '."
                                outStream nextPutAll: (line copyFrom: ((line indexOfSubCollection: ' >> ') + 4) to: line size); nextPut: Character nl.
                                inMethod := true ]
                            ifFalse: [
                                (isClassDef value: line)
                                    ifTrue: [
                                        outStream nextPutAll: line; nextPut: Character nl.
                                        (endsWithPeriod value: line)
                                            ifTrue: [ outStream nextPutAll: '!'; nextPut: Character nl ]
                                            ifFalse: [ inClassDef := true ] ]
                                    ifFalse: [ outStream nextPutAll: line; nextPut: Character nl ] ] ] ] ].
    inMethod ifTrue: [ outStream nextPutAll: '!!'; nextPut: Character nl ].
    outStream close.
    Transcript show: 'loader: converted ' , inPath , ' -> ' , outPath , ' (' , methods asString , ' methods)'; cr.
    methods ].

reportMethods := [
    #('LinearObject' 'KernelCap' 'Tensor' 'Seal' 'Verdict' 'WormChain' 'Expert' 'Router' 'Model' 'VortexAgent' 'VortexCivilization' 'SealedImage' 'TensorOps' 'MoEOps' 'ModelOps' 'SnaklCanonical' 'SHA256') do: [:name |
        | cls |
        cls := Smalltalk at: name asSymbol ifAbsent: [ nil ].
        cls isNil
            ifTrue: [ Transcript show: 'loader: MISSING CLASS ' , name; cr. ]
            ifFalse: [ Transcript show: 'loader: ' , name , ' instance=' , cls methodDictionary size asString , ' class=' , cls class methodDictionary size asString; cr. ] ] ].

Transcript show: 'SNAKLTALK GST loader: converting sources to GST methodsFor format'; cr.
convertFile value: 'snakltalk.st' value: '/tmp/snakltalk-gst.st'.
convertFile value: 'snakltalk-vortex.st' value: '/tmp/snakltalk-vortex-gst.st'.
Transcript show: 'loader: filing in converted snakltalk.st'; cr.
FileStream fileIn: '/tmp/snakltalk-gst.st'.
Transcript show: 'loader: filing in converted snakltalk-vortex.st'; cr.
FileStream fileIn: '/tmp/snakltalk-vortex-gst.st'.
reportMethods value.
Transcript show: 'loader: filing in snakltalk-test.st'; cr.
FileStream fileIn: 'snakltalk-test.st'.
