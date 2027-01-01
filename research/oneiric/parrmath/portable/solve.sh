#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
[ "$#" = 3 ] || { echo 'usage: solve.sh BUILT_ADAPTER INPUT_NEW_QUERY_FILE NEW_RESULT_DIRECTORY' >&2;exit 2; }
adapter=$(realpath "$1");input=$(realpath "$2");mkdir "$3";out=$(realpath "$3")
"$adapter" smt < "$input" > "$out/translated.txt"
kind=$(head -1 "$out/translated.txt")
case "$kind" in
 UNKNOWN) printf 'UNKNOWN\tUNADMITTED\n';exit 0;;
 IDENTITY|FEASIBILITY) ;;
 *) exit 1;;
esac
sed '1d' "$out/translated.txt" > "$out/query.smt2"
rc=0
timeout 10 "${Z3:-z3}" -T:5 -smt2 "$out/query.smt2" > "$out/z3.stdout" 2> "$out/z3.stderr" || rc=$?
printf '%s\n' "$rc" > "$out/z3.exit"
if [ "$rc" != 0 ] || [ -s "$out/z3.stderr" ]; then printf 'UNKNOWN\tUNADMITTED\n';exit 0;fi
case "$kind:$(cat "$out/z3.stdout")" in
 IDENTITY:unsat) printf 'IDENTITY_VERIFIED\tUNADMITTED\n';;
 IDENTITY:sat) printf 'COUNTEREXAMPLE_EXISTS\tUNADMITTED\n';;
 FEASIBILITY:unsat) printf 'INFEASIBLE\tUNADMITTED\n';;
 FEASIBILITY:sat) printf 'FEASIBLE\tUNADMITTED\n';;
 *) printf 'UNKNOWN\tUNADMITTED\n';;
esac
