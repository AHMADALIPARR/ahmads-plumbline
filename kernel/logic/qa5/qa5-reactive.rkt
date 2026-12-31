#lang racket
;; qa5-reactive.rkt -- Recovered Racket QA5 reactive resolution engine.
;;
;; Split from src/Franz/qa5-reactive.lisp (the Racket morph layer).
;; The original file is preserved byte-for-byte at
;; src/Franz/qa5-reactive.lisp and is NOT modified by this recovery.
;; This module mirrors src/Franz/qa5-core.lisp semantics exactly; see
;; that file for the correction notes. Differences from the original
;; morph layer (functional behaviour preserved wherever possible):
;;  * Bindings are keyed by variable NAME in a hash, with a trail that
;;    restores the previous binding on undo (the original hash was
;;    keyed by the Var struct, which is equal?-based and was correct
;;    in Racket, but undo simply removed the key, losing any earlier
;;    binding; and unify never applied substitutions to resolvents).
;;  * resolve returns a LIST of all resolvents with substitutions
;;    applied to every surviving literal (the original overwrote a
;;    single result slot and returned unsubstituted literals).
;;  * The EMPTY-CLAUSE event has an engine arm (the original engine
;;    only handled NEW-CLAUSE and PROOF-COMPLETE, so an empty clause
;;    posted as EMPTY-CLAUSE was dropped) and proof-channel is
;;    actually consumed (see drain-proof-channel).
;;  * Events carry logical sequence numbers, never
;;    current-inexact-milliseconds, so wall-clock time cannot affect
;;    proof identity or event order.
;;  * start-reactive-engine / stop-reactive-engine are explicit; the
;;    engine is NOT started at load time. The logical search is
;;    deterministic and synchronous; the engine thread only logs
;;    events and must not affect results.
;;  * Sound subsumption (one-way matching), factoring with mgu,
;;    standardisation apart, duplicate rejection, deterministic
;;    ordering and explicit termination (empty clause, saturation,
;;    clause-count bound 500, depth bound 40) mirror the Lisp core.

(require racket/match racket/async-channel)

(provide (all-defined-out))

