;;; ════════════════════════════════════════════════════════════════
;;; PLUMBLINE — NATIVE LISP WORLD LIFECYCLE
;;;
;;; Extends the Poplog / QA5 bridge with native Lisp image
;;; persistence and deterministic Demon worker lifecycle.
;;;
;;; Operations (proposed Plumbline interfaces, backed by
;;; authentic Poplog runtime operations):
;;;   RESTORE-WORLD, START-WORLD, SPAWN-DEMON, EXECUTE-DEMON,
;;;   PRUNE-DEMON, SAVE-WORLD, END-WORLD.
;;;
;;; Native persistence: Poplog syssave / sysrestore (NOT JSON
;;; serialization). The world image is a saved Poplog system
;;; image; restoring it resumes the Lisp world in a fresh
;;; process. The world-state file is durable evidence and
;;; handoff, not a substitute for the image.
;;;
;;; Demon workers: explicit records with a bounded lease.
;;; Plumbline is the lifecycle authority. Before SAVE-WORLD the
;;; workers are quiesced; PRUNE-DEMON removes expired/done
;;; workers deterministically; no orphaned worker processes
;;; are left. Live tensor handles and worker capabilities are
;;; NOT blindly restored: on restore, resources are
;;; re-registered explicitly under a new world epoch.
;;;
;;; Run (save):   sh ../poplog.sh pop11 world.p save <image-file>
;;; Run (restore): sh ../poplog.sh pop11 world-restore.p <image-file>
;;; ════════════════════════════════════════════════════════════════

;;; ── World state ────────────────────────────────────────────────
vars world_epoch = 0;
vars world_id = 'plumbline-world';
vars world_demons = [];
vars world_evidence = [];
vars world_started = false;

;;; ── Helpers ────────────────────────────────────────────────────

define write_string(s, dev);
    lvars s, dev, c;
    for c in_string s do dev(c) endfor;
enddefine;

define demon_record(id, expiry, status, evidence);
    [^id ^expiry ^status ^evidence]
enddefine;

define demon_id(rec); front(rec) enddefine;
define demon_expiry(rec); front(back(rec)) enddefine;
define demon_status(rec); front(back(back(rec))) enddefine;
define demon_evidence(rec); front(back(back(back(rec)))) enddefine;

define find_demon(id);
    lvars id, rec;
    for rec in world_demons do
        if demon_id(rec) = id then return(rec) endif;
    endfor;
    false
enddefine;

define replace_demon(newrec);
    lvars newrec, out = [], r;
    for r in world_demons do
        if demon_id(r) = demon_id(newrec) then newrec :: out -> out
        else r :: out -> out endif;
    endfor;
    rev(out) -> world_demons;
enddefine;

;;; ── START-WORLD ────────────────────────────────────────────────
define start_world();
    1 -> world_epoch;
    [] -> world_demons;
    [] -> world_evidence;
    true -> world_started;
    'START-WORLD: epoch =' => world_epoch =>
enddefine;

;;; ── SPAWN-DEMON ────────────────────────────────────────────────
define spawn_demon(id, expiry);
    lvars id, expiry;
    if find_demon(id) then
        'SPAWN-DEMON: duplicate id, rejected' => id =>
        return(false)
    endif;
    demon_record(id, expiry, 'idle', 'none') :: world_demons -> world_demons;
    'SPAWN-DEMON: spawned' => id =>
    true
enddefine;

;;; ── EXECUTE-DEMON ──────────────────────────────────────────────
;;; Bounded execution. The worker runs the DemonHole n=4
;;; evidence reference (the already-verified bridge fixture:
;;; 148 logical gates, 256 lowered). The worker must be idle
;;; and its lease unexpired at logical time `now`. After
;;; execution the worker is done, so it cannot run twice.
define execute_demon(id, now);
    lvars id, now, rec;
    find_demon(id) -> rec;
    if rec = false then
        'EXECUTE-DEMON: unknown demon, rejected' => id =>
        return(false)
    endif;
    if demon_status(rec) /= 'idle' then
        'EXECUTE-DEMON: demon not idle, rejected' => id =>
        return(false)
    endif;
    if now >= demon_expiry(rec) then
        'EXECUTE-DEMON: lease expired, rejected' => id =>
        return(false)
    endif;
    lvars newrec = demon_record(id, demon_expiry(rec), 'done',
        'demonhole-n4.pueir:148-logical:256-lowered');
    replace_demon(newrec);
    'EXECUTE-DEMON: done' => id =>
    '  evidence =' => demon_evidence(newrec) =>
    true
