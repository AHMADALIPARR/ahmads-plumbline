#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
lane=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
out=${1:?new output directory required}
mkdir -p "$out"
test -z "$(ls -A "$out")"
out=$(CDPATH= cd -- "$out" && pwd)
coqc=${COQC:-coqc}
cp "$lane/formal/EventContracts.v" "$out/"
cd "$out"
"$coqc" --version >coq-version.txt
"$coqc" -Q . '' EventContracts.v >coqc.stdout 2>coqc.stderr
{ printf '%s\n' 'Require Import EventContracts.'; sed -nE 's/^(Lemma|Theorem) ([^ :]*).*/Print Assumptions \2./p' EventContracts.v; } >Audit.v
"$coqc" -Q . '' Audit.v >assumptions.txt 2>audit.stderr
test "$(grep -c '^Closed under the global context$' assumptions.txt)" -eq 7
test "$(wc -l < assumptions.txt)" -eq 7
printf '%s\n' 'Abstract footprint contracts: 7/7 closed under global context.'
