;;; check-qa5.lisp -- Native SBCL regression suite for qa5-core.lisp.
;;;
;;; Covers checks 01-27 of the Plumbline recovery mandate. Every check
;;; prints PASS/FAIL with its number; the suite exits nonzero if any
;;; check fails. Run with:  sbcl --script src/Franz/check-qa5.lisp
;;; or via:  make check-lisp
;;;
;;; No check passes by construction: each asserts a computed result
;;; against an independently stated expectation (including negative
;;; tests, which must fail appropriately).

(load (merge-pathnames "qa5-core.lisp" (or *load-pathname* *default-pathname-defaults*)))

(defvar *passed* 0)
(defvar *failed* 0)
(defvar *failures* nil)

(defun fresh ()
  (reset-reactive)
  (reset-engine))

(defun run-check (num name thunk)
  (handler-case
      (if (funcall thunk)
          (progn (incf *passed*)
                 (format t "PASS ~2,'0D ~A~%" num name))
          (progn (incf *failed*)
                 (push num *failures*)
                 (format t "FAIL ~2,'0D ~A~%" num name)))
    (error (e)
      (incf *failed*)
      (push num *failures*)
      (format t "FAIL ~2,'0D ~A (error: ~A)~%" num name e))))

(defmacro check (num name &body body)
  `(run-check ,num ,name (lambda () ,@body)))

;;; Term / literal / clause shorthands
(defun v (name) (make-var name))
(defun c (name) (make-const name))
(defun f (name &rest args) (make-fun name args))
(defun p (pred &rest args) (make-pos pred args))
(defun n (pred &rest args) (make-neg pred args))
(defun cl (&rest lits) (make-clause lits))

(defun socrates-theory ()
  "C1 {ANIMAL(SOCRATES)}, C2 {¬ANIMAL(X), MORTAL(X)} (fresh ids 1, 2)."
  (fresh)
  (add-clause (cl (p 'ANIMAL (c 'SOCRATES))))
  (add-clause (cl (n 'ANIMAL (v 'X)) (p 'MORTAL (v 'X)))))

(defun refutation-search ()
  "Socrates refutation: theory + negated query C3 {¬MORTAL(SOCRATES)}.
   Returns the empty clause, or NIL."
  (socrates-theory)
  (add-clause (cl (n 'MORTAL (c 'SOCRATES))))
  (resolution-search))

;;; 01 Constant equality
(check 01 "constant equality"
  (fresh)
  (let ((old *trail*))
    (and (unify (c 'A) (c 'A)) (eq *trail* old))))

;;; 02 Constant inequality
(check 02 "constant inequality"
  (fresh)
  (and (null (unify (c 'A) (c 'B)))
       (null *bindings*) (null *trail*)))

;;; 03 Variable binding
(check 03 "variable binding"
  (fresh)
  (and (unify (v 'X) (c 'A))
       (equal (qa5-deref (v 'X)) (c 'A))))

;;; 04 Repeated variable identity
(check 04 "repeated variable identity"
  (fresh)
  (let ((t1 (f 'F (v 'X) (v 'X)))
        (t2 (f 'F (c 'A) (c 'B)))
        (t3 (f 'F (c 'A) (c 'A))))
    (and (null (unify t1 t2))            ; X cannot be both A and B
         (null *bindings*)              ; ...and the failure rolled back
         (unify (f 'F (v 'X) (v 'X)) t3)
         (equal (qa5-deref (v 'X)) (c 'A)))))

;;; 05 Compound-term unification
(check 05 "compound-term unification"
  (fresh)
  (and (unify (f 'F (f 'G (v 'X)) (v 'Y))
              (f 'F (f 'G (c 'A)) (c 'B)))
       (equal (qa5-deref (v 'X)) (c 'A))
       (equal (qa5-deref (v 'Y)) (c 'B))))

;;; 06 Predicate mismatch
(check 06 "predicate mismatch"
  (fresh)
  (null (resolve (cl (p 'P (c 'A))) (cl (n 'Q (c 'A))))))

;;; 07 Arity mismatch
(check 07 "arity mismatch"
  (fresh)
  (and (cl (p 'P (c 'A)))               ; registers P/1
       (handler-case
           (progn (cl (p 'P (c 'A) (c 'B))) nil)
         (error () t))))

;;; 08 Occurs-check rejection
(check 08 "occurs-check rejection"
  (fresh)
  (and (null (unify (v 'X) (f 'F (v 'X))))
       (null (unify (v 'X) (f 'F (f 'G (v 'X)))))
       (null *bindings*)))

;;; 09 Failed-unification rollback
(check 09 "failed-unification rollback"
  (fresh)
  (and (null (unify (f 'F (v 'X) (c 'A))
                    (f 'F (c 'B) (c 'B))))
       (null *bindings*) (null *trail*)
       (equal (qa5-deref (v 'X)) (v 'X))))

;;; 10 Independent clause variables
(check 10 "independent clause variables"
  (fresh)
  (let* ((rule (cl (n 'P (v 'X)) (p 'Q (v 'X))))
         (r1 (resolve rule (cl (p 'P (c 'A)))))
         (r2 (resolve rule (cl (p 'P (c 'B))))))
    (and (= (length r1) 1) (= (length r2) 1)
         (equal (clause-lits (car r1)) (list (p 'Q (c 'A))))
         (equal (clause-lits (car r2)) (list (p 'Q (c 'B)))))))

;;; 11 Complementary literal resolution
(check 11 "complementary literal resolution"
  (fresh)
  (let ((res (resolve (cl (p 'P (c 'A))) (cl (n 'P (c 'A))))))
    (and (= (length res) 1) (clause-empty-p (car res)))))

;;; 12 Same-polarity rejection
(check 12 "same-polarity rejection"
  (fresh)
  (and (null (resolve (cl (p 'P (c 'A))) (cl (p 'P (c 'A)))))
       (null (resolve (cl (n 'P (c 'A))) (cl (n 'P (c 'A)))))))

;;; 13 Recursive substitution
(check 13 "recursive substitution"
  (fresh)
  (and (unify (v 'X) (f 'F (v 'Y)))
       (unify (v 'Y) (c 'A))
       (equal (apply-subst (v 'X)) (f 'F (c 'A)))
       (equal (apply-subst-lit (p 'P (v 'X))) (p 'P (f 'F (c 'A))))))

;;; 14 Multiple valid resolvents
(check 14 "multiple valid resolvents"
  (fresh)
  (let ((res (resolve (cl (p 'P (c 'A)) (p 'P (c 'B)))
                      (cl (n 'P (c 'A)) (n 'P (c 'B))))))
    (and (= (length res) 2)
         (member (list (p 'P (c 'B)) (n 'P (c 'B)))
                 (mapcar #'clause-lits res) :test #'equal)
         (member (list (p 'P (c 'A)) (n 'P (c 'A)))
                 (mapcar #'clause-lits res) :test #'equal))))

;;; 15 Empty-clause derivation
(check 15 "empty-clause derivation"
  (let ((empty (refutation-search)))
    (and empty (clause-empty-p empty)
         (eq *search-stop-reason* 'EMPTY-CLAUSE))))

;;; 16 Factoring
(check 16 "factoring"
  (and
   ;; direct: {P(X), P(A)} factors to {P(A)} under X=A
   (progn (fresh)
          (let ((factored (factor-lits (list (p 'P (v 'X)) (p 'P (c 'A))))))
            (and (= (length factored) 1)
                 (equal factored (list (p 'P (c 'A)))))))
   ;; inside resolution: resolving ¬Q(Z) against Q(A) in
   ;; {¬Q(Z), P(X), P(Y)} x {Q(A), ¬P(A)} leaves {P(X), P(Y), ¬P(A)},
   ;; which factors (X=Y) to a 2-literal resolvent containing ¬P(A).
   (progn (fresh)
          (let ((res (resolve (cl (n 'Q (v 'Z)) (p 'P (v 'X)) (p 'P (v 'Y)))
                              (cl (p 'Q (c 'A)) (n 'P (c 'A))))))
            (some #'(lambda (r)
                      (and (= (length (clause-lits r)) 2)
                           (member (n 'P (c 'A)) (clause-lits r) :test #'equal)))
                  res)))))

;;; 17 Sound subsumption
(check 17 "sound subsumption"
  (fresh)
  (and (subsumes (cl (p 'P (v 'X))) (cl (p 'P (c 'A)) (p 'Q (c 'B))))
       (not (subsumes (cl (p 'P (c 'A)) (p 'Q (c 'B))) (cl (p 'P (v 'X)))))
       ;; {P(A)} must NOT subsume {P(X)}: a constant cannot become a var.
       (not (subsumes (cl (p 'P (c 'A))) (cl (p 'P (v 'X)))))
       ;; {P(X), Q(X)} must NOT subsume {P(A), Q(B)}: X cannot be both.
       (not (subsumes (cl (p 'P (v 'X)) (p 'Q (v 'X)))
                      (cl (p 'P (c 'A)) (p 'Q (c 'B)))))
       (subsumes (cl (p 'P (v 'X)) (p 'Q (v 'Y)))
                 (cl (p 'P (c 'A)) (p 'Q (c 'B))))))

;;; 18 Duplicate clause rejection
(check 18 "duplicate clause rejection"
  (fresh)
  (let ((c1 (cl (p 'P (c 'A)) (p 'Q (v 'X)))))
    (and (add-clause c1)
         (null (add-clause (cl (p 'P (c 'A)) (p 'Q (v 'X)))))
         ;; same clause up to renaming is also a duplicate
         (null (add-clause (cl (p 'Q (v 'Y)) (p 'P (c 'A)))))
         (= (length *clause-set*) 1))))

;;; 19 Reactive event ordering
(check 19 "reactive event ordering"
  (fresh)
  (let ((seen nil))
    (add-demon 'NEW-CLAUSE #'(lambda (c) (push (clause-id c) seen)))
    (add-clause (cl (p 'P (c 'A))))
    (add-clause (cl (p 'Q (c 'B))))
    (add-clause (cl (p 'R (c 'C))))
    (let ((seqs (mapcar #'caddr *event-log*)))
      (and (equal (nreverse seen) '(1 2 3))
           (equal seqs (sort (copy-list seqs) #'<))
           (= (length seqs) (length *event-log*))))))

;;; 20 Observer execution
(check 20 "observer execution"
  (fresh)
  (let ((observed nil))
    (add-observer #'(lambda (c)
                      (some #'(lambda (lit)
                                (and (pos-p lit) (eq (lit-pred lit) 'MORTAL)))
                            (clause-lits c)))
                  #'(lambda (c) (push (clause-id c) observed)))
    (add-clause (cl (p 'P (c 'A))))
    (add-clause (cl (p 'MORTAL (c 'SOCRATES))))
    (equal observed '(2))))

;;; 21 Proof ancestry validation
(check 21 "proof ancestry validation"
  (let ((empty (refutation-search)))
    (and empty
         (proof-ancestry-valid-p empty)
         ;; empty clause's parents are the refutation pair, and the
         ;; intermediate resolvent's parents are the theory clauses
         (let ((parents (clause-parents empty)))
           (and (= (length parents) 2)
                (some #'(lambda (par)
                          (and (= (length (clause-parents par)) 2)
                               (every #'clause-in-set-p (clause-parents par))))
                      parents)))
         (stringp (serialise-proof empty))
         (> (length (serialise-proof empty)) 0))))

;;; 22 QA5 answer extraction
(check 22 "QA5 answer extraction"
  (socrates-theory)
  (let ((ground (qa5-ask (list (p 'MORTAL (c 'SOCRATES))))))
    (and (equal ground (list (list (c 'YES))))
         (progn
           (socrates-theory)
           (equal (qa5-ask (list (p 'MORTAL (v 'X))))
                  (list (list (c 'SOCRATES))))))))

;;; 23 Satisfiable theory rejects false proof
(check 23 "satisfiable theory rejects false proof"
  (fresh)
  (add-clause (cl (p 'P (c 'A))))
  (add-clause (cl (n 'P (c 'B))))
  (let ((result (resolution-search)))
    (and (null result)
         (null *search-empty-clause*)
         (eq *search-stop-reason* 'SATURATED))))

;;; 24 Contradictory theory detection
(check 24 "contradictory theory detection"
  (fresh)
  (add-clause (cl (p 'P (c 'A))))
  (add-clause (cl (n 'P (c 'A))))
  (let ((result (resolution-search)))
    (and result (clause-empty-p result)
         (eq *search-stop-reason* 'EMPTY-CLAUSE))))

;;; 25 Deterministic replay
(check 25 "deterministic replay"
  (let ((s1 (progn (refutation-search) (serialise-proof *search-empty-clause*)))
        (s2 (progn (refutation-search) (serialise-proof *search-empty-clause*))))
    (and (stringp s1) (string= s1 s2)
         ;; the corrected derivation contains the intermediate
         ;; resolvent MORTAL(SOCRATES) from clauses 1 and 2
         (search "Clause 4: (POS MORTAL (CONST SOCRATES)) <= (1,2)" s1))))

;;; 26 Resource-bound enforcement
;; NOTE: *max-resolution-depth* / *max-clauses* are set with SETQ
;; (and restored afterwards): LET would bind them lexically and the
;; search loop, which reads the globals, would not see the bound.
(check 26 "resource-bound enforcement"
  (and
   ;; Depth bound: Socrates needs 2 passes; depth 1 must stop short.
   (progn (fresh)
          (let ((saved *max-resolution-depth*))
            (setq *max-resolution-depth* 1)
            (add-clause (cl (p 'ANIMAL (c 'SOCRATES))))
            (add-clause (cl (n 'ANIMAL (v 'X)) (p 'MORTAL (v 'X))))
            (add-clause (cl (n 'MORTAL (c 'SOCRATES))))
            (let ((ok (and (null (resolution-search))
                           (eq *search-stop-reason* 'DEPTH-BOUND))))
              (setq *max-resolution-depth* saved)
              ok)))
   ;; Clause bound: P(X) -> P(f(X)) generates without end; bound 5 stops it.
   (progn (fresh)
          (let ((saved *max-clauses*))
            (setq *max-clauses* 5)
            (add-clause (cl (n 'P (v 'X)) (p 'P (f 'F (v 'X)))))
            (add-clause (cl (p 'P (c 'A))))
            (let ((ok (and (null (resolution-search))
                           (eq *search-stop-reason* 'CLAUSE-BOUND))))
              (setq *max-clauses* saved)
              ok)))))

;;; 27 Cross-runtime parity (normalised output)
(check 27 "cross-runtime parity"
  (let* ((empty (refutation-search))
         (proof (serialise-proof empty))
         (answers-ground (progn (socrates-theory)
                                (qa5-ask (list (p 'MORTAL (c 'SOCRATES))))))
         (answers-var (progn (socrates-theory)
                             (qa5-ask (list (p 'MORTAL (v 'X))))))
         (normalised
           (format nil "QA5-ANSWER: ~S~%QA5-ANSWER-NONGROUND: ~S~%REFUTATION: EMPTY-CLAUSE~%PROOF:~%~A"
                   answers-ground answers-var proof))
         (out-path (merge-pathnames "../../../build/qa5-normalised-lisp.txt"
                                    (or *load-pathname* *default-pathname-defaults*))))
    (ensure-directories-exist out-path)
    (with-open-file (out out-path :direction :output :if-exists :supersede)
      (write-string normalised out))
    (and (search "QA5-ANSWER: (((CONST YES)))" normalised)
         (search "QA5-ANSWER-NONGROUND: (((CONST SOCRATES)))" normalised)
         (search "REFUTATION: EMPTY-CLAUSE" normalised)
         (search "Clause 4: (POS MORTAL (CONST SOCRATES)) <= (1,2) ; subst X_1=(CONST SOCRATES)" normalised))))

;;; --- summary ---
(format t "~&LISP CHECKS PASSED: ~D~%LISP CHECKS FAILED: ~D~%" *passed* *failed*)
(when *failures*
  (format t "FAILED CHECKS: ~A~%" (nreverse *failures*)))
(finish-output)
#+sbcl (sb-ext:exit :code (if (zerop *failed*) 0 1))
#-sbcl (quit)
