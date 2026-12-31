/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
 * Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust. */
#include "wire_boundary.h"
int main(int argc, char **argv) {
    if (argc != 6) return 2;
    return plumb_check_wire(plumb_parse_id(argv[1]), plumb_parse_id(argv[2]),
                            argv[3], argv[4], argv[5]) ? 0 : 1;
}
