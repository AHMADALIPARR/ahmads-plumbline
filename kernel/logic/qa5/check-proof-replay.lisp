;;; check-proof-replay.lisp -- Replay the CORRECTED Socrates derivation.
;;;
;;; Theory (corrected, see docs/qa5-verified-trace.txt):
;;;   C1 {ANIMAL(SOCRATES)}
;;;   C2 {¬ANIMAL(X), MORTAL(X)}
;;;   C3 {¬MORTAL(SOCRATES)}            (negated query)
;;; Derivation:
;;;   R1 = resolve(C2, C3) = {¬ANIMAL(SOCRATES)}   [X := SOCRATES]
;;;   R2 = resolve(C1, R1) = {}                    [empty clause]
;;; QA5 variant (query MORTAL(X)):
;;;   Q  = {ANSWER(X), ¬MORTAL(X)}
;;;   R1'= {ANSWER(X), ¬ANIMAL(X)}  R2' = {ANSWER(SOCRATES)}
;;;
;;; The historical src/Franz/proof-popped.txt records different
;;; clauses 4 and 5. Those are INVALID and are NOT reproduced here:
;;; its clause 4 {(ANSWER YES), ¬ANIMAL(X), MORTAL(X)} is not a
;;; resolvent of any pair of C1/C2/C3, and resolving it against C1
;;; does not yield the empty clause. This script proves both facts
;;; instead of reproducing the recorded trace.
;;;
;;; Run with:  sbcl --script src/Franz/check-proof-replay.lisp
;;; or via:    make check-proof-replay
;;; Writes the verified trace to docs/qa5-verified-trace.txt and
;;; exits nonzero if any replay step fails.

(load (merge-pathnames "qa5-core.lisp" (or *load-pathname* *default-pathname-defaults*)))

(defvar *passed* 0)
(defvar *failed* 0)
(defvar *failures* nil)

(defun run-check (num name thunk)
  (handler-case
      (if (funcall thunk)
          (progn (incf *passed*) (format t "PASS ~2,'0D ~A~%" num name))
          (progn (incf *failed*) (push num *failures*)
                 (format t "FAIL ~2,'0D ~A~%" num name)))
    (error (e)
      (incf *failed*) (push num *failures*)
      (format t "FAIL ~2,'0D ~A (error: ~A)~%" num name e))))

