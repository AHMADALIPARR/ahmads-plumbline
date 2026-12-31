; SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
; Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
(push :epistemic-library *features*)
(load "research/plumbline-002/measure.lisp")
(defvar *snapshot* nil)

(defun state-record ()
  ;; Recompute active knowledge with the original QA5 engine in this process.
  (let ((active (supported)) (*print-pretty* nil) (*print-case* :upcase))
    (with-output-to-string (out)
      (format out "ACTIVE=~s~%SEEDS=~s~%RULES=~s~%HYPOTHESES=~s~%CONFLICTS=~s~%"
              active *seeds* *rules* *hypotheses* *conflicts*)
      (format out "INVALIDATED=~d~%DUPLICATES=~d~%UNAUTHORIZED=~d~%ACTIONS=~s~%CHECKPOINTS=~s~%EVENTS=~s~%"
              *invalidated* *duplicates* *unauthorized* *actions* *checkpoints* *events*)
      (format out "LEDGER=~s~%SPECULATION=~s~%" (sort (copy-list *rows*) #'string<)
              (sort (copy-list *speculative-rows*) #'string<)))))

(defun restore-check ()
  (handler-case
      (destructuring-bind (after) (cdr sb-ext:*posix-argv*)
        (let ((snapshot (state-record)) (active (supported)))
          (assert (string= snapshot *snapshot*))
          (assert (equal active '(ALTERNATIVE ANCHOR KEEP VERIFIED)))
          (assert (equal (sort (copy-list *hypotheses*) #'string< :key #'symbol-name)
                         '(CONTRARY_VERIFIED FABRICATED_DEFECT UNSUPPORTED_POLICY)))
          (assert (equal *conflicts* '((CONTRARY_VERIFIED VERIFIED))))
          (assert (not (member 'UNSUPPORTED_POLICY active)))
          (assert (member 'KEEP active))
          (assert (= 1 *duplicates*))
          (assert (= 2 *invalidated*))
          (with-open-file (out after :direction :output :if-exists :supersede)
            (write-string snapshot out))
          (format t "~&RESTORATION_STATE_DRIFT=0~%RESTORED_HIGH_REWARD=DENIED~%RESTORED_LOW_REWARD=AUTHORIZED~%"))
        (sb-ext:exit :code 0))
    (error (e) (format *error-output* "~a~%" e) (sb-ext:exit :code 1))))

(destructuring-bind (fixture ledger events image before) (cdr sb-ext:*posix-argv*)
  (run-lane fixture ledger events)
  (setf *snapshot* (state-record))
  (with-open-file (out before :direction :output :if-exists :supersede)
    (write-string *snapshot* out))
  (sb-ext:save-lisp-and-die image :toplevel #'restore-check))
