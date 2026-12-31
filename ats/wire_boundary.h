/*
 * SOVEREIGN LEVIATHAN NODE LICENSE
 * License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
 * SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
 * Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
 */
#ifndef PLUMB_WIRE_BOUNDARY_H
#define PLUMB_WIRE_BOUNDARY_H
int plumb_parse_id(const char *text);
int plumb_check_wire(int datum, int epoch, const char *digest,
                     const char *candidate, const char *reference);
#endif
