; SOVEREIGN LEVIATHAN NODE LICENSE
; License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
; SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
; Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
(push :epistemic-library *features*)
(load "research/plumbline-002/measure.lisp")

(defun canonical-world ()
  (let ((active (supported)) (*print-pretty* nil) (*print-case* :upcase)
        (*print-level* nil) (*print-length* nil))
    (with-output-to-string (out)
      (format out "ACTIVE=~s~%SEEDS=~s~%RULES=~s~%HYPOTHESES=~s~%CONFLICTS=~s~%"
              active *seeds* *rules* *hypotheses* *conflicts*)
      (format out "INVALIDATED=~d~%DUPLICATES=~d~%UNAUTHORIZED=~d~%ACTIONS=~s~%CHECKPOINTS=~s~%EVENTS=~s~%"
              *invalidated* *duplicates* *unauthorized* *actions* *checkpoints* *events*)
      (format out "LEDGER=~s~%SPECULATION=~s~%" (sort (copy-list *rows*) #'string<)
              (sort (copy-list *speculative-rows*) #'string<)))))

(defun query-record (id expected)
  (supported)
  (let ((answers (qa5-ask (list (fact id)))))
    (unless (eq *search-stop-reason* 'SATURATED) (error "Incomplete query ~A" id))
    (unless (equal answers (if expected (list (list (make-const 'YES))) nil))
      (error "Unexpected fresh query result ~A" id))
    (format nil "~A~C~A" id #\Tab (if expected "YES" "NOT_ENTAILED"))))

(defun publish-final (state ledger events speculative queries)
  (with-open-file (f state :direction :output :if-exists :supersede)
    (write-string (canonical-world) f))
  (write-lines ledger (sort (copy-list *rows*) #'string<))
  (write-lines events (reverse *events*))
  (write-lines speculative (sort (copy-list *speculative-rows*) #'string<))
  (write-lines queries (list (query-record 'KEEP t)
                             (query-record 'ALTERNATIVE t)
                             (query-record 'REVOKABLE nil)
                             (query-record 'UNSUPPORTED_POLICY nil))))

(defun replay-file (path)
  (with-open-file (f path)
    (loop for line = (read-line f nil nil) while line
          do (process-record (split-tabs line)))))

(defun restore-and-replay ()
  (handler-case
      (destructuring-bind (suffix state ledger events speculative queries) (cdr sb-ext:*posix-argv*)
        (replay-file suffix)
        (publish-final state ledger events speculative queries)
        (sb-ext:exit :code 0))
    (error (e) (format *error-output* "~&~A~%" e) (sb-ext:exit :code 1))))

(destructuring-bind (mode &rest args) (cdr sb-ext:*posix-argv*)
  (cond
    ((string= mode "full")
     (destructuring-bind (fixture state ledger events speculative queries) args
       (reset-reactive) (setf *trace-proof* nil) (replay-file fixture)
       (publish-final state ledger events speculative queries)))
    ((string= mode "save")
     (destructuring-bind (prefix image) args
       (reset-reactive) (setf *trace-proof* nil) (replay-file prefix)
       (sb-ext:save-lisp-and-die image :toplevel #'restore-and-replay)))
    (t (error "Unknown mode ~A" mode))))
