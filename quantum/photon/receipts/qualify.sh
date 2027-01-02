#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
[ "$#" -ge 6 ] || { echo 'usage: qualify.sh CERT.tsv NEW_OUTDIR VALIDATION_BIN HASKELL_BIN CPP_BIN BATCH_DIR...' >&2;exit 2; }
cert=$(realpath "$1");mkdir "$2";out=$(realpath "$2")
validator=$(realpath "$3");hs=$(realpath "$4");cpp=$(realpath "$5");shift 5
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
# Source and selection checks remain separate from native numerical checks.
mkdir "$out/batches";i=0
for b do
 i=$((i+1));dest="$out/batches/$i";mkdir "$dest"
 cp "$b/events.tsv" "$b/summary.tsv" "$dest/"
 if [ -f "$b/receipts.tsv" ];then cp "$b/receipts.tsv" "$dest/";fi
 (cd "$dest";sha256sum events.tsv summary.tsv > original.sha256
  if [ -f receipts.tsv ];then sha256sum receipts.tsv >> original.sha256;fi)
 sh "$root/quantum/photon/statistics/replay-batch.sh" "$dest" "$validator" "$hs" "$cpp"
 (cd "$dest";sha256sum -c original.sha256)
done
sh "$root/quantum/photon/receipts/check-gates.sh" "$cert" "$out/gate.tsv" "$out/batches/"*
sha256sum "$validator" "$hs" "$cpp" > "$out/native-executables.sha256"
echo 'COMPUTATIONAL_EVIDENCE_GATE=PASS'
echo 'PHYSICAL_SIGNIFICANCE=WITHHELD'
