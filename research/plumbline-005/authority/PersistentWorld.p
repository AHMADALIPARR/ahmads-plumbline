;;; SOVEREIGN LEVIATHAN NODE LICENSE
;;; License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
;;; SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
;;; Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
load 'world.p';

lvars rd = incharitem(discin('authority-head.txt'));
lvars anchor = rd();
unless isstring(anchor) and length(anchor) = 79 then
    mishap(0, 'INVALID AUTHORITY CHECKPOINT REFERENCE')
endunless;
unless rd() == termin then mishap(0, 'TRAILING CHECKPOINT INPUT') endunless;
start_world();
unless spawn_demon('demon-d3',1000) then mishap(0,'SPAWN FAILED') endunless;
anchor :: world_evidence -> world_evidence;
unless save_world('world.img') then mishap(0, 'SAVE FAILED') endunless;
write_world_state('checkpoint-state.txt');
sysexit();
