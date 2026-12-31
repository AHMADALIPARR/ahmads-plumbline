#!/bin/sh
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
lean_bin=${LEAN:-lean}
[ -n "${LEAN_PATH:-}" ] || { echo "BLOCKED: pinned Mathlib LEAN_PATH required"; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
cp "$here"/SomaticTypes.lean "$here"/SomaticTheorems.lean "$work/"
export LEAN_PATH="$work:$LEAN_PATH"
cd "$work"
"$lean_bin" -o SomaticTypes.olean SomaticTypes.lean
awk '/^theorem /{print "#print axioms SomaticModel." $2}' SomaticTheorems.lean >> SomaticTheorems.audit
expected=$(wc -l < SomaticTheorems.audit)
cat SomaticTheorems.audit >> SomaticTheorems.lean
if ! "$lean_bin" SomaticTheorems.lean > lean.log 2>&1; then cat lean.log; exit 1; fi
cat lean.log
[ "$(grep -Ec 'depends on axioms:|does not depend on any axioms' lean.log)" -eq "$expected" ]
! grep -Eq "sorryAx|declaration uses 'sorry'|^.*error:" lean.log
awk '/depends on axioms:/{s=$0;sub(/^.*depends on axioms: *\[/,"",s);sub(/\].*$/,"",s);gsub(/ /,"",s);n=split(s,a,",");for(i=1;i<=n;i++)if(a[i]!=""&&a[i]!="propext"&&a[i]!="Classical.choice"&&a[i]!="Quot.sound")exit 1}' lean.log
printf 'SOMATIC_CONDITIONAL_AND_NEGATIVE_PROOFS=%s\n' "$expected"
