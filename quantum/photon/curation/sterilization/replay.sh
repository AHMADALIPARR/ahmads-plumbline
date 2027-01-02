#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" -eq 3 ] || { echo 'usage: replay.sh OLD_DEVELOPMENT_EXTRACT FRESH_GATE_EXTRACT NEW_OUTDIR' >&2;exit 2; }
old=$(realpath "$1");fresh=$(realpath "$2");mkdir "$3";out=$(realpath "$3")
umask 077;export LC_ALL=C GOTOOLCHAIN=local GOPROXY=off
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd);cd "$root"
d=quantum/photon/curation/sterilization;ghc=${GHC:-ghc};sbcl=${SBCL:-sbcl};go=${GO:-go};cxx=${CXX:-c++}
export GOCACHE=${GOCACHE:-$out/gocache}
(cd "$old";sha256sum -c archive.sha256 > "$out/old-archive-check.log")
(cd "$fresh";sha256sum -c SHA256SUMS > "$out/fresh-archive-check.log")
sha256sum -c evidence/photon/validation/native-sources.sha256
sha256sum -c evidence/photon/validation/sources.sha256
perl "$d/prepare.pl" "$root" "$out/input" "$old"/CMS*-development-*/ "$fresh/fresh-batch"
i="$out/input";cp "$fresh/development/cert.tsv" "$i/cert.tsv"
(cd "$i";printf 'TRAINING_POLICY_V1\t%s\t%s\tOPAQUE_INTERNAL_RESEARCH\n' "$(sha256sum sources.tsv|cut -d' ' -f1)" "$(sha256sum reference.tsv|cut -d' ' -f1)" > policy.tsv)
anchor=$(sha256sum "$i/policy.tsv"|cut -d' ' -f1);printf '%s\n' "$anchor" > "$out/anchor.txt"
mkdir "$out/native"
"$ghc" --make -Wall -Werror -O2 -hide-all-packages -package base -icompiler/pueir/stages -iverify/omega -iquantum/photon/kinematics -outputdir "$out/native/stats-build" -main-is Validation -o "$out/native/validation" quantum/photon/statistics/Validation.hs quantum/photon/kinematics/Photon.hs > "$out/native/build.log" 2>&1
"$ghc" --make -Wall -Werror -O2 -hide-all-packages -package base -outputdir "$out/native/hs-build" -o "$out/native/photon-hs" quantum/photon/kinematics/Photon.hs > "$out/native/hs-build.log" 2>&1
"$cxx" -std=c++17 -Wall -Wextra -Werror -O2 quantum/photon/kinematics/photon.cpp -o "$out/native/photon-cpp"
for batch in "$old"/CMS*-development-*/ "$fresh/fresh-batch";do
 dest="$out/native/$(basename "$batch")";mkdir "$dest";cp "$batch/events.tsv" "$batch/summary.tsv" "$dest/"
 sh quantum/photon/statistics/replay-batch.sh "$dest" "$out/native/validation" "$out/native/photon-hs" "$out/native/photon-cpp"
 cmp "$dest/validation.tsv" "$batch/validation.tsv";cmp "$dest/haskell.tsv" "$batch/haskell.tsv";cmp "$dest/cpp.tsv" "$batch/cpp.tsv"
