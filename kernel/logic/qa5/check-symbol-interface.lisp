;;; check-symbol-interface.lisp -- Native SBCL checks for the
;;; symbol-interface v1 contract (see docs/symbol-interface.md).
;;; Run with: sbcl --script src/Franz/check-symbol-interface.lisp
;;; or via:   make check-symbol-interface
;;; Exits nonzero if any check fails.

(load (merge-pathnames "symbol-interface.lisp" (or *load-pathname* *default-pathname-defaults*)))

(defvar *passed* 0)
(defvar *failed* 0)
(defvar *failures* nil)

(defun fixture-path (name)
  (merge-pathnames (concatenate 'string "../../../tests/fixtures/symbol-interface/" name)
                   (or *load-pathname* *default-pathname-defaults*)))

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

(defun rejects-p (name)
  (handler-case (progn (ingest-file (fixture-path name)) nil)
    (error () t)))

(check 01 "valid-1 ingests: topology, density, fractions, symmetry"
  (ingest-file (fixture-path "valid-1.sexp"))
  (and (eq (symbol-topology 'S001) 'TOROIDAL)
       (equal (symbol-density 'S001) 4/81)
       (equal (symbol-unit-fractions 'S001) '(21 567))
       (eq (symbol-symmetry 'S001) 'ROTATE-90)
       (eq (symbol-semantics 'S001) 'UNASSIGNED)))

(check 02 "exact rational arithmetic: density 4/81 * 81 = 4"
  (ingest-file (fixture-path "valid-1.sexp"))
  (and (rationalp (symbol-density 'S001))
       (not (floatp (symbol-density 'S001)))
       (= (* (symbol-density 'S001) 81) 4)))

(check 03 "equivalence is geometric only, not semantic"
  (ingest-file (fixture-path "valid-1.sexp"))
  (and (symbol-equivalent-p 'S001 'S002)
       (symbol-equivalent-p 'S002 'S001)
       (not (symbol-equivalent-p 'S001 'S003))
       ;; S001 and S002 are equivalent but their semantics are
       ;; independently UNASSIGNED: equivalence implies nothing
       ;; about semantics.
       (eq (symbol-semantics 'S001) 'UNASSIGNED)
       (eq (symbol-semantics 'S002) 'UNASSIGNED)))

(check 04 "transforms recorded; valid-2 ingests with integer density"
  (ingest-file (fixture-path "valid-1.sexp"))
  (and (equal (symbol-transforms 'S001) '(S003))
       (progn (ingest-file (fixture-path "valid-2.sexp"))
              (and (eq (symbol-topology 'S010) 'SPHERICAL)
                   (= (symbol-density 'S011) 2)
                   (eq (symbol-semantics 'S010) 'VERIFIED-MANIFOLD)))))

(check 05 "deterministic serialisation round-trips"
  (ingest-file (fixture-path "valid-1.sexp"))
  (let ((s1 (serialise-symbol-table)))
    (ingest-string s1)
    (and (string= s1 (serialise-symbol-table))
         (search "(density S001 4/81)" s1)
         (search "(semantics S001 UNASSIGNED)" s1))))

(check 06 "invalid fixtures are all rejected"
  (and (rejects-p "invalid-float.sexp")
       (rejects-p "invalid-eval.sexp")
       (rejects-p "invalid-unknown.sexp")
       (rejects-p "invalid-unregistered.sexp")
       (rejects-p "invalid-missing-semantics.sexp")
       (rejects-p "invalid-duplicate.sexp")
       (rejects-p "invalid-bad-id.sexp")))

(check 07 "unknown symbol query is an error, not a silent nil"
  (ingest-file (fixture-path "valid-1.sexp"))
  (handler-case (progn (symbol-topology 'S999) nil)
    (error () t)))

(format t "~&SYMBOL INTERFACE CHECKS PASSED: ~D~%SYMBOL INTERFACE CHECKS FAILED: ~D~%" *passed* *failed*)
(when *failures* (format t "FAILED CHECKS: ~A~%" (nreverse *failures*)))
(finish-output)
#+sbcl (sb-ext:exit :code (if (zerop *failed*) 0 1))
#-sbcl (quit)
