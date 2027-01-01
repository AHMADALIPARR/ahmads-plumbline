#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Independent exact resonance lane: no physical/experiential interpretation.
set -eu
export LC_ALL=C.UTF-8
[ "$#" = 2 ] || { echo 'usage: field-replay.sh VERIFIED_FIELD_ARCHIVE NEW_OUTPUT' >&2; exit 2; }
a=$(realpath "$1");mkdir "$2";out=$(realpath "$2")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd);cd "$root"
d=runtime/orchestrator/training/sta005-field
(cd "$a";sha256sum -c archive.sha256) > "$out/archive.log"
bundle="$a/toolchain"
(cd "$bundle";sha256sum -c "$root/$d/jars.sha256") > "$out/jars.log"
cp=$(sed "s@^@$bundle/@" "$d/classpath-order.txt"|paste -sd: -)
sha256sum -c "$d/inherited.sha256" > "$out/source-lock.log"
"${GHC:-ghc}" -O2 -Wall -Werror -hide-all-packages -package base -icompiler/pueir/stages -iverify/omega -outputdir "$out/build" -o "$out/reference" "$d/Reference.hs" > "$out/compile.log" 2>&1
sh "$d/cases.sh" > "$out/cases.tsv"
"$out/reference" "$out/cases.tsv" > "$out/haskell.tsv"
java -version > "$out/jvm-version.log" 2>&1
java -Xmx768m -cp "$cp" clojure.main "$d/exact.clj" records "$out/cases.tsv" > "$out/clojure.tsv" 2> "$out/clojure.err"
cmp "$out/clojure.tsv" "$out/haskell.tsv"
cmp "$out/haskell.tsv" "$a/replay/haskell.tsv"
test "$(wc -l < "$out/clojure.tsv")" = 823
java -Xmx768m -cp "$cp" clojure.main "$d/exact.clj" negative > "$out/negative.log" 2>&1
grep -Fx 'NEGATIVE_CONTROLS=6/6' "$out/negative.log"
(cd "$out";sha256sum cases.tsv haskell.tsv clojure.tsv negative.log > replay.sha256)
printf 'FIELD_EXACT_RECORDS\t823/823\nFIELD_NEGATIVE_CONTROLS\t6/6\n' > "$out/qualification.tsv"
cat "$out/qualification.tsv"
