;;; SOVEREIGN LEVIATHAN NODE LICENSE
;;; License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
;;; SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
;;; Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
load 'world.p';

define require(test);
    unless test then mishap(0, 'JOURNAL TRANSITION MISMATCH') endunless;
enddefine;

define replay();
    lvars rd = incharitem(discin('lifecycle.journal'));
    lvars op, id, value, expected, rec, old_epoch, new_epoch, transitions = 0;
    until (rd() ->> op) == termin do
        if op == "START" then
            start_world();
            require(world_epoch = 1);
        elseif op == "SPAWN" then
            rd() -> id; rd() -> value; rd() -> expected;
            require(spawn_demon(id, value) = (expected = 1));
        elseif op == "EXECUTE" then
            rd() -> id; rd() -> value; rd() -> expected;
            require(execute_demon(id, value) = (expected = 1));
        elseif op == "PRUNE" then
            rd() -> value; rd() -> expected;
            require(prune_demon(value) = expected);
        elseif op == "EVIDENCE" then
            rd() -> value;
            require(isstring(value));
            value :: world_evidence -> world_evidence;
        elseif op == "QUIESCE" then
            quiesce_workers();
        elseif op == "RESTORE" then
            rd() -> value; rd() -> old_epoch; rd() -> new_epoch; rd() -> id;
            require(world_epoch = old_epoch and new_epoch = old_epoch + 1);
            require(length(world_demons) = 1);
            find_demon(id) -> rec;
            require(rec /== false);
            require(demon_status(rec) = 'quiesced' and value < demon_expiry(rec));
            new_epoch -> world_epoch;
            replace_demon(demon_record(id, demon_expiry(rec), 'idle', demon_evidence(rec)));
        else
            mishap(op, 1, 'UNKNOWN JOURNAL TOKEN');
        endif;
        transitions + 1 -> transitions;
    enduntil;
    require(transitions = 13);
    write_world_state('replay-state.txt');
    'JOURNAL_TRANSITIONS=13' =>
enddefine;

replay();
sysexit();
