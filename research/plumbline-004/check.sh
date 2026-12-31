#!/bin/sh
# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
sh "$here/check-ats.sh"
sh "$here/partition/check.sh" native
sh "$here/world-reconstruction/check.sh"
sh "$here/world-reconstruction/check-poplog.sh"
