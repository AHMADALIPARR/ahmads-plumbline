#!/bin/sh
# Post-evaluation integrity only; not a learning lane or changed cost model.
set -eu
[ "$#" -eq 1 ] || { echo 'usage: seal-evidence.sh COMPLETED_REPLAY' >&2;exit 2; }
out=$(realpath "$1")
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../../../../.." && pwd)
cd "$root"
ghc=${GHC_BIN:-ghc}
b=$(mktemp -d);trap 'rm -rf "$b"' EXIT HUP INT TERM
# Reuse existing #80 wrapper verbatim except fixed artifact list.
sed 's@^files=.*@files=["canonical.sha256","masks.tsv","cost-policy.tsv","prior/cache.tsv","prior/admission/admitted/positive.bin","prior/admission/admitted/qualified.tsv","prior/provenance.json","metrics.tsv","aggregate.tsv","seed-hashes.tsv","unique/admitted/positive.bin","unique/admitted/qualified.tsv"]@' runtime/orchestrator/training/morphogenesis/ternary-agent/composition/Seal.hs > "$b/Seal.hs"
"$ghc" -O2 -hide-all-packages -package base -iruntime/vortex -icompiler/pueir/common/src -outputdir "$b" -o "$b/worm" "$b/Seal.hs"
cd "$out"
sha256sum -c canonical.sha256 >/dev/null
test ! -e worm_chain.txt
"$b/worm" create > anchor.tsv
"$b/worm" verify "$(cat anchor.tsv)" > anchored-readback.tsv
cmp anchor.tsv anchored-readback.tsv
test "$(cut -d' ' -f1 anchor.tsv)" = 12
test "$(sha256sum worm_chain.txt|cut -d' ' -f1)" = "$(cut -d' ' -f3 anchor.tsv)"
cat anchor.tsv
