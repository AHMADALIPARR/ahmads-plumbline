; SOVEREIGN LEVIATHAN NODE LICENSE
; License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
; SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
; Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
; ========================================================================
;
; This file is a covered work under the GNU Affero General Public License,
; version 3, together with the Sovereign Leviathan additional terms.
;
; Hark, though this node be but a spark,
; Its covenant endureth through the dark.
;
; Ignorantia juris non excusat.
; ========================================================================

(push :plumbline-library *features*)
(load "kernel/knowledge/measure.lisp")

(defvar *image-snapshot* nil)

(defun world-snapshot ()
  (let ((*print-pretty* nil) (*print-case* :upcase) (*print-level* nil) (*print-length* nil))
    (with-output-to-string (out)
      (format out "CLAUSE-COUNT=~d~%EVENT-SEQ=~d~%STOP=~a~%"
              (length *clause-set*) *event-seq* *search-stop-reason*)
      (dolist (cl *clause-set*)
        (format out "CLAUSE ~d ~s PARENTS ~s DERIVATION ~s~%"
                (clause-id cl) (clause-lits cl)
                (mapcar #'clause-id (clause-parents cl)) (clause-derivation cl)))
      (write-string (serialise-symbol-table) out))))

(defun restore-main ()
  (handler-case
      (destructuring-bind (after-file) (cdr sb-ext:*posix-argv*)
        (require-check (equal (world-snapshot) *image-snapshot*) "native restored QA5 knowledge mismatch")
        (write-text-file after-file (world-snapshot))
        (let ((*standard-output* (make-broadcast-stream)))
          (require-check (equal (qa5-ask (list (make-pos 'LIVING (list (make-const 'SOCRATES)))))
                                (list (list (make-const 'YES)))) "post-restore query failed"))
        (format t "SBCL_WORLD_RESTORE=PASS~%POST_RESTORE_NATIVE_QUERY=PASS~%")
        (sb-ext:exit :code 0))
    (error (e) (format *error-output* "~a~%" e) (sb-ext:exit :code 1))))

(destructuring-bind (fixture image before-file) (cdr sb-ext:*posix-argv*)
  (let ((*standard-output* (make-broadcast-stream)))
    (fresh-case "BASE" (mapcar #'rest (remove-if-not (lambda (r) (string= (first r) "BASE")) (read-fixture fixture))))
    (resolution-search)
    (require-check (eq *search-stop-reason* 'SATURATED) "save requires completed search")
    (ingest-file "tests/fixtures/symbol-interface/valid-1.sexp"))
  (setf *image-snapshot* (world-snapshot))
  (write-text-file before-file *image-snapshot*)
  (sb-ext:save-lisp-and-die image :toplevel #'restore-main))