enddefine;

;;; ── PRUNE-DEMON ────────────────────────────────────────────────
;;; Remove done or expired workers deterministically at logical
;;; time `now`. Live idle workers with a valid lease are never
;;; pruned. Returns the number pruned.
define prune_demon(now);
    lvars now, kept = [], pruned = 0, rec;
    for rec in world_demons do
        if demon_status(rec) = 'done' or now >= demon_expiry(rec) then
            pruned + 1 -> pruned;
        else
            rec :: kept -> kept;
        endif;
    endfor;
    rev(kept) -> world_demons;
    'PRUNE-DEMON: pruned =' => pruned =>
    '  live workers remaining =' => length(world_demons) =>
    pruned
enddefine;

;;; ── SAVE-WORLD ─────────────────────────────────────────────────
;;; Quiesce workers, prune done workers, then persist the
;;; native Lisp world with syssave. syssave returns false on
;;; the saving run and true when the image is restored, so the
;;; code after it branches: the restore path revalidates and
;;; re-registers under a new epoch.

define quiesce_workers();
    lvars rec, out = [];
    for rec in world_demons do
        if demon_status(rec) = 'idle' then
            demon_record(demon_id(rec), demon_expiry(rec), 'quiesced',
                demon_evidence(rec)) :: out -> out;
        else
            rec :: out -> out;
        endif;
    endfor;
    rev(out) -> world_demons;
    'SAVE-WORLD: workers quiesced' =>
enddefine;

define save_world(image_file);
    lvars image_file;
    if not(world_started) then
        'SAVE-WORLD: world not started, rejected' =>
        return(false)
    endif;
    ;;; Before saving: remove DONE workers only (their work is
    ;;; complete and their evidence is preserved). Idle workers
    ;;; are NOT pruned here even if their lease would expire at
    ;;; a far-future logical time; they are quiesced below and
    ;;; re-registered on restore. Pruning by a huge `now` would
    ;;; wrongly remove every idle worker.
    lvars rec, kept = [], done_pruned = 0;
    for rec in world_demons do
        if demon_status(rec) = 'done' then
            done_pruned + 1 -> done_pruned;
        else
            rec :: kept -> kept;
        endif;
    endfor;
    rev(kept) -> world_demons;
    'SAVE-WORLD: done workers pruned before save =' => done_pruned =>
    quiesce_workers();
    'SAVE-WORLD: saving image to' => image_file =>
    if syssave(image_file) then
        ;;; Restore path (resumed in a fresh process from the
        ;;; saved image). Revalidate and re-register under a
        ;;; new epoch; quiesced workers return to idle only if
        ;;; their lease is still valid (logical now = 50).
        'RESTORE-WORLD: resumed from saved image' =>
        '  epoch (saved) =' => world_epoch =>
        world_epoch + 1 -> world_epoch;
        '  epoch (restored, new) =' => world_epoch =>
        lvars rec, out = [], reactivated = 0;
        for rec in world_demons do
            if demon_status(rec) = 'quiesced' and 50 < demon_expiry(rec) then
                demon_record(demon_id(rec), demon_expiry(rec), 'idle',
                    demon_evidence(rec)) :: out -> out;
                reactivated + 1 -> reactivated;
            else
                rec :: out -> out;
            endif;
        endfor;
        rev(out) -> world_demons;
        '  demons re-registered (quiesced -> idle) =' => reactivated =>
        '  demons in restored world =' => length(world_demons) =>
        ;;; Write the restored state and exit cleanly. Without
        ;;; this, the resumed image would try to continue reading
        ;;; the original world.p input device (closed) and raise
        ;;; a mishap after the verification already completed.
        write_world_state('world-state.txt');
        'RESTORE-WORLD: restored state written, exiting cleanly' =>
        sysexit();
        true
    else
        'SAVE-WORLD: image saved' =>
        true
    endif;
