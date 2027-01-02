# User-supplied Janet source recovery

Author supplied the BOB Quantum Janet binding, the black-hole array model
and the CMake binding fragment in chat. Preserve the exact received code text
(the chat preamble before the first comment is excluded) under original/.
The black-hole example's final comment/string is unfinished in the received
text; CMake's final file(APPEND ...) is unfinished. No missing tail invented.
The pasted Linux library names also contain Markdown link text. Do not load
them as native library paths.

Native Janet 1.39.1 rejects both exact Janet inputs with the semicolon splice
error on line 1; semicolon comments are Lisp syntax, not Janet comments.
Additional issues include unqualified ffi/module imports, unresolved native
library ABI, differing gate enumerations and return types, undefined symbols.
The CMake fragment makes a custom target with a validation claim but does
not run a validator. It is archived inert. Runtime contracts or generated
Coq text containing Admitted or a bare Qed are not machine-checked proofs.

A **separately authorized BOB IDE reference source** lives in
archive/upstream/bob-ide-janet. It is not asserted to be the provenance or
matching backend of these supplied snippets. The runnable adapters are
explicitly separated. The pure numerical black-hole derivative extracts
complete functions from this supplied source, normalizes comment syntax,
restricts the first law check to Schwarzschild and tests the thermodynamic
subset separately. No original source modified or assumed licensed by a
different upstream. The exact supplied FFI remains unqualified.

## Executable repair
The supplied code is the source of truth; active complete derivatives now
live in runtime/janet/repaired/. The original files retain their original
names and bytes. No source definition was credited to BOB IDE in place of
the supplied code. Run check-janet-repaired for the executable repaired
entry points, native reference adapter, Coq emission and CMake install.