;; ------------------------------------------------------------------
;; Structures
;; ------------------------------------------------------------------
(struct Var (name) #:transparent)
(struct Const (name) #:transparent)
(struct Fun (name args) #:transparent)
(struct Pos (pred args) #:transparent)
(struct Neg (pred args) #:transparent)
(struct Clause (id lits parents derivation) #:transparent)

(define (make-var name) (Var name))
(define (make-const name) (Const name))
(define (make-fun name args) (Fun name args))
(define (make-pos pred args) (Pos pred args))
(define (make-neg pred args) (Neg pred args))

(define clause-counter 0)
(define (new-clause-id)
  (set! clause-counter (add1 clause-counter))
  clause-counter)

(define (make-clause lits [parents '()] [derivation #f])
  (for ([lit lits]) (validate-lit lit))
  (Clause (new-clause-id) lits parents derivation))

(define (clause-empty? c) (null? (Clause-lits c)))
(define (lit-pred l) (if (Pos? l) (Pos-pred l) (Neg-pred l)))
(define (lit-args l) (if (Pos? l) (Pos-args l) (Neg-args l)))
(define (lit-polarity l) (cond [(Pos? l) 'POS] [(Neg? l) 'NEG] [else #f]))
(define (complement-lit l)
  (if (Pos? l) (Neg (Pos-pred l) (Pos-args l)) (Pos (Neg-pred l) (Neg-args l))))

;; ------------------------------------------------------------------
;; Predicate arity registry (validation, not silent fallback)
;; ------------------------------------------------------------------
(define predicate-arities (make-hash))

(define (register-predicate pred arity)
  (define entry (hash-ref predicate-arities pred #f))
  (cond [(not entry) (hash-set! predicate-arities pred arity) arity]
        [(= entry arity) arity]
        [else (error 'qa5 "arity mismatch: predicate ~a registered with arity ~a, got ~a"
                     pred entry arity)]))

(define (valid-term? t)
  (cond [(Var? t) (symbol? (Var-name t))]
        [(Const? t) (symbol? (Const-name t))]
        [(Fun? t) (and (symbol? (Fun-name t)) (andmap valid-term? (Fun-args t)))]
        [else #f]))

(define (validate-lit lit)
  (unless (or (Pos? lit) (Neg? lit))
    (error 'qa5 "invalid literal: ~a" lit))
  (unless (symbol? (lit-pred lit))
    (error 'qa5 "invalid predicate name (not a symbol): ~a" (lit-pred lit)))
  (unless (andmap valid-term? (lit-args lit))
    (error 'qa5 "invalid term in literal: ~a" lit))
  (register-predicate (lit-pred lit) (length (lit-args lit)))
  lit)

(define (same-polarity-pred? l1 l2)
  (and (eq? (lit-polarity l1) (lit-polarity l2))
       (eq? (lit-pred l1) (lit-pred l2))
       (= (length (lit-args l1)) (length (lit-args l2)))))

(define (complementary? l1 l2)
  (and (or (and (Pos? l1) (Neg? l2)) (and (Neg? l1) (Pos? l2)))
       (eq? (lit-pred l1) (lit-pred l2))
       (= (length (lit-args l1)) (length (lit-args l2)))))

;; ------------------------------------------------------------------
;; Canonical form (up to renaming) and standardisation apart
;; ------------------------------------------------------------------
(define (clause-var-names clause)
  (define names '())
  (define (walk t)
    (cond [(Var? t)
           (unless (member (Var-name t) names)
             (set! names (append names (list (Var-name t)))))]
          [(Fun? t) (for-each walk (Fun-args t))]))
  (for-each (lambda (lit) (for-each walk (lit-args lit)))
            (Clause-lits clause))
  names)

(define rename-counter 0)
(define (fresh-var-name base)
  (set! rename-counter (add1 rename-counter))
  (string->symbol (format "~a_~a" base rename-counter)))

(define (standardise-apart-clause clause)
  ;; Working copy only: keeps the ORIGINAL clause id (no id consumed).
  (define mapping
    (for/list ([n (clause-var-names clause)])
      (cons n (Var (fresh-var-name n)))))
  (define (rename-term t)
    (cond [(Var? t)
           (define m (assoc (Var-name t) mapping))
           (if m (cdr m) t)]
          [(Fun? t) (Fun (Fun-name t) (map rename-term (Fun-args t)))]
          [else t]))
  (define (rename-lit l)
    (if (Pos? l)
        (Pos (Pos-pred l) (map rename-term (Pos-args l)))
        (Neg (Neg-pred l) (map rename-term (Neg-args l)))))
  (Clause (Clause-id clause)
          (map rename-lit (Clause-lits clause))
          (Clause-parents clause)
          #f))

(define (canonical-clause-form clause)
  (define mapping (make-hash))
  (define counter 0)
  (define (canon-term t)
    (cond [(Var? t)
           (define m (hash-ref mapping (Var-name t) #f))
           (if m m
               (let ([v (Var (string->symbol (format "V~a" (add1 counter))))])
                 (set! counter (add1 counter))
                 (hash-set! mapping (Var-name t) v)
                 v))]
          [(Const? t) t]
          [(Fun? t) (Fun (Fun-name t) (map canon-term (Fun-args t)))]
          [else t]))
  (define (canon-lit l)
    (if (Pos? l)
        (Pos (Pos-pred l) (map canon-term (Pos-args l)))
        (Neg (Neg-pred l) (map canon-term (Neg-args l)))))
  (sort (map (lambda (l) (format "~a" (lit->sexp (canon-lit l))))
             (Clause-lits clause))
        string<?))

(define (clause-canonical-equal? c1 c2)
  (equal? (canonical-clause-form c1) (canonical-clause-form c2)))

;; S-expression rendering shared with the Lisp core's ~S output, so
;; normalised proof output is identical across runtimes.
(define (term->sexp t)
  (cond [(Var? t) (list 'VAR (Var-name t))]
        [(Const? t) (list 'CONST (Const-name t))]
        [(Fun? t) (cons 'FUN (cons (Fun-name t) (map term->sexp (Fun-args t))))]
        [else t]))
(define (lit->sexp l)
  (if (Pos? l)
      (cons 'POS (cons (Pos-pred l) (map term->sexp (Pos-args l))))
      (cons 'NEG (cons (Neg-pred l) (map term->sexp (Neg-args l))))))
(define (term->string t) (format "~a" (term->sexp t)))
(define (lit->string l) (format "~a" (lit->sexp l)))

(define (remove-one item lst)
  (cond [(null? lst) '()]
        [(equal? (car lst) item) (cdr lst)]
        [else (cons (car lst) (remove-one item (cdr lst)))]))

(define (remove-nth n lst)
  (cond [(null? lst) '()]
        [(zero? n) (cdr lst)]
        [else (cons (car lst) (remove-nth (sub1 n) (cdr lst)))]))

;; ------------------------------------------------------------------
;; Unification (trail + occurs check), bindings keyed by var NAME
;; ------------------------------------------------------------------
(define bindings (make-hash))
(define trail '())
(define absent (gensym 'qa5-absent))

(define (bind! var term)
  (define name (Var-name var))
  (define old (hash-ref bindings name absent))
  (hash-set! bindings name term)
  (set! trail (cons (cons name old) trail)))

(define (undo-bindings! old-trail)
  (let loop ()
    (unless (eq? trail old-trail)
      (define entry (car trail))
      (if (eq? (cdr entry) absent)
          (hash-remove! bindings (car entry))
          (hash-set! bindings (car entry) (cdr entry)))
      (set! trail (cdr trail))
      (loop))))

(define (qa5-deref term)
  (match term
    [(Var _) (define b (hash-ref bindings (Var-name term) #f))
             (if b (qa5-deref b) term)]
    [_ term]))

(define (occurs? var term)
  (define t (qa5-deref term))
  (cond [(equal? var t) #t]
        [(Fun? t) (ormap (lambda (a) (occurs? var a)) (Fun-args t))]
        [else #f]))

(define (unify t1 t2)
  (define a (qa5-deref t1))
  (define b (qa5-deref t2))
  (cond [(equal? a b) #t]
        [(Var? a) (if (occurs? a b) #f (begin (bind! a b) #t))]
        [(Var? b) (if (occurs? b a) #f (begin (bind! b a) #t))]
        [(and (Const? a) (Const? b)) (eq? (Const-name a) (Const-name b))]
        [(and (Fun? a) (Fun? b)
              (eq? (Fun-name a) (Fun-name b))
              (= (length (Fun-args a)) (length (Fun-args b))))
         (unify-lists (Fun-args a) (Fun-args b))]
        [else #f]))

(define (unify-lists l1 l2)
  (cond [(and (null? l1) (null? l2)) #t]
        [(or (null? l1) (null? l2)) #f]
        [else (define old-trail trail)
              (cond [(unify (car l1) (car l2))
                     (if (unify-lists (cdr l1) (cdr l2))
                         #t
                         (begin (undo-bindings! old-trail) #f))]
                    [else (undo-bindings! old-trail) #f])]))

(define (current-substitution)
  ;; Materialised bindings for the current trail segment, in binding
  ;; order. Call BEFORE undo-bindings!.
  (define seen (make-hash))
  (define result '())
  (for ([entry (reverse trail)])
    (define name (car entry))
    (unless (hash-ref seen name #f)
      (hash-set! seen name #t)
      (set! result (append result (list (cons name (apply-subst (Var name))))))))
  result)

(define (apply-subst term)
  (define t (qa5-deref term))
  (cond [(Var? t) t]
        [(Const? t) t]
        [(Fun? t) (Fun (Fun-name t) (map apply-subst (Fun-args t)))]
        [else t]))

(define (apply-subst-lit lit)
  (if (Pos? lit)
      (Pos (Pos-pred lit) (map apply-subst (Pos-args lit)))
      (Neg (Neg-pred lit) (map apply-subst (Neg-args lit)))))

;; One-way matching (subsumption only): pattern variables bind,
;; target variables are rigid.
(define (match-term pat tgt)
  (define p (qa5-deref pat))
  (define t (qa5-deref tgt))
  (cond [(Var? p) (if (occurs? p t) #f (begin (bind! p t) #t))]
        [(Var? t) #f]
        [(and (Const? p) (Const? t)) (eq? (Const-name p) (Const-name t))]
        [(and (Fun? p) (Fun? t)
              (eq? (Fun-name p) (Fun-name t))
              (= (length (Fun-args p)) (length (Fun-args t))))
         (match-lists (Fun-args p) (Fun-args t))]
        [else #f]))

(define (match-lists l1 l2)
  (cond [(and (null? l1) (null? l2)) #t]
        [(or (null? l1) (null? l2)) #f]
        [else (define old-trail trail)
              (cond [(match-term (car l1) (car l2))
                     (if (match-lists (cdr l1) (cdr l2))
                         #t
                         (begin (undo-bindings! old-trail) #f))]
                    [else (undo-bindings! old-trail) #f])]))

;; ------------------------------------------------------------------
;; Reactive engine: logical seq numbers, FIFO demons/observers,
;; explicit start/stop. The thread only logs events.
;; ------------------------------------------------------------------
(define event-channel (make-async-channel))
(define proof-channel (make-async-channel))
(define event-queue '())
(define event-log '())
(define event-seq 0)
(define reactive-level 3)
(define trace-proof #t)
(define demons '())
(define observers '())
(define engine-thread #f)
(define max-resolution-depth 40)
(define max-clauses 500)

;; Bound setters (module variables cannot be set! from a requiring
;; module, so the check suite goes through these).
(define (set-max-resolution-depth! v) (set! max-resolution-depth v))
(define (set-max-clauses! v) (set! max-clauses v))

(define (post-event type data)
  (set! event-seq (add1 event-seq))
  (define ev (list type data event-seq))
  (set! event-queue (append event-queue (list ev)))
  (set! event-log (append event-log (list ev)))
  (when (>= reactive-level 2)
    (printf "[REACTIVE] posted ~a at seq ~a~%" type event-seq))
  (when engine-thread
    (async-channel-put event-channel ev))
  ev)

(define (run-demons)
  ;; Drain to exhaustion: demons may post further events.
  (let loop ()
    (unless (null? event-queue)
      (define ev (car event-queue))
      (set! event-queue (cdr event-queue))
      (define type (car ev))
      (define data (cadr ev))
      (for ([demon demons])
        (when (eq? (car demon) type)
          ((cdr demon) data)))
      (loop))))

(define (add-demon event-type fn)
  (set! demons (append demons (list (cons event-type fn)))))

(define (add-observer pred fn)
  (set! observers (append observers (list (cons pred fn)))))

(define (notify-observers clause)
  (for ([obs observers])
    (when ((car obs) clause)
      ((cdr obs) clause))))

(define (start-reactive-engine)
  ;; Starts ONLY the logging thread. Logical search does not depend
  ;; on it: post-event records events synchronously and run-demons
  ;; dispatches them synchronously in seq order.
  (unless engine-thread
    (set! engine-thread
          (thread
           (lambda ()
             (let loop ()
               (match (async-channel-get event-channel)
                 [(list 'STOP _ _)
                  (printf "[RACKET-REACTIVE] engine stopped~%")]
                 [(list 'NEW-CLAUSE c _)
                  (printf "[RACKET-REACTIVE] new clause ~a~%" (Clause-id c))
                  (loop)]
                 [(list 'EMPTY-CLAUSE c _)
                  (printf "[RACKET-REACTIVE] empty clause ~a~%" (Clause-id c))
                  (async-channel-put proof-channel c)
                  (loop)]
                 [(list 'PROOF-COMPLETE c _)
                  (printf "[RACKET-REACTIVE] proof complete~%")
                  (loop)]
                 [_ (loop)]))))))
  engine-thread)

(define (stop-reactive-engine)
  (when engine-thread
    (define th engine-thread)
    (set! engine-thread #f)
    (async-channel-put event-channel (list 'STOP #f 0))
    (sync/timeout 5 th)
    (void)))

(define (drain-proof-channel)
  ;; Actually consume proof-channel; returns the list of clauses
  ;; delivered as proofs, in delivery order.
  (let loop ([acc '()])
    (define c (async-channel-try-get proof-channel))
    (if c (loop (append acc (list c))) acc)))

(define search-halt #f)
(define default-demons-installed #f)

(define (install-default-demons)
  (unless default-demons-installed
    (set! default-demons-installed #t)
    (add-demon 'NEW-CLAUSE
               (lambda (c)
                 (when trace-proof
                   (printf "[DEMON] new clause ~a: ~a~%"
                           (Clause-id c) (Clause-lits c)))
                 (notify-observers c)))
    (add-demon 'EMPTY-CLAUSE
               (lambda (c)
                 (printf "*** PROOF FOUND via clause ~a ***~%" (Clause-id c))
                 (notify-observers c)
                 (post-event 'PROOF-COMPLETE c)))
    (add-demon 'PROOF-COMPLETE
               (lambda (c)
                 (extract-proof c)
                 (set! search-halt #t)))))

;; ------------------------------------------------------------------
;; Resolution core
;; ------------------------------------------------------------------
(define clause-set '())
(define search-stop-reason #f)
(define search-empty-clause #f)
(define qa5-answer-min-id 0)

(define (clause-duplicate? c)
  (ormap (lambda (old) (clause-canonical-equal? old c)) clause-set))

(define (add-clause! c)
  "Add C unless a canonically equal clause is already present.
   Returns C, or #f when rejected as a duplicate."
  (if (clause-duplicate? c)
      #f
      (begin
        (set! clause-set (append clause-set (list c)))
        (when (clause-empty? c)
          (post-event 'EMPTY-CLAUSE c))
        (post-event 'NEW-CLAUSE c)
        (run-demons)
        c)))

(define (factor-once lits)
  (define n (length lits))
  (let/ec return
    (for ([i (in-range n)])
      (for ([j (in-range n)])
        (when (< i j)
          (define a (list-ref lits i))
          (define b (list-ref lits j))
          (when (same-polarity-pred? a b)
            (define old-trail trail)
            (when (unify-lists (lit-args a) (lit-args b))
              (define nw (map apply-subst-lit (remove-nth j lits)))
              (undo-bindings! old-trail)
              (return nw))
            (undo-bindings! old-trail)))))
    #f))

(define (factor-lits lits)
  (define once (factor-once lits))
  (if once
      (factor-lits once)
      (remove-duplicates lits equal?)))

(define (subsumes-rec lits1 lits2 used)
  (cond [(null? lits1) #t]
        [else
         (define l1 (car lits1))
         (ormap
          (lambda (l2)
            (and (not (member l2 used eq?))
                 (same-polarity-pred? l1 l2)
                 (let ([old-trail trail])
                   (cond [(match-lists (lit-args l1) (lit-args l2))
                          (if (subsumes-rec (cdr lits1) lits2 (cons l2 used))
                              #t
                              (begin (undo-bindings! old-trail) #f))]
                         [else (undo-bindings! old-trail) #f]))))
          lits2)]))

(define (subsumes c1 c2)
  "Sound subsumption: some substitution of C1's variables makes every
   literal of C1 a literal of C2, each target literal used at most
   once. Variables of C2 are never bound."
  (define old-trail trail)
  (define s1 (standardise-apart-clause c1))
  (define ok (subsumes-rec (Clause-lits s1) (Clause-lits c2) '()))
  (undo-bindings! old-trail)
  ok)

(define (dedupe-resolvents resolvents)
  (define seen '())
  (define out '())
  (for ([r resolvents])
    (define form (canonical-clause-form r))
    (unless (member form seen equal?)
      (set! seen (cons form seen))
      (set! out (append out (list r)))))
  out)

(define (resolve c1 c2)
  "Return a LIST of all resolvents of C1 and C2 (possibly empty).
   Per-candidate trail save/undo isolates candidates; clauses are
   standardised apart; substitutions are applied to every surviving
   literal before rollback; the empty clause is a first-class
   resolvent."
  (define s1 (standardise-apart-clause c1))
  (define s2 (standardise-apart-clause c2))
  (define results '())
  (for ([l1 (Clause-lits s1)])
    (for ([l2 (Clause-lits s2)])
      (when (complementary? l1 l2)
        (define old-trail trail)
        (when (unify-lists (lit-args l1) (lit-args l2))
          (define surviving
            (append (remove-one l1 (Clause-lits s1))
                    (remove-one l2 (Clause-lits s2))))
          (define subst (current-substitution))
          (define applied (map apply-subst-lit surviving))
          (define factored (factor-lits applied))
          (define nc (make-clause factored (list c1 c2)
                                  (list (cons 'resolved-lits (list l1 l2))
                                        (cons 'substitution subst))))
          (set! results (append results (list nc))))
        (undo-bindings! old-trail))))
  (dedupe-resolvents results))

(define (reset-engine)
  "Reset all prover state in one place. Demons and observers are NOT
   cleared; use reset-reactive to clear those as well."
  (set! clause-set '())
  (set! clause-counter 0)
  (set! rename-counter 0)
  (set! trail '())
  (set! bindings (make-hash))
  (set! event-queue '())
  (set! event-log '())
  (set! event-seq 0)
  (set! search-halt #f)
  (set! search-stop-reason #f)
  (set! search-empty-clause #f)
  (set! predicate-arities (make-hash))
  (set! qa5-answer-min-id 0))

(define (reset-reactive)
  (set! demons '())
  (set! observers '())
  (set! default-demons-installed #f)
  (set! event-queue '())
  (set! event-log '())
  (set! event-seq 0)
  (install-default-demons))

(install-default-demons)

;; ------------------------------------------------------------------
;; QA5 query answering
;; ------------------------------------------------------------------
(define (collect-vars lits)
  (define vars '())
  (for ([lit lits])
    (for ([arg (lit-args lit)])
      (when (and (Var? arg) (not (member arg vars equal?)))
        (set! vars (append vars (list arg))))))
  vars)

(define (clause-in-set? c)
  (ormap (lambda (x) (= (Clause-id x) (Clause-id c))) clause-set))

(define (proof-ancestry-valid? c)
  (define (ok cl)
    (andmap (lambda (p) (and (clause-in-set? p) (ok p)))
            (Clause-parents cl)))
  (and (clause-in-set? c) (ok c)))

(define (qa5-ask question-lits)
  (define vars (collect-vars question-lits))
  (define negated (map complement-lit question-lits))
  (define answer-literal
    (if (null? vars)
        (Pos 'ANSWER (list (Const 'YES)))
        (Pos 'ANSWER vars)))
  (define query-clause (make-clause (cons answer-literal negated)))
  (printf "[QA5] Asking: ~a~%" question-lits)
  (for ([lit question-lits]) (validate-lit lit))
  (set! qa5-answer-min-id (Clause-id query-clause))
  (add-clause! query-clause)
  (resolution-search-racket)
  (extract-answers))

(define (extract-answers)
  (define answers
    (for/list ([c clause-set]
               #:when (and (> (Clause-id c) qa5-answer-min-id)
                           (= (length (Clause-lits c)) 1)
                           (Pos? (car (Clause-lits c)))
                           (eq? (Pos-pred (car (Clause-lits c))) 'ANSWER)
                           (proof-ancestry-valid? c)))
      (Pos-args (car (Clause-lits c)))))
  (printf "[QA5] Answers: ~a~%" answers)
  answers)

;; ------------------------------------------------------------------
;; Proof trace and deterministic serialisation
;; ------------------------------------------------------------------
(define (extract-proof empty-clause)
  (printf "----- PROOF TRACE -----~%")
  (define (show c indent)
    (printf "~aClause ~a: ~a~%" indent (Clause-id c) (Clause-lits c))
    (define deriv (Clause-derivation c))
    (when deriv
      (printf "~a  resolved ~a with substitution ~a~%"
              indent
              (cdr (assoc 'resolved-lits deriv))
              (cdr (assoc 'substitution deriv))))
    (for ([p (Clause-parents c)])
      (show p (string-append indent " "))))
  (show empty-clause ""))

(define (serialise-proof empty-clause)
  (define seen '())
  (define clauses '())
  (define out (open-output-string))
  (define (collect c)
    (unless (member (Clause-id c) seen)
      (set! seen (cons (Clause-id c) seen))
      (set! clauses (cons c clauses))
      (for ([p (Clause-parents c)]) (collect p))))
  (collect empty-clause)
  (set! clauses (sort clauses < #:key Clause-id))
  (for ([c clauses])
    (define deriv (Clause-derivation c))
    (fprintf out "Clause ~a: ~a <= (~a)"
             (Clause-id c)
             (string-join (map lit->string (Clause-lits c)) " ")
             (string-join (map (lambda (p) (number->string (Clause-id p)))
                               (Clause-parents c))
                          ","))
    (when (and deriv (not (null? (cdr (assoc 'substitution deriv)))))
      (fprintf out " ; subst ~a"
               (string-join
                (map (lambda (pair)
                       (format "~a=~a" (symbol->string (car pair))
                               (term->string (cdr pair))))
                     (cdr (assoc 'substitution deriv)))
                ",")))
    (fprintf out "~%"))
  (get-output-string out))

;; ------------------------------------------------------------------
;; Resolution search
;; ------------------------------------------------------------------
(define (resolution-search-racket)
  "Deterministic saturation search. Stops with search-stop-reason
   'EMPTY-CLAUSE, 'SATURATED, 'CLAUSE-BOUND or 'DEPTH-BOUND.
   Returns the empty clause, or #f."
  (set! search-halt #f)
  (set! search-stop-reason #f)
  (set! search-empty-clause #f)
  (let loop ([depth 0])
    (cond
      [search-halt search-empty-clause]
      [(>= depth max-resolution-depth)
       (set! search-stop-reason 'DEPTH-BOUND) #f]
      [(>= (length clause-set) max-clauses)
       (set! search-stop-reason 'CLAUSE-BOUND) #f]
      [else
       (define new-clauses '())
       (define found-empty #f)
       (for ([c1 clause-set])
         (for ([c2 clause-set])
           (when (< (Clause-id c1) (Clause-id c2))
             (for ([res (resolve c1 c2)])
               (when (clause-empty? res)
                 (set! found-empty res))
               (unless (or (clause-duplicate? res)
                           (ormap (lambda (old) (subsumes old res)) clause-set)
                           (ormap (lambda (old) (subsumes old res)) new-clauses))
                 (set! new-clauses (append new-clauses (list res))))))))
       (cond
         [found-empty
          (add-clause! found-empty)
          (set! search-empty-clause found-empty)
          (set! search-halt #t)
          (set! search-stop-reason 'EMPTY-CLAUSE)
          found-empty]
         [(null? new-clauses)
          (set! search-stop-reason 'SATURATED) #f]
         [else
          (let/ec escape
            (for ([nc new-clauses])
              (when (>= (length clause-set) max-clauses)
                (set! search-stop-reason 'CLAUSE-BOUND)
                (escape #f))
              (add-clause! nc))
            (loop (add1 depth)))])])))

;; ------------------------------------------------------------------
;; Example theory and driver
;; ------------------------------------------------------------------
(define (load-example-theory)
  "The Socrates theory, corrected clause order:
   C1 {ANIMAL(SOCRATES)}  C2 {¬ANIMAL(X), MORTAL(X)}.
   The negated query and ANSWER literal are added by QA5-ASK."
  (reset-engine)
  (add-clause! (make-clause (list (Pos 'ANIMAL (list (Const 'SOCRATES))))))
  (add-clause! (make-clause (list (Neg 'ANIMAL (list (Var 'X)))
                                  (Pos 'MORTAL (list (Var 'X)))))))

(define (demo-qa5)
  (load-example-theory)
  (qa5-ask (list (Pos 'MORTAL (list (Const 'SOCRATES))))))

;; NOTE: the reactive engine is deliberately NOT started at load time.
;; Call (start-reactive-engine) explicitly, and
;; (stop-reactive-engine) when done.
