#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" -eq 1 ] || exit 2
mkdir -p "$1";b=$(realpath "$1")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../../../.." && pwd);cd "$root"
d=runtime/orchestrator/training/morphogenesis/ternary-agent/learning/blind
g=runtime/orchestrator/training/morphogenesis/ternary-agent/grammar
cell=runtime/orchestrator/training/morphogenesis/ternary-agent/cellular/canonicalization
e=runtime/orchestrator/training/morphogenesis/ternary-agent/learning/resident
cc=${CC:-cc}
sed 's/^int main(int argc,char \*\*argv){$/int life_native_regression_main(int argc,char **argv){/' "$g/life.c" > "$b/LifeNative.h"
sed 's/^int main(int argc,char \*\*argv){$/int cellular_regression_main(int argc,char **argv){/' "$cell/cellular.c" > "$b/CellularNative.h"
# The overlay replaces exactly one lookup loop; original compiler, constraint
# solving, cache parser and exhaustive forward verifier are unchanged.
awk '/^static int execute\(Program \*p,char f,const char \*s\)\{/{print "#include \"indexed-cache.h\"";includes++} /^ if\(mode==\x27C\x27\)\{/{if(++blocks==1){print;print "  if(!indexed_lookup(f,sig,&p,&got,hit))return \"UNKNOWN\";";skip=1;next}} skip && /^ \}/{print;skip=0;next} skip{next} {sub(/load_cache\(argv\[5\]\);/,"load_cache(argv[5]);index_cache();");print} END{if(blocks!=2||includes!=1||skip)exit 1}' "$d/learn.c" > "$b/learn-indexed.c"
for mode in linear indexed;do
 src="$d/learn.c";[ "$mode" = linear ] || src="$b/learn-indexed.c"
 "$cc" -std=c99 -O2 -Wall -Wextra -Werror -Wno-misleading-indentation -I"$b" -I"$g" -I"$e" "$src" -o "$b/$mode"
 "$cc" -std=c99 -O1 -Wall -Wextra -Werror -Wno-misleading-indentation -fsanitize=undefined -fno-sanitize-recover=all -I"$b" -I"$g" -I"$e" "$src" -o "$b/$mode-checked"
done
