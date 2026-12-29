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
;
; qa5-core.lisp -- Recovered Common Lisp QA5 reactive resolution engine.
;
; Split from src/Franz/qa5-reactive.lisp (Sections 0-7 only). The original
; file is preserved byte-for-byte at src/Franz/qa5-reactive.lisp and is
; NOT modified by this recovery. The Racket half lives in
; src/Franz/qa5-reactive.rkt. See docs/qa5-recovery-ledger.md.
;
; Corrections applied relative to the original (functional behaviour
; preserved wherever possible):
;  * Bindings are keyed by variable NAME (symbols, compared with EQ/EQUAL),
;    not by fresh (VAR name) cons cells compared with EQ. The original
;    (assq term *bindings*) could never find a binding for a variable
;    built by a second (make-var 'X) call, so repeated occurrences of
;    the same variable were treated as distinct variables.
;  * occurs-check compares with EQUAL; unify-lists checks arity and
;    rolls back partial bindings on failure.
;  * resolve returns a LIST of all resolvents (the original overwrote
;    its single result slot and lost all but the last resolvent), applies
;    the substitution to every surviving literal, standardises clauses
;    apart before every attempt, and records parents, resolved literals
;    and substitution on each resolvent.
;  * subsumption is sound one-way matching (pattern variables of the
;    subsuming clause only, injective literal mapping, polarity /
;    predicate / arity checks, backtracking), not symmetric unification.
;  * factoring unifies same-polarity literals and applies the mgu.
;  * Duplicate clauses are rejected by canonical form up to renaming.
;  * Clause order is deterministic (ascending clause id); termination
;    is explicit: empty clause, saturation fixpoint, clause-count bound
;    (500) or depth bound (40), reported in *search-stop-reason*.
;  * Events carry a logical sequence number (no wall clock); demons
;    and observers run FIFO and the queue is drained to exhaustion.
;  * QA5 extracts answers only from unit ANSWER clauses derived in
;    the current search with valid ancestry. A ground query uses the
;    documented ANSWER(YES) convention; a query with variables answers
;    with the bound terms, e.g. ANSWER(SOCRATES).

;;; =========================================================================
;;; SECTION 0 - FRANZ / POPLOG COMPATIBILITY LAYER
;;; =========================================================================

;;; SBCL compatibility: the original Franz code created its globals
;;; with SETQ alone. Under SBCL that leaves them undeclared special
;;; variables (undefined-variable warnings at compile time, and LET
;;; would bind them lexically instead of dynamically). These DEVAR
;;; declarations (DEFVAR) only proclaim them special; the SETQ forms below
;;; keep the original initial values.
(defvar *franz-compat*)
(defvar *poplog-mode*)
(defvar *reactive-level*)
(defvar *trace-proof*)
(defvar *max-resolution-depth*)
(defvar *max-clauses*)
(defvar *clause-id-counter*)
(defvar *rename-counter*)
(defvar *event-seq*)
(defvar *predicate-arities*)
(defvar *trail*)
(defvar *bindings*)
(defvar *event-queue*)
(defvar *event-log*)
(defvar *demons*)
(defvar *observers*)
(defvar *default-demons-installed*)
(defvar *clause-set*)
(defvar *search-halt*)
(defvar *search-stop-reason*)
(defvar *search-empty-clause*)
(defvar *qa5-answer-min-id*)

(setq *franz-compat* t)
(setq *poplog-mode* t)
(setq *reactive-level* 3)
(setq *trace-proof* t)
(setq *max-resolution-depth* 40)
(setq *max-clauses* 500)
(setq *clause-id-counter* 0)
(setq *rename-counter* 0)
(setq *event-seq* 0)

(defmacro while (test &rest body)
  `(prog () loop (cond ((not ,test) (return nil))) ,@body (go loop)))

(defun assq (key alist)
  (cond ((null alist) nil)
        ((eq key (caar alist)) (car alist))
        (t (assq key (cdr alist)))))

(defun putprop (sym prop val)
  (setf (get sym prop) val))

(defun getprop (sym prop)
  (get sym prop))

;;; =========================================================================
;;; SECTION 1 - TERM & CLAUSE REPRESENTATION (Franz style)
;;; =========================================================================

;;; Terms: (VAR name) | (CONST name) | (FUN name . args)
;;; Literals: (POS pred . args) | (NEG pred . args)
;;; Clauses: (CLAUSE id lits parents [derivation])
;;; derivation is a plist (:resolved-lits (...) :substitution (...)),
;;; present only on resolvents; accessors below ignore it.

(defun make-var (name) (list 'VAR name))
(defun var-p (x) (and (consp x) (eq (car x) 'VAR)))
(defun var-name (x) (cadr x))

(defun make-const (name) (list 'CONST name))
(defun const-p (x) (and (consp x) (eq (car x) 'CONST)))

(defun make-fun (name args) (cons 'FUN (cons name args)))
(defun fun-p (x) (and (consp x) (eq (car x) 'FUN)))
(defun fun-name (x) (cadr x))
(defun fun-args (x) (cddr x))

(defun make-pos (pred args) (cons 'POS (cons pred args)))
(defun make-neg (pred args) (cons 'NEG (cons pred args)))
(defun pos-p (x) (and (consp x) (eq (car x) 'POS)))
(defun neg-p (x) (and (consp x) (eq (car x) 'NEG)))
(defun lit-p (x) (or (pos-p x) (neg-p x)))
(defun lit-pred (x) (cadr x))
(defun lit-args (x) (cddr x))
(defun lit-polarity (x) (cond ((pos-p x) 'POS) ((neg-p x) 'NEG) (t nil)))
(defun complement-lit (lit)
  (cond ((pos-p lit) (make-neg (lit-pred lit) (lit-args lit)))
        ((neg-p lit) (make-pos (lit-pred lit) (lit-args lit)))))

(defun new-clause-id ()
  (setq *clause-id-counter* (1+ *clause-id-counter*))
  *clause-id-counter*)

;;; Per-theory predicate arity registry. A predicate is registered on
;;; first use; any later literal with a different arity signals an
;;; error. This is validation, not a silent fallback.
(setq *predicate-arities* nil)

(defun register-predicate (pred arity)
  (let ((entry (assq pred *predicate-arities*)))
    (cond ((null entry)
           (push (cons pred arity) *predicate-arities*)
           arity)
          ((= (cdr entry) arity) arity)
          (t (error "QA5 arity mismatch: predicate ~A registered with arity ~D, got ~D"
                    pred (cdr entry) arity)))))

(defun valid-term-p (term)
  (cond ((var-p term) (symbolp (var-name term)))
        ((const-p term) (symbolp (cadr term)))
        ((fun-p term)
         (and (symbolp (fun-name term))
              (every #'valid-term-p (fun-args term))))
        (t nil)))

(defun validate-lit (lit)
  (unless (lit-p lit)
    (error "QA5 invalid literal: ~S" lit))
  (unless (symbolp (lit-pred lit))
    (error "QA5 invalid predicate name (not a symbol): ~S" (lit-pred lit)))
  (unless (every #'valid-term-p (lit-args lit))
    (error "QA5 invalid term in literal: ~S" lit))
  (register-predicate (lit-pred lit) (length (lit-args lit)))
  lit)

(defun make-clause (lits &optional parents derivation)
  (dolist (lit lits) (validate-lit lit))
  (if derivation
      (list 'CLAUSE (new-clause-id) lits (or parents nil) derivation)
      (list 'CLAUSE (new-clause-id) lits (or parents nil))))

(defun clause-id (c) (cadr c))
(defun clause-lits (c) (caddr c))
(defun clause-parents (c) (cadddr c))
(defun clause-derivation (c)
  (if (> (length c) 4) (nth 4 c) nil))
(defun clause-empty-p (c) (null (clause-lits c)))

;;; --- canonical form (up to variable renaming), for duplicate detection ---

(defun clause-var-names (clause)
  (let ((names nil))
    (labels ((walk (term)
               (cond ((var-p term)
                      (unless (member (var-name term) names)
                        (push (var-name term) names)))
                     ((fun-p term)
                      (dolist (a (fun-args term)) (walk a))))))
      (dolist (lit (clause-lits clause))
        (dolist (a (lit-args lit)) (walk a))))
    (nreverse names)))

(defun canonical-clause-form (clause)
  ;; Rename variables V1, V2, ... in order of first appearance, then
  ;; sort the printed literals, so the form depends only on the
  ;; clause's logical content, not on its variable names or order.
  (let ((mapping nil) (counter 0) (forms nil))
    (labels ((canon-term (term)
               (cond ((var-p term)
                      (let ((m (assq (var-name term) mapping)))
                        (if m
                            (cdr m)
                            (progn
                              (setq counter (1+ counter))
                              (let ((v (make-var (intern (format nil "V~D" counter)))))
                                (push (cons (var-name term) v) mapping)
                                v)))))
                     ((const-p term) term)
                     ((fun-p term)
                      (make-fun (fun-name term)
                                (mapcar #'canon-term (fun-args term))))
                     (t term)))
             (canon-lit (lit)
               (if (pos-p lit)
                   (make-pos (lit-pred lit) (mapcar #'canon-term (lit-args lit)))
                   (make-neg (lit-pred lit) (mapcar #'canon-term (lit-args lit))))))
      (dolist (lit (clause-lits clause))
        (push (format nil "~S" (canon-lit lit)) forms)))
    (sort forms #'string<)))

(defun clause-canonical-equal (c1 c2)
  (equal (canonical-clause-form c1) (canonical-clause-form c2)))

;;; --- standardisation apart: fresh renaming of every variable ---

(defun fresh-var-name (base)
  (setq *rename-counter* (1+ *rename-counter*))
  (intern (format nil "~A_~D" base *rename-counter*)))

(defun standardise-apart-clause (clause)
  ;; Working copy only: keeps the ORIGINAL clause id (no id is
  ;; consumed) so resolvent ids stay deterministic. Parents are the
  ;; originals, recorded on the resolvent itself.
  (let ((mapping nil))
    (dolist (n (clause-var-names clause))
      (push (cons n (make-var (fresh-var-name n))) mapping))
    (labels ((rename-term (term)
               (cond ((var-p term)
                      (let ((m (assq (var-name term) mapping)))
                        (if m (cdr m) term)))
                     ((fun-p term)
                      (make-fun (fun-name term)
                                (mapcar #'rename-term (fun-args term))))
                     (t term)))
             (rename-lit (lit)
               (if (pos-p lit)
                   (make-pos (lit-pred lit) (mapcar #'rename-term (lit-args lit)))
                   (make-neg (lit-pred lit) (mapcar #'rename-term (lit-args lit))))))
      (list 'CLAUSE (clause-id clause)
            (mapcar #'rename-lit (clause-lits clause))
            (clause-parents clause)))))

(defun remove-one (item lst)
  "Remove the first element EQUAL to ITEM, return the rest."
  (cond ((null lst) nil)
        ((equal (car lst) item) (cdr lst))
        (t (cons (car lst) (remove-one item (cdr lst))))))

(defun remove-nth (n lst)
  (cond ((null lst) nil)
        ((zerop n) (cdr lst))
        (t (cons (car lst) (remove-nth (1- n) (cdr lst))))))

(defun same-polarity-pred-p (l1 l2)
  (and (eq (lit-polarity l1) (lit-polarity l2))
       (eq (lit-pred l1) (lit-pred l2))
       (= (length (lit-args l1)) (length (lit-args l2)))))

(defun complementary-p (l1 l2)
  (and (or (and (pos-p l1) (neg-p l2))
           (and (neg-p l1) (pos-p l2)))
       (eq (lit-pred l1) (lit-pred l2))
       (= (length (lit-args l1)) (length (lit-args l2)))))

;;; =========================================================================
;;; SECTION 2 - UNIFICATION (classic, with trail & occurs-check)
;;; =========================================================================
;;;
;;; Bindings are keyed by variable NAME (a symbol). A variable built by
;;; (make-var 'X) anywhere in the program denotes the same variable as
;;; any other (make-var 'X); this is what makes repeated occurrences of
;;; a variable in one term, and variables shared across a clause,
;;; actually identical. The original keyed bindings by the (VAR X)
;;; cons cell and compared with EQ, so two separately built (VAR X)
;;; cells never matched and unification silently misbehaved.

(setq *trail* nil)
(setq *bindings* nil)

(defun bind (var term)
  (push (cons (var-name var) term) *bindings*)
  (push (var-name var) *trail*))

(defun undo-bindings (old-trail)
  (while (not (eq *trail* old-trail))
    (setq *bindings* (cdr *bindings*))
    (setq *trail* (cdr *trail*))))

(defun qa5-deref (term)
  (cond ((var-p term)
         (let ((b (assq (var-name term) *bindings*)))
           (if b (qa5-deref (cdr b)) term)))
        (t term)))

(defun occurs-in (var term)
  (setq term (qa5-deref term))
  (cond ((equal var term) t)
        ((fun-p term) (occurs-in-list var (fun-args term)))
        (t nil)))

(defun occurs-in-list (var lst)
  (cond ((null lst) nil)
        ((occurs-in var (car lst)) t)
        (t (occurs-in-list var (cdr lst)))))

(defun unify (t1 t2)
  (setq t1 (qa5-deref t1) t2 (qa5-deref t2))
  (cond ((equal t1 t2) t)
        ((var-p t1)
         (cond ((occurs-in t1 t2) nil)
               (t (bind t1 t2) t)))
        ((var-p t2)
         (cond ((occurs-in t2 t1) nil)
               (t (bind t2 t1) t)))
        ((and (const-p t1) (const-p t2))
         (eq (cadr t1) (cadr t2)))
        ((and (fun-p t1) (fun-p t2)
              (eq (fun-name t1) (fun-name t2))
              (= (length (fun-args t1)) (length (fun-args t2))))
         (unify-lists (fun-args t1) (fun-args t2)))
        (t nil)))

(defun unify-lists (l1 l2)
  ;; Arity is checked up front; any failure rolls back every binding
  ;; made by this call (and by nested calls) to the saved trail.
  (cond ((and (null l1) (null l2)) t)
        ((or (null l1) (null l2)) nil)
        (t (let ((old-trail *trail*))
             (cond ((unify (car l1) (car l2))
                    (if (unify-lists (cdr l1) (cdr l2))
                        t
                        (progn (undo-bindings old-trail) nil)))
                   (t (undo-bindings old-trail) nil))))))

(defun current-substitution ()
  "Materialised bindings for the current trail segment, as an alist
   (NAME . TERM) in binding order, with each term fully dereferenced.
   Call BEFORE undo-bindings; the returned terms are self-contained."
  (let ((result nil))
    (dolist (name (reverse *trail*))
      (unless (assq name result)
        (push (cons name (apply-subst (make-var name))) result)))
    (nreverse result)))

(defun apply-subst (term)
  (setq term (qa5-deref term))
  (cond ((var-p term) term)
        ((const-p term) term)
        ((fun-p term)
         (make-fun (fun-name term)
                   (mapcar #'apply-subst (fun-args term))))
        (t term)))

(defun apply-subst-lit (lit)
  (cond ((pos-p lit)
         (make-pos (lit-pred lit) (mapcar #'apply-subst (lit-args lit))))
        ((neg-p lit)
         (make-neg (lit-pred lit) (mapcar #'apply-subst (lit-args lit))))
        (t lit)))

(defun apply-subst-clause (clause)
  (make-clause (mapcar #'apply-subst-lit (clause-lits clause))
               (clause-parents clause)))

;;; --- one-way matching (used only by subsumption) ---
;;; match-term binds variables of the PATTERN only; variables in the
;;; target are rigid. Matching P(A) against P(X) therefore FAILS
;;; (a constant cannot become a variable), which is exactly what sound
;;; subsumption requires. Unification, which binds either side, would
;;; wrongly succeed there.

(defun match-term (pat tgt)
  (setq pat (qa5-deref pat) tgt (qa5-deref tgt))
  (cond ((var-p pat)
         (cond ((occurs-in pat tgt) nil)
               (t (bind pat tgt) t)))
        ((var-p tgt) nil)
        ((and (const-p pat) (const-p tgt))
         (eq (cadr pat) (cadr tgt)))
        ((and (fun-p pat) (fun-p tgt)
              (eq (fun-name pat) (fun-name tgt))
              (= (length (fun-args pat)) (length (fun-args tgt))))
         (match-lists (fun-args pat) (fun-args tgt)))
        (t nil)))

(defun match-lists (l1 l2)
  (cond ((and (null l1) (null l2)) t)
        ((or (null l1) (null l2)) nil)
        (t (let ((old-trail *trail*))
             (cond ((match-term (car l1) (car l2))
                    (if (match-lists (cdr l1) (cdr l2))
                        t
                        (progn (undo-bindings old-trail) nil)))
                   (t (undo-bindings old-trail) nil))))))

;;; =========================================================================
;;; SECTION 3 - REACTIVE ENGINE (Franz / POPLOG demons)
;;; =========================================================================
;;;
;;; Events carry a logical sequence number assigned at posting time;
;;; wall-clock time never enters an event or a proof. Demons and
;;; observers are kept in registration (FIFO) order and the queue is
;;; drained to exhaustion, so an event posted by a demon (e.g.
;;; EMPTY-CLAUSE -> PROOF-COMPLETE) is processed in the same drain.

(setq *event-queue* nil)
(setq *event-log* nil)
(setq *demons* nil)
(setq *observers* nil)
(setq *default-demons-installed* nil)

(defun post-event (type data)
  (setq *event-seq* (1+ *event-seq*))
  (let ((ev (list type data *event-seq*)))
    (setq *event-queue* (append *event-queue* (list ev)))
    (setq *event-log* (append *event-log* (list ev)))
    (when (>= *reactive-level* 2)
      (format t "~&[REACTIVE] posted ~A at seq ~D~%" type *event-seq*))
    ev))

(defun run-demons ()
  ;; Drain to exhaustion: demons may post further events.
  (loop while *event-queue* do
    (let* ((ev (pop *event-queue*))
           (type (car ev)) (data (cadr ev)))
      (dolist (demon *demons*)
        (when (eq (car demon) type)
          (funcall (cdr demon) data))))))

(defun add-demon (event-type fn)
  (setq *demons* (append *demons* (list (cons event-type fn)))))

(defun add-observer (pred fn)
  (setq *observers* (append *observers* (list (cons pred fn)))))

(defun notify-observers (clause)
  (dolist (obs *observers*)
    (when (funcall (car obs) clause)
      (funcall (cdr obs) clause))))

(defun install-default-demons ()
  (unless *default-demons-installed*
    (setq *default-demons-installed* t)
    (add-demon 'NEW-CLAUSE
               #'(lambda (c)
                   (when *trace-proof*
                     (format t "~&[DEMON] new clause ~D: ~A~%"
                             (clause-id c) (clause-lits c)))
                   (notify-observers c)))
    (add-demon 'EMPTY-CLAUSE
               #'(lambda (c)
                   (format t "~&*** PROOF FOUND via clause ~D ***~%" (clause-id c))
                   (notify-observers c)
                   (post-event 'PROOF-COMPLETE c)))
    (add-demon 'PROOF-COMPLETE
               #'(lambda (c)
                   (extract-proof c)
                   (setq *search-halt* t)))))

;;; =========================================================================
;;; SECTION 4 - RESOLUTION CORE
;;; =========================================================================

(setq *clause-set* nil)
(setq *search-halt* nil)
(setq *search-stop-reason* nil)
(setq *search-empty-clause* nil)
(setq *qa5-answer-min-id* 0)

(defun clause-duplicate-p (c)
  (some #'(lambda (old) (clause-canonical-equal old c)) *clause-set*))

(defun add-clause (c)
  "Add C unless a canonically equal clause is already present.
   Returns C, or NIL when rejected as a duplicate. Clause order in
   *clause-set* is ascending clause id (deterministic)."
  (if (clause-duplicate-p c)
      nil
      (progn
        (setq *clause-set* (append *clause-set* (list c)))
        (when (clause-empty-p c)
          (post-event 'EMPTY-CLAUSE c))
        (post-event 'NEW-CLAUSE c)
        (run-demons)
        c)))

(defun factor-once (lits)
  "One factoring step: find the first pair of same-polarity,
   same-predicate literals whose arguments unify, apply the mgu to
   every literal and drop the second literal. Returns the new list,
   or NIL when no pair factors."
  (dotimes (i (length lits))
    (dotimes (j (length lits))
      (when (< i j)
        (let ((a (nth i lits)) (b (nth j lits)))
          (when (same-polarity-pred-p a b)
            (let ((old-trail *trail*))
              (when (unify-lists (lit-args a) (lit-args b))
                (let ((nw (mapcar #'apply-subst-lit (remove-nth j lits))))
                  (undo-bindings old-trail)
                  (return-from factor-once nw)))
              (undo-bindings old-trail))))))
  nil))

(defun factor-lits (lits)
  (let ((once (factor-once lits)))
    (if once
        (factor-lits once)
        (remove-duplicates lits :test #'equal))))

(defun subsumes-rec (lits1 lits2 used)
  "Backtracking search: every literal of LITS1 must match a distinct
   literal of LITS2 under ONE consistent substitution (one-way
   matching, pattern variables only). USED holds already-consumed
   target literals (by EQ identity)."
  (cond ((null lits1) t)
        (t (let ((l1 (car lits1)))
             (some #'(lambda (l2)
                       (and (not (member l2 used :test #'eq))
                            (same-polarity-pred-p l1 l2)
                            (let ((old-trail *trail*))
                              (cond ((match-lists (lit-args l1) (lit-args l2))
                                     (if (subsumes-rec (cdr lits1) lits2 (cons l2 used))
                                         t
                                         (progn (undo-bindings old-trail) nil)))
                                    (t (undo-bindings old-trail) nil)))))
                   lits2)))))

(defun subsumes (c1 c2)
  "Sound subsumption: C1 subsumes C2 iff some substitution theta of
   C1's variables makes every literal of C1-theta a literal of C2.
   Variables of C2 are never bound. Standardises C1 apart first so
   its variables cannot clash with C2's."
  (let ((old-trail *trail*)
        (s1 (standardise-apart-clause c1))
        (ok nil))
    (setq ok (subsumes-rec (clause-lits s1) (clause-lits c2) nil))
    (undo-bindings old-trail)
    ok))

(defun dedupe-resolvents (resolvents)
  (let ((seen nil) (out nil))
    (dolist (r resolvents)
      (let ((form (canonical-clause-form r)))
        (unless (member form seen :test #'equal)
          (push form seen)
          (push r out))))
    (nreverse out)))

(defun resolve (c1 c2)
  "Return a LIST of all resolvents of C1 and C2 (possibly empty).
   Each candidate pair is tried with its own saved trail: bindings
   are applied to every surviving literal and then rolled back, so
   candidates are isolated from each other. Clauses are standardised
   apart first, so variables that merely share a name in the two
   independent clauses never interfere. The empty clause, when
   derived, is a first-class resolvent in the returned list."
  (let ((s1 (standardise-apart-clause c1))
        (s2 (standardise-apart-clause c2))
        (results nil))
    (dolist (l1 (clause-lits s1))
      (dolist (l2 (clause-lits s2))
        (when (complementary-p l1 l2)
          (let ((old-trail *trail*))
            (when (unify-lists (lit-args l1) (lit-args l2))
              (let* ((surviving (append (remove-one l1 (clause-lits s1))
                                        (remove-one l2 (clause-lits s2))))
                     (subst (current-substitution))
                     (applied (mapcar #'apply-subst-lit surviving))
                     (factored (factor-lits applied))
                     (nc (make-clause factored (list c1 c2)
                                       (list :resolved-lits (list l1 l2)
                                             :substitution subst))))
                (push nc results)))
            (undo-bindings old-trail)))))
    (dedupe-resolvents (nreverse results))))

(defun reset-engine ()
  "Reset all prover state in one place. Demons and observers are NOT
   cleared (they are registered by the user / defaults); use
   RESET-REACTIVE to clear those as well."
  (setq *clause-set* nil
        *clause-id-counter* 0
        *rename-counter* 0
        *trail* nil
        *bindings* nil
        *event-queue* nil
        *event-log* nil
        *event-seq* 0
        *search-halt* nil
        *search-stop-reason* nil
        *search-empty-clause* nil
        *predicate-arities* nil
        *qa5-answer-min-id* 0))

(defun reset-reactive ()
  (setq *demons* nil
        *observers* nil
        *default-demons-installed* nil
        *event-queue* nil
        *event-log* nil
        *event-seq* 0)
  (install-default-demons))

(install-default-demons)

;;; =========================================================================
;;; SECTION 5 - QA5-STYLE QUERY ANSWERING
;;; =========================================================================

;;; QA5 idea: treat the goal as a question, extract answer substitutions
;;; from the proof of the negated question.

(defun collect-vars (lits)
  "Variables of LITS in order of first appearance (deterministic)."
  (let ((vars nil))
    (dolist (lit lits)
      (dolist (arg (lit-args lit))
        (when (var-p arg)
          (pushnew arg vars :test #'equal))))
    (nreverse vars)))

(defun clause-in-set-p (c)
  (some #'(lambda (x) (= (clause-id x) (clause-id c))) *clause-set*))

(defun proof-ancestry-valid-p (c)
  "Every parent of C (recursively) is present in *clause-set* by id,
   and C itself is present. Input clauses have no parents and are
   valid leaves iff they are in the set."
  (labels ((ok (cl)
             (every #'(lambda (p)
                        (and (clause-in-set-p p) (ok p)))
                    (clause-parents cl))))
    (and (clause-in-set-p c) (ok c))))

(defun qa5-ask (question-lits)
  "Ask QUESTION-LITS. Adds the clause (ANSWER ... ) + negated
   question, searches, and returns the list of answers. Each answer
   is the argument list of a derived unit ANSWER clause. A ground
   query has no variables, so the documented ANSWER(YES) convention
   is used; a query with variables answers with the bound terms.
   Answers are extracted ONLY from unit ANSWER clauses derived in
   this search (id greater than the query clause id) with valid
   ancestry."
  (format t "~&[QA5] Asking: ~A~%" question-lits)
  (dolist (lit question-lits) (validate-lit lit))
  (let* ((vars (collect-vars question-lits))
         (negated (mapcar #'complement-lit question-lits))
         (answer-literal
           (if vars
               (make-pos 'ANSWER vars)
               (make-pos 'ANSWER (list (make-const 'YES)))))
         (query-clause (make-clause (cons answer-literal negated))))
    (setq *qa5-answer-min-id* (clause-id query-clause))
    (add-clause query-clause)
    (resolution-search)
    (extract-answers)))

(defun extract-answers ()
  (let ((answers nil))
    (dolist (c *clause-set*)
      (when (and (> (clause-id c) *qa5-answer-min-id*)
                 (= (length (clause-lits c)) 1)
                 (pos-p (car (clause-lits c)))
                 (eq (lit-pred (car (clause-lits c))) 'ANSWER)
                 (proof-ancestry-valid-p c))
        (push (lit-args (car (clause-lits c))) answers)))
    (setq answers (nreverse answers))
    (format t "~&[QA5] Answers: ~A~%" answers)
    answers))

;;; =========================================================================
;;; SECTION 6 - MAIN RESOLUTION SEARCH LOOP
;;; =========================================================================

(defun extract-proof (empty-clause)
  (format t "~&----- PROOF TRACE -----~%")
  (labels ((show (c indent)
             (format t "~AClause ~D: ~A~%" indent (clause-id c) (clause-lits c))
             (let ((deriv (clause-derivation c)))
               (when deriv
                 (format t "~A  resolved ~A with substitution ~A~%"
                         indent (getf deriv :resolved-lits)
                         (getf deriv :substitution))))
             (dolist (p (clause-parents c))
               (show p (concatenate 'string indent " ")))))
    (show empty-clause "")))

(defun format-term-string (term)
  (format nil "~S" term))

(defun format-lit-string (lit)
  (format nil "~S" lit))

(defun serialise-proof (empty-clause)
  "Deterministic, serialisable proof: one line per clause in the
   ancestry, in ascending clause-id order, of the form
     Clause <id>: <lits> <= (<parent ids>) ; subst <substitution>
   No timestamps, no runtime-specific object representations."
  (let ((seen nil) (clauses nil))
    (labels ((collect (c)
               (unless (member (clause-id c) seen)
                 (push (clause-id c) seen)
                 (push c clauses)
                 (dolist (p (clause-parents c)) (collect p)))))
      (collect empty-clause))
    (setq clauses (sort clauses #'< :key #'clause-id))
    (with-output-to-string (out)
      (dolist (c clauses)
        (let ((deriv (clause-derivation c)))
          (format out "Clause ~D: ~{~A~^ ~} <= (~{~D~^,~})"
                  (clause-id c)
                  (mapcar #'format-lit-string (clause-lits c))
                  (mapcar #'clause-id (clause-parents c)))
          (when (and deriv (getf deriv :substitution))
            (format out " ; subst ~{~A=~A~^,~}"
                    (mapcan #'(lambda (pair)
                                (list (symbol-name (car pair))
                                      (format-term-string (cdr pair))))
                            (getf deriv :substitution))))
          (format out "~%"))))))

(defun resolution-search ()
  "Deterministic saturation search. Pairs are tried in ascending
   clause-id order. Stops with *search-stop-reason* set to one of:
   EMPTY-CLAUSE (a refutation was found; *search-empty-clause* holds
   it), SATURATED (fixpoint: no new clause in a full pass),
   CLAUSE-BOUND (*max-clauses* reached), DEPTH-BOUND
   (*max-resolution-depth* passes). Returns the empty clause, or NIL."
  (setq *search-halt* nil
        *search-stop-reason* nil
        *search-empty-clause* nil)
  (block search
    (let ((depth 0))
      (loop
        (cond (*search-halt*
               (return-from search *search-empty-clause*))
              ((>= depth *max-resolution-depth*)
               (setq *search-stop-reason* 'DEPTH-BOUND)
               (return-from search nil))
              ((>= (length *clause-set*) *max-clauses*)
               (setq *search-stop-reason* 'CLAUSE-BOUND)
               (return-from search nil)))
        (setq depth (1+ depth))
        (let ((new-clauses nil) (found-empty nil))
          (dolist (c1 (copy-list *clause-set*))
            (dolist (c2 (copy-list *clause-set*))
              (when (< (clause-id c1) (clause-id c2))
                (dolist (res (resolve c1 c2))
                  (when (clause-empty-p res)
                    (setq found-empty res))
                  (unless (or (clause-duplicate-p res)
                              (some #'(lambda (old) (subsumes old res)) *clause-set*)
                              (some #'(lambda (old) (subsumes old res)) new-clauses))
                    (push res new-clauses))))))
          (setq new-clauses (nreverse new-clauses))
          (cond (found-empty
                 (add-clause found-empty)
                 (setq *search-empty-clause* found-empty
                       *search-halt* t
                       *search-stop-reason* 'EMPTY-CLAUSE)
                 (return-from search found-empty))
                ((null new-clauses)
                 (setq *search-stop-reason* 'SATURATED)
                 (return-from search nil))
                (t
                 (dolist (nc new-clauses)
                   (when (>= (length *clause-set*) *max-clauses*)
                     (setq *search-stop-reason* 'CLAUSE-BOUND)
                     (return-from search nil))
                   (add-clause nc)))))))))

;;; =========================================================================
;;; SECTION 7 - EXAMPLE THEORY & DRIVER (Franz style)
;;; =========================================================================

(defun load-example-theory ()
  "The Socrates theory, corrected clause order:
   C1 {ANIMAL(SOCRATES)}  C2 {¬ANIMAL(X), MORTAL(X)}.
   The original file's third clause, (¬MORTAL(SOCRATES), ANSWER(YES)),
   was part of its (invalid) recorded trace and is NOT part of the
   theory; the negated query and the ANSWER literal are added by
   QA5-ASK itself. See docs/qa5-verified-trace.txt."
  (reset-engine)
  (add-clause (make-clause (list (make-pos 'ANIMAL (list (make-const 'SOCRATES))))))
  (add-clause (make-clause (list (make-neg 'ANIMAL (list (make-var 'X)))
                                 (make-pos 'MORTAL (list (make-var 'X)))))))

(defun demo-qa5 ()
  (load-example-theory)
  (qa5-ask (list (make-pos 'MORTAL (list (make-const 'SOCRATES))))))

;;; qa5-core.lisp ends here. The Racket reactive engine lives in
;;; qa5-reactive.rkt and mirrors these semantics.
