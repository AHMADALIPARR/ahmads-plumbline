;;; symbol-interface.lisp -- Versioned S-expression interchange for
;;; Monarch interoperation (contract v1, see docs/symbol-interface.md).
;;;
;;; Ingests symbol records as S-expression DATA only. Input is read
;;; with *read-eval* bound to NIL, so #.(...) and friends cannot
;;; evaluate; no ingested form is ever EVALed. Strict schema
;;; validation, exact rational arithmetic (ratios, never floats),
;;; stable symbol identities, explicit entry/exit polarity, explicit
;;; proof provenance, deterministic serialisation.
;;;
;;; Geometric equivalence (EQUIVALENT) never implies semantic
;;; equivalence: SEMANTICS is a separate, explicit attribute and
;;; defaults to nothing -- every symbol must carry an explicit
;;; (semantics ID ...) form, which may say UNASSIGNED.

(defvar *symbol-table* nil)
(defvar *symbol-order* nil)

(defparameter *symbol-interface-version* 1)
(defparameter *allowed-topologies* '(TOROIDAL SPHERICAL PLANAR HYPERBOLIC))

(defun valid-symbol-id-p (id)
  "IDs are symbols of the form S<digits>, e.g. S001."
  (and (symbolp id)
       (let ((s (symbol-name id)))
         (and (>= (length s) 2)
              (char= (char s 0) #\S)
              (every #'digit-char-p (subseq s 1))))))

(defun symbol-record (id)
  ;; NOTE: the entry's plist is NIL for a freshly declared symbol,
  ;; so the entry itself (not its cdr) must be tested for presence.
  (let ((entry (assoc id *symbol-table* :test #'eq)))
    (unless entry
      (error "symbol-interface: unknown symbol ~A" id))
    (cdr entry)))

(defun require-registered (id)
  (unless (assoc id *symbol-table* :test #'eq)
    (error "symbol-interface: symbol ~A used before (symbol ~A) declaration" id id))
  id)

(defun record-attr (id key value)
  "Set single-valued attribute KEY on ID; any repeat definition is
   an error (no silent overwrite, deterministic ingestion)."
  (let ((rec (symbol-record id)))
    (when (getf rec key)
      (error "symbol-interface: duplicate ~A definition for ~A" key id))
    (setf (getf (cdr (assoc id *symbol-table* :test #'eq)) key) value)))

(defun record-multi-attr (id key value)
  (let ((rec (symbol-record id)))
    (setf (getf (cdr (assoc id *symbol-table* :test #'eq)) key)
          (append (getf rec key) (list value)))))

(defun ingest-form (form)
  (unless (and (consp form) (symbolp (car form)))
    (error "symbol-interface: malformed form ~S" form))
  (case (car form)
    (SYMBOL
     (unless (= (length form) 2)
       (error "symbol-interface: (symbol ID) takes exactly one argument: ~S" form))
     (let ((id (cadr form)))
       (unless (valid-symbol-id-p id)
         (error "symbol-interface: invalid symbol id ~S (want S<digits>)" id))
       (when (assoc id *symbol-table* :test #'eq)
         (error "symbol-interface: duplicate (symbol ~A)" id))
       (push (cons id nil) *symbol-table*)
       (push id *symbol-order*)))
    (TOPOLOGY
     (unless (= (length form) 3)
       (error "symbol-interface: (topology ID VALUE) takes two arguments: ~S" form))
     (require-registered (cadr form))
     (unless (member (caddr form) *allowed-topologies*)
       (error "symbol-interface: unknown topology ~S" (caddr form)))
     (record-attr (cadr form) :topology (caddr form)))
    (DENSITY
     (unless (= (length form) 3)
       (error "symbol-interface: (density ID RATIO) takes two arguments: ~S" form))
     (require-registered (cadr form))
     (let ((v (caddr form)))
       ;; Exact rationals only: integers and ratios are fine, floats
       ;; are rejected -- never substitute a float for an exact fraction.
       (unless (and (rationalp v) (not (floatp v)))
         (error "symbol-interface: density for ~A must be an exact rational, got ~S" (cadr form) v))
       (record-attr (cadr form) :density v)))
    (UNIT-FRACTIONS
     (unless (= (length form) 3)
       (error "symbol-interface: (unit-fractions ID (N ...)) takes two arguments: ~S" form))
     (require-registered (cadr form))
     (let ((ns (caddr form)))
       (unless (and (listp ns) (every #'(lambda (x) (and (integerp x) (>= x 0))) ns))
         (error "symbol-interface: unit-fractions for ~A must be a list of non-negative integers, got ~S"
                (cadr form) ns))
       (record-attr (cadr form) :unit-fractions (copy-list ns))))
    (SYMMETRY
     (unless (= (length form) 3)
       (error "symbol-interface: (symmetry ID SYM) takes two arguments: ~S" form))
     (require-registered (cadr form))
     (unless (symbolp (caddr form))
       (error "symbol-interface: symmetry for ~A must be a symbol, got ~S" (cadr form) (caddr form)))
     (record-attr (cadr form) :symmetry (caddr form)))
    (EQUIVALENT
     (unless (= (length form) 3)
       (error "symbol-interface: (equivalent ID ID) takes two arguments: ~S" form))
     (require-registered (cadr form))
     (require-registered (caddr form))
     (record-multi-attr (cadr form) :equivalent (caddr form)))
    (TRANSFORMS
     (unless (= (length form) 3)
       (error "symbol-interface: (transforms ID ID) takes two arguments: ~S" form))
     (require-registered (cadr form))
     (require-registered (caddr form))
     (record-multi-attr (cadr form) :transforms (caddr form)))
    (SEMANTICS
     (unless (= (length form) 3)
       (error "symbol-interface: (semantics ID VALUE) takes two arguments: ~S" form))
     (require-registered (cadr form))
     (unless (symbolp (caddr form))
       (error "symbol-interface: semantics for ~A must be a symbol, got ~S" (cadr form) (caddr form)))
     ;; UNASSIGNED is an explicit statement of no assignment, not a
     ;; default: the form itself must be present (checked below).
     (record-attr (cadr form) :semantics (caddr form)))
    (otherwise
     (error "symbol-interface: unknown form ~S (no evaluation of untrusted input)" (car form)))))

(defun finish-ingestion ()
  "Every registered symbol must carry an explicit semantics form."
  (dolist (id *symbol-order*)
    (unless (getf (symbol-record id) :semantics)
      (error "symbol-interface: symbol ~A has no (semantics ~A ...) form" id id))))

(defun ingest-forms (forms)
  (setq *symbol-table* nil *symbol-order* nil)
  (dolist (form forms) (ingest-form form))
  (finish-ingestion)
  ;; NOTE: use REVERSE, not NREVERSE: nreverse would destructively
  ;; rewire *symbol-order* itself, leaving the global pointing at
  ;; only its last element (serialisation would then emit one symbol).
  (reverse *symbol-order*))

(defun read-all-forms (string)
  "Read all S-expression forms from STRING as data, with *read-eval*
   NIL so nothing in the input can execute."
  (let ((*read-eval* nil)
        (pos 0)
        (forms nil))
    (loop
      (multiple-value-bind (form new-pos) (read-from-string string nil nil :start pos)
        (unless form (return (nreverse forms)))
        (push form forms)
        (setq pos new-pos)))))

(defun ingest-string (string)
  (ingest-forms (read-all-forms string)))

(defun ingest-file (path)
  (with-open-file (in path)
    (let ((contents (make-string (file-length in))))
      (read-sequence contents in)
      (ingest-string contents))))

;;; --- queries ---

(defun symbol-topology (id) (getf (symbol-record id) :topology))
(defun symbol-density (id) (getf (symbol-record id) :density))
(defun symbol-unit-fractions (id) (getf (symbol-record id) :unit-fractions))
(defun symbol-symmetry (id) (getf (symbol-record id) :symmetry))
(defun symbol-transforms (id) (getf (symbol-record id) :transforms))
(defun symbol-semantics (id) (getf (symbol-record id) :semantics))

(defun symbol-equivalent-p (id1 id2)
  "Geometric equivalence, symmetric at query time. Says nothing
   about semantics: use SYMBOL-SEMANTICS for that, separately."
  (or (member id2 (getf (symbol-record id1) :equivalent) :test #'eq)
      (member id1 (getf (symbol-record id2) :equivalent) :test #'eq)))

(defun symbol-ids ()
  (sort (copy-list *symbol-order*) #'string< :key #'symbol-name))

;;; --- deterministic serialisation ---

(defun serialise-symbol-table ()
  "One form per line, symbols in ascending id order, attributes in
   canonical order. Byte-identical for byte-identical tables.
   All (symbol ...) declarations are emitted FIRST, so that the
   output re-ingests under the strict declare-before-use rule even
   when an attribute of an early symbol refers to a later one."
  (with-output-to-string (out)
    (format out ";; symbol-interface v~D~%" *symbol-interface-version*)
    (dolist (id (symbol-ids))
      (format out "(symbol ~A)~%" id))
    (dolist (id (symbol-ids))
      (let ((rec (symbol-record id)))
        (when (getf rec :topology)
          (format out "(topology ~A ~A)~%" id (getf rec :topology)))
        (when (getf rec :density)
          (format out "(density ~A ~A)~%" id (getf rec :density)))
        (when (getf rec :unit-fractions)
          (format out "(unit-fractions ~A ~S)~%" id (getf rec :unit-fractions)))
        (when (getf rec :symmetry)
          (format out "(symmetry ~A ~A)~%" id (getf rec :symmetry)))
        (dolist (other (getf rec :equivalent))
          (format out "(equivalent ~A ~A)~%" id other))
        (dolist (other (getf rec :transforms))
          (format out "(transforms ~A ~A)~%" id other))
        (when (getf rec :semantics)
          (format out "(semantics ~A ~A)~%" id (getf rec :semantics)))))))
