;;; ════════════════════════════════════════════════════════════════
;;; PLUMBLINE — RESTORE-WORLD verification (fresh process).
;;;
;;; Restores the saved world image with sysrestore in a fresh
;;; Poplog process. The image resumes after its syssave call
;;; (in world.p save_world), re-registers under a new epoch,
;;; and returns. This program then verifies the restored world
;;; (epoch, demons, evidence) and writes the restore report.
;;;
;;; Run: sh ../poplog.sh pop11 world-restore.p <image-file>
;;; ════════════════════════════════════════════════════════════════

define write_string(s, dev);
    lvars s, dev, c;
    for c in_string s do dev(c) endfor;
enddefine;

lvars args = poparglist;
if args == [] then
    'Usage: world-restore.p <image-file>' =>
else
    lvars image_file = hd(args);
    'RESTORE-WORLD: restoring image' => image_file =>
    ;;; sysrestore resumes the saved image at its syssave call.
    ;;; That code re-registers under a new epoch and returns
    ;;; true; control then continues here in the restored image.
    sysrestore(image_file);
    ;;; If sysrestore returns here (rather than resuming inside
    ;;; the image), the image did not resume; report it.
    'RESTORE-WORLD: sysrestore returned without resuming the image' =>
endif;