done
(cd compiler/pueir/kernel/go;"$go" build -buildvcs=false -o "$out/pueir" .;"$go" test -buildvcs=false ./... > "$out/go-test.log";"$go" vet ./... > "$out/go-vet.log")
b="$out/pueir"
"$b" --photon-admit "$i/policy.tsv" "$anchor" "$i/sources.tsv" "$i/reference.tsv" "$i/cert.tsv" "$i/receipts.tsv" "$i/candidates.tsv" "$out/admitted" > "$out/admission.tsv"
"$b" --photon-check "$i/policy.tsv" "$anchor" "$i/sources.tsv" "$i/reference.tsv" "$i/cert.tsv" "$i/receipts.tsv" "$out/admitted/observations.bin" "$out/readback" > "$out/readback.tsv"
for k in observations.bin qualified.tsv typed-records.tsv observations.tsv;do cmp "$out/admitted/$k" "$out/readback/$k";done
for row in 'MEASURED 46' 'SIMULATED 2318' 'REJECTED 0' 'MEASURED_SCANNED_ACCOUNTED 300000' 'SIMULATED_SCANNED_ACCOUNTED 160000' 'FULL_RECEIPT_FILE 50000';do set -- $row;grep -Fx "$(printf '%s\t%s' "$1" "$2")" "$out/admission.tsv";done
sort "$i/candidates.tsv" > "$out/candidate.sorted";sort "$out/readback/observations.tsv" > "$out/readback.sorted";cmp "$out/candidate.sorted" "$out/readback.sorted"
sh "$d/negative.sh" "$out" > "$out/negative-controls.tsv"
m="$out/memory";mkdir "$m";perl "$d/persist.pl" "$out" "$m"
"$ghc" --make -O2 -Wall -Werror -hide-all-packages -package base -outputdir "$out/qa-build" -o "$out/qa-reference" kernel/inhibition/Reference.hs > "$out/qa-build.log" 2>&1
"$out/qa-reference" "$m/qa-fixture.tsv" "$m/expected.tsv" "$m/expected-events.tsv" "$m/expected-spec.tsv"
mkdir "$m/restored"
"$sbcl" --script runtime/orchestrator/training/bio001/memory.lisp "$m/qa-fixture.tsv" "$m/ledger.tsv" "$m/events.tsv" "$m/spec.tsv" "$m/photon.core" "$m/active.tsv" "$m/graph.json" "$m/controller.json" "$m/lineage.json" "$(cat "$m/last.txt")" > "$m/save.log" 2>&1
cmp "$m/ledger.tsv" "$m/expected.tsv";cmp "$m/events.tsv" "$m/expected-events.tsv";cmp "$m/spec.tsv" "$m/expected-spec.tsv"
"$sbcl" --core "$m/photon.core" "$m/restored" > "$m/restore.log" 2>&1
for k in graph controller lineage;do cmp "$m/$k.json" "$m/restored/$k.json";done
cmp "$m/active.tsv" "$m/restored/active.tsv";grep -Fx BIO_FRESH_OBSERVATION "$m/restored/fresh.tsv";grep -Fx "$(printf 'ACTION\tBIO_COMMIT\tDENIED\t0')" "$m/ledger.tsv"
perl -MJSON::PP -MMIME::Base64 -MDigest::SHA=sha256_hex -0777 -ne 'my $a=decode_json($_);my $b=decode_base64($a->{binary});die "digest" unless sha256_hex($b) eq $a->{sha256};print $b' "$m/restored/controller.json" > "$m/restored/observations.bin"
cmp "$m/restored/observations.bin" "$out/admitted/observations.bin"
"$b" --photon-check "$i/policy.tsv" "$anchor" "$i/sources.tsv" "$i/reference.tsv" "$i/cert.tsv" "$i/receipts.tsv" "$m/restored/observations.bin" "$m/restored/readback" > "$m/restored/check.tsv"
for f in observations.bin qualified.tsv typed-records.tsv observations.tsv;do cmp "$m/restored/readback/$f" "$out/admitted/$f";done
(cd "$out";sha256sum input/* anchor.txt admission.tsv readback.tsv admitted/* readback/* candidate.sorted readback.sorted negative-controls.tsv negative/admit.tsv negative/admitted/quarantine.tsv memory/*.json memory/qa-fixture.tsv memory/ledger.tsv memory/events.tsv memory/spec.tsv memory/active.tsv memory/restored/*.json memory/restored/active.tsv memory/restored/fresh.tsv memory/restored/observations.bin memory/restored/check.tsv memory/restored/readback/* > canonical.sha256;sha256sum -c canonical.sha256 >/dev/null)
cat "$out/admission.tsv"