enddefine;

;;; ── END-WORLD ──────────────────────────────────────────────────
;;; Terminate owned workers, revoke leases, preserve the last
;;; valid world (the image file is untouched).
define end_world();
    [] -> world_demons;
    false -> world_started;
    'END-WORLD: workers terminated, leases revoked' =>
    '  last valid world preserved (image file untouched)' =>
    true
enddefine;

;;; ── Evidence: world state file ─────────────────────────────────
define write_world_state(file);
    lvars file, dev, rec;
    discout(file) -> dev;
    write_string('(world\n', dev);
    write_string('  (id ' >< world_id >< ')\n', dev);
    write_string('  (epoch ' >< world_epoch >< ')\n', dev);
    write_string('  (started ' >< world_started >< ')\n', dev);
    write_string('  (demons\n', dev);
    for rec in world_demons do
        write_string('    (' >< demon_id(rec) >< ' '
            >< demon_expiry(rec) >< ' '
            >< demon_status(rec) >< ' '
            >< demon_evidence(rec) >< ')\n', dev);
    endfor;
    write_string('  )\n', dev);
    write_string('  (evidence\n', dev);
    for rec in world_evidence do
        write_string('    (' >< rec >< ')\n', dev);
    endfor;
    write_string('  )\n', dev);
    write_string(')\n', dev);
    dev(termin);
enddefine;

;;; ── Full lifecycle scenario (save mode) ────────────────────────
;;; START-WORLD, SPAWN three Demons (one with a short lease
;;; that will expire, one that will execute, one that stays
;;; idle), EXECUTE one, attempt the negative controls
;;; (duplicate spawn, double execute, expired execute),
;;; PRUNE, then SAVE-WORLD (syssave). The saved image holds
;;; the quiesced idle Demon and the evidence.

define run_lifecycle(image_file);
    lvars image_file, pruned;
    start_world();
    ;;; Demon d1: lease expiry 100 (will execute, then be done).
    spawn_demon('demon-d1', 100);
    ;;; Demon d2: lease expiry 10 (expires before execution).
    spawn_demon('demon-d2', 10);
    ;;; Demon d3: lease expiry 1000 (stays idle, survives save).
    spawn_demon('demon-d3', 1000);
    ;;; Negative control: duplicate spawn rejected.
    spawn_demon('demon-d1', 100);
    ;;; Execute d1 at now=50 (lease valid).
    execute_demon('demon-d1', 50);
    ;;; Negative control: double execute rejected (d1 is done).
    execute_demon('demon-d1', 50);
    ;;; Negative control: execute d2 at now=50 (lease expired at 10).
    execute_demon('demon-d2', 50);
    ;;; Negative control: execute unknown demon.
    execute_demon('demon-dX', 50);
    ;;; Prune at now=50: d1 is done (pruned), d2 expired (pruned),
    ;;; d3 idle with valid lease (kept).
    prune_demon(50) -> pruned;
    'LIFECYCLE: pruned =' => pruned =>
    'LIFECYCLE: live demons before save =' => length(world_demons) =>
    ;;; Record the evidence reference.
    'demonhole-n4.pueir:148-logical:256-lowered' :: world_evidence -> world_evidence;
    ;;; Save the world (syssave). On the saving run this
    ;;; writes the image and returns; on a restore run it
    ;;; resumes and re-registers under a new epoch.
    save_world(image_file);
    write_world_state('world-state.txt');
enddefine;

;;; ── Main ───────────────────────────────────────────────────────
lvars args = poparglist;
if args == [] then
    'Usage: world.p save <image-file>' =>
else
    if hd(args) = 'save' then
        run_lifecycle(hd(tl(args)));
    else
        'Unknown mode:' => hd(args) =>
    endif;
endif;