(defmacro check (num name &body body)
  `(run-check ,num ,name (lambda () ,@body)))

(defun v (name) (make-var name))
(defun c (name) (make-const name))
(defun p (pred &rest args) (make-pos pred args))
(defun n (pred &rest args) (make-neg pred args))
(defun cl (&rest lits) (make-clause lits))
(defun ids (clauses) (mapcar #'clause-id clauses))

(reset-reactive)
(reset-engine)
(defvar *c1* (add-clause (cl (p 'ANIMAL (c 'SOCRATES)))))
(defvar *c2* (add-clause (cl (n 'ANIMAL (v 'X)) (p 'MORTAL (v 'X)))))
(defvar *c3* (add-clause (cl (n 'MORTAL (c 'SOCRATES)))))
(defvar *r1* nil)
(defvar *r2* nil)
(defvar *proof-text* nil)

(check 01 "theory clauses have ids 1, 2, 3 in order"
  (equal (ids (list *c1* *c2* *c3*)) '(1 2 3)))

(check 02 "step R1: resolve(C2, C3) is exactly {¬ANIMAL(SOCRATES)}"
  (let ((res (resolve *c2* *c3*)))
    (and (= (length res) 1)
         (equal (clause-lits (car res)) (list (n 'ANIMAL (c 'SOCRATES))))
         (equal (ids (clause-parents (car res))) '(2 3))
         (progn (setq *r1* (car res)) t))))

(check 03 "step R1 substitution is X := SOCRATES (one binding)"
  (let ((subst (getf (clause-derivation *r1*) :substitution)))
    (and (= (length subst) 1)
         (equal (cdar subst) (c 'SOCRATES)))))

(check 04 "step R2: resolve(C1, R1) is exactly the empty clause"
  (let ((res (resolve *c1* *r1*)))
    (and (= (length res) 1)
         (clause-empty-p (car res))
         (equal (ids (clause-parents (car res))) '(1 4))
         (progn (setq *r2* (car res)) t))))

(check 05 "full search re-derives the same empty clause"
  (reset-engine)
  (add-clause (cl (p 'ANIMAL (c 'SOCRATES))))
  (add-clause (cl (n 'ANIMAL (v 'X)) (p 'MORTAL (v 'X))))
  (add-clause (cl (n 'MORTAL (c 'SOCRATES))))
  (let ((empty (resolution-search)))
    (and empty (clause-empty-p empty)
         (eq *search-stop-reason* 'EMPTY-CLAUSE)
         (proof-ancestry-valid-p empty)
         (setq *proof-text* (serialise-proof empty))
         (search "Clause 4: (POS MORTAL (CONST SOCRATES)) <= (1,2)" *proof-text*))))

(check 06 "historical clause 4 is not a resolvent of C1/C2/C3"
  (reset-engine)
  (let* ((c1 (add-clause (cl (p 'ANIMAL (c 'SOCRATES)))))
         (c2 (add-clause (cl (n 'ANIMAL (v 'X)) (p 'MORTAL (v 'X)))))
         (c3 (add-clause (cl (n 'MORTAL (c 'SOCRATES)))))
         (claimed-4 (cl (p 'ANSWER (c 'YES))
                        (n 'ANIMAL (v 'X)) (p 'MORTAL (v 'X))))
         (all-resolvents
           (append (resolve c1 c2) (resolve c1 c3) (resolve c2 c3))))
    (and (not (member (canonical-clause-form claimed-4)
                      (mapcar #'canonical-clause-form all-resolvents)
                      :test #'equal))
         ;; ...and resolving claimed-4 against C1 does NOT give the
         ;; empty clause the historical trace claims (clause 5):
         ;; it gives {ANSWER(YES), MORTAL(SOCRATES)}.
         (let ((res (resolve claimed-4 c1)))
           (and (= (length res) 1)
                (not (clause-empty-p (car res)))
                (equal (clause-lits (car res))
                       (list (p 'ANSWER (c 'YES))
                             (p 'MORTAL (c 'SOCRATES)))))))))

(check 07 "QA5 variant: query MORTAL(X) answers ANSWER(SOCRATES)"
  (reset-engine)
  (add-clause (cl (p 'ANIMAL (c 'SOCRATES))))
  (add-clause (cl (n 'ANIMAL (v 'X)) (p 'MORTAL (v 'X))))
  (let ((answers (qa5-ask (list (p 'MORTAL (v 'X))))))
    (and (equal answers (list (list (c 'SOCRATES))))
         ;; the unit ANSWER clause has valid ancestry
         (some #'(lambda (clause)
                   (and (= (length (clause-lits clause)) 1)
                        (equal (clause-lits clause)
                               (list (p 'ANSWER (c 'SOCRATES))))
                        (proof-ancestry-valid-p clause)))
               *clause-set*))))

;;; --- write the verified trace ---
(let* ((out-path (merge-pathnames "../../../docs/qa5-verified-trace.txt"
                                  (or *load-pathname* *default-pathname-defaults*)))
       (trace (format nil "QA5 VERIFIED TRACE (Socrates) -- corrected derivation~%~
===========================================================~%~
This trace was produced by kernel/logic/qa5/check-proof-replay.lisp.~%~
It is a SEPARATELY IDENTIFIED verified execution trace. It does~%~
not overwrite or reproduce kernel/logic/qa5/proof-popped.txt, whose~%~
recorded clauses 4-5 are invalid (see INVALIDITY NOTE below).~%~
~%~
THEORY~%~
  C1 (id 1): {ANIMAL(SOCRATES)}~%~
  C2 (id 2): {¬ANIMAL(X), MORTAL(X)}~%~
  C3 (id 3): {¬MORTAL(SOCRATES)}   [negated query: MORTAL(SOCRATES)]~%~
~%~
REFUTATION DERIVATION~%~
  R1 (id 4) = resolve(C2, C3) = {¬ANIMAL(SOCRATES)}   [X := SOCRATES]~%~
  R2 = resolve(C1, R1) = {}   [empty clause; id 5 in the step replay,~%~
  id 9 in the full search, whose intermediate resolvents consume ids]~%~
~%~
SERIALISED PROOF (from the search; ids are search-assigned):~%~
~A~%~
QA5 VARIANT (query MORTAL(X)):~%~
  Q  = {ANSWER(X), ¬MORTAL(X)}~%~
  R1'= {ANSWER(X), ¬ANIMAL(X)}~%~
  R2'= {ANSWER(SOCRATES)}~%~
  Answer: ANSWER(SOCRATES)~%~
~%~
INVALIDITY NOTE (historical proof-popped.txt, preserved unchanged):~%~
  Its clause 4 {(POS ANSWER (CONST YES)), (NEG ANIMAL (VAR X)),~%~
  (POS MORTAL (VAR X))} is not a resolvent of any pair of C1, C2, C3~%~
  (it introduces ANSWER and MORTAL(X) with no parent that contains~%~
  them), and resolving it against C1 yields~%~
  {ANSWER(YES), MORTAL(SOCRATES)}, not the empty clause its clause 5~%~
  claims. The historical artifact is preserved; this corrected~%~
  derivation replaces it for verification purposes.~%~
~%~
REPLAY STATUS: ~A (~D passed, ~D failed)~%~%"
                          (or *proof-text* "NOT RECOMPUTED IN THIS RUN")
                          (if (zerop *failed*) "PASS" "FAIL")
                          *passed* *failed*)))
  (ensure-directories-exist out-path)
  (with-open-file (out out-path :direction :output :if-exists :supersede)
    (write-string trace out))
  (format t "Verified trace written to ~A~%" out-path))

(format t "~&PROOF REPLAY CHECKS PASSED: ~D~%PROOF REPLAY CHECKS FAILED: ~D~%" *passed* *failed*)
(finish-output)
#+sbcl (sb-ext:exit :code (if (zerop *failed*) 0 1))
#-sbcl (quit)
