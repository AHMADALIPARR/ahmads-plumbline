; SOVEREIGN LEVIATHAN NODE LICENSE
; License-ID: SL-AGPL3-001 | Covenant-Version: 1.0
; SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
; Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
(push :epistemic-library *features*)
(load "research/plumbline-002/measure.lisp")
(destructuring-bind (claim output) (cdr sb-ext:*posix-argv*)
  (unless (valid-id-p claim) (error "Invalid claim"))
  (reset-reactive)
  (setf *trace-proof* nil)
  (with-open-file (f "research/plumbline-002/fixtures.tsv")
    (loop for line = (read-line f nil nil) while line
          do (process-record (split-tabs line))))
  (let* ((id (intern claim))
         (active (supported))
         (proof (find-if (lambda (c)
                           (and (equal (clause-lits c)
                                       (list (make-pos 'ANSWER (list (make-const id)))))
                                (proof-ancestry-valid-p c))) *clause-set*))
         (conflict (assoc id *conflicts*))
         (valid (and (member id active) proof (not conflict)
                     (not (member id *hypotheses*)))))
    (with-open-file (f output :direction :output :if-exists :error)
      (format f "~a~%~a~%~a~%" claim (if valid "1" "0")
              (cond (valid "PROOF") (conflict "CONTRADICTORY")
                    ((member id *hypotheses*) "QUARANTINED")
                    (t "NOT_ENTAILED")))
      (when valid (write-string (serialise-proof proof) f)))))
