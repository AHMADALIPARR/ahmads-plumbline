#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
set -eu
export LC_ALL=C
[ "$#" -ge 3 ] || { echo 'usage: check-gates.sh CERT.tsv NEW_OUTPUT.tsv DEVELOPMENT_BATCH_DIR...' >&2;exit 2; }
cert=$(realpath "$1");out=$2;shift 2
[ ! -e "$out" ] && [ ! -e "$out.partial" ] || exit 2
root=$(CDPATH= cd -- "$(dirname -- "$0")/../../.." && pwd)
(cd "$root";sha256sum -c evidence/photon/validation/sources.sha256 >&2;sha256sum -c evidence/photon/validation/native-sources.sha256 >&2)
[ "$(sha256sum "$cert"|cut -d' ' -f1)" = c21ff06ac880a17ce01fab9618c785cb26482aea745ca0ded7b1a1c9cb66ae93 ] || { echo "GATE=REJECTED_CERTIFICATION_SOURCE" >&2;exit 1; }
# A partial report is not a passed gate. No automated commit or physical claim.
if perl "$root/quantum/photon/receipts/audit.pl" "$root" "$cert" "$@" > "$out.partial";then
 mv "$out.partial" "$out"
else
 printf 'GATE=REJECTED\n' >&2
 exit 1
fi
