#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
dir="$root/verify/governance"
if [ "$#" -ne 1 ]; then echo "usage: check.sh PATH_TO_PINNED_SOVEREIGN_UTQC_CHECKOUT" >&2; exit 2; fi
repo=$(CDPATH= cd -- "$1" && pwd)
pin=1071e10357339c28f8443c98d6c456a7d1715812
test "$(git -C "$repo" rev-parse HEAD)" = "$pin"
test -z "$(git -C "$repo" status --porcelain)"
if [ -f "$repo/quantum/utqc/Cargo.toml" ]; then upstream="$repo/sovereign-utqc"; else upstream="$repo"; fi
case "$upstream" in *[!A-Za-z0-9_./-]*) echo "Use a checkout path containing only letters, digits, slash, dot, underscore or hyphen" >&2; exit 2;; esac
ghc=${GHC:-ghc}
cargo=${CARGO:-cargo}
for tool in "$ghc" "$cargo" rustc; do command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 1; }; done
"$ghc" --numeric-version
rustc --version
"$cargo" --version
tmp=$(mktemp -d "${TMPDIR:-/tmp}/governance-fidelity.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$tmp/target}"
(cd "$root" && sha256sum -c "$dir/source.sha256")
(cd "$upstream" && "$cargo" test --locked -p utqc-agent -p utqc-bdd -p utqc-linear -p utqc-worm -p utqc-core -p sovereign-covenant -p sovereign-hologram-runtime --lib) >"$tmp/original-governance.log" 2>&1 || { cat "$tmp/original-governance.log" >&2; exit 1; }
(cd "$upstream" && "$cargo" test --locked -p sovereign-field-simd -p sovereign-poly -p sovereign-resonance-word -p sovereign-prime-mask -p sovereign-boundary-lattice -p sovereign-pirtm -p utqc-quantum -p utqc-paper -p utqc-goldilocks --lib) >"$tmp/original-stages.log" 2>&1 || { cat "$tmp/original-stages.log" >&2; exit 1; }
{
 printf 'crate\tpassed\tfailed\n'
 awk '/Running unittests/{crate=$0;sub(/^.*\/deps\//,"",crate);sub(/^.*src\/lib.rs /,"",crate);sub(/-[0-9a-f]+\).*$/,"",crate)} /test result: ok\./{print crate "\t" $4 "\t" $6}' "$tmp/original-governance.log" "$tmp/original-stages.log" | LC_ALL=C sort
} > "$tmp/tests.tsv"
cmp "$tmp/tests.tsv" "$dir/evidence/original-tests.tsv"
for lane in governance linear-worm bdd-hologram stages; do
 out="$tmp/$lane"
 mkdir -p "$out/src" "$out/ghc"
 cp "$dir/probes/$lane/main.rs" "$out/src/main.rs"
 cp "$dir/probes/$lane/Cargo.lock" "$out/Cargo.lock"
 sed "s|@UPSTREAM@|$upstream|g" "$dir/probes/$lane/Cargo.toml.in" >"$out/Cargo.toml"
 (cd "$out" && "$cargo" run --locked --quiet) >"$out/rust.tsv" 2>"$out/rust.log" || { cat "$out/rust.log" >&2; exit 1; }
 "$ghc" --make -Wall -O0 -hide-all-packages -package base -outputdir "$out/ghc" \
   -i"$root/quantum/utqc/hs" -i"$root/compiler/pueir/common/src" -i"$root/compiler/pueir/native/circuit" \
   -i"$root/compiler/pueir/kernel/src" -i"$root/compiler/pueir/stages" -i"$root/verify/omega" -i"$root/runtime/vortex" \
   -o "$out/haskell-probe" "$dir/probes/$lane/Main.hs" >"$out/ghc.log" 2>&1 || { cat "$out/ghc.log" >&2; exit 1; }
 "$out/haskell-probe" >"$out/haskell.tsv"
 awk -v lane="$lane" '{print lane "\trust\t"$0}' "$out/rust.tsv"
 awk -v lane="$lane" '{print lane "\thaskell\t"$0}' "$out/haskell.tsv"
done >"$tmp/native-unsorted.tsv"
LC_ALL=C sort "$tmp/native-unsorted.tsv" > "$tmp/native.tsv"
cmp "$tmp/native.tsv" "$dir/evidence/native.tsv"
test -z "$(git -C "$repo" status --porcelain)"
printf 'ORIGINAL_TESTS='
awk -F '\t' 'NR>1{p+=$2;f+=$3}END{print p "/" p+f}' "$tmp/tests.tsv"
printf 'NATIVE_DIFFERENTIAL_RECORDS=%s\n' "$(wc -l < "$tmp/native.tsv")"
sha256sum "$tmp/native.tsv"
printf 'GOVERNANCE_FIDELITY_REPLAY=PASS\n'
