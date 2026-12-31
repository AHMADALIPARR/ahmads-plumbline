/*
 * SOVEREIGN LEVIATHAN NODE LICENSE
 * License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
 * SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
 * Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
 */
#ifndef PLUMB_TRANSACTION_H
#define PLUMB_TRANSACTION_H
int plumb_prepare(const char *, const char *, const char *, const char *,
                  const char *, const char *, const char *, const char *, const char *, const char *, const char *);
int plumb_count(int index);
int plumb_publish(void);
void plumb_abort(void);
#endif
