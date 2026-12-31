#lang racket
;; check-qa5.rkt -- Native Racket regression suite for qa5-reactive.rkt.
;;
;; Covers checks 01-27 of the Plumbline recovery mandate, mirroring
;; src/Franz/check-qa5.lisp. Every check prints PASS/FAIL with its
;; number; the suite exits nonzero if any check fails. Run with:
;;   racket src/Franz/check-qa5.rkt
;; or via:  make check-racket
;;
;; No check passes by construction: each asserts a computed result
;; against an independently stated expectation (including negative
;; tests, which must fail appropriately).

(require "qa5-reactive.rkt")

(define passed 0)
(define failed 0)
(define failures '())

(define (fresh)
  (reset-reactive)
  (reset-engine))

(define (run-check num name thunk)
  (with-handlers ([exn:fail?
                   (lambda (e)
                     (set! failed (add1 failed))
                     (set! failures (cons num failures))
                     (printf "FAIL ~a ~a (error: ~a)~%"
                             (~a num #:width 2 #:align 'right #:pad-string "0")
                             name (exn-message e)))])
    (if (thunk)
        (begin (set! passed (add1 passed))
               (printf "PASS ~a ~a~%"
                       (~a num #:width 2 #:align 'right #:pad-string "0")
                       name))
        (begin (set! failed (add1 failed))
               (set! failures (cons num failures))
               (printf "FAIL ~a ~a~%"
                       (~a num #:width 2 #:align 'right #:pad-string "0")
                       name)))))

(define-syntax-rule (check num name body ...)
  (run-check num name (lambda () body ...)))

;; Shorthands
(define (v name) (Var name))
(define (c name) (Const name))
(define (f name . args) (Fun name args))
(define (p pred . args) (Pos pred args))
(define (n pred . args) (Neg pred args))
(define (cl . lits) (make-clause lits))

(define (socrates-theory)
  (fresh)
  (add-clause! (cl (p 'ANIMAL (c 'SOCRATES))))
  (add-clause! (cl (n 'ANIMAL (v 'X)) (p 'MORTAL (v 'X)))))

(define (refutation-search)
  (socrates-theory)
  (add-clause! (cl (n 'MORTAL (c 'SOCRATES))))
  (resolution-search-racket))

;; 01 Constant equality
(check 01 "constant equality"
  (fresh)
  (define old-trail trail)
  (and (unify (c 'A) (c 'A)) (eq? trail old-trail)))

;; 02 Constant inequality
(check 02 "constant inequality"
  (fresh)
  (and (not (unify (c 'A) (c 'B)))
       (= (hash-count bindings) 0) (null? trail)))

;; 03 Variable binding
(check 03 "variable binding"
  (fresh)
  (and (unify (v 'X) (c 'A))
       (equal? (qa5-deref (v 'X)) (c 'A))))

;; 04 Repeated variable identity
(check 04 "repeated variable identity"
  (fresh)
  (define t1 (f 'F (v 'X) (v 'X)))
  (define t2 (f 'F (c 'A) (c 'B)))
  (define t3 (f 'F (c 'A) (c 'A)))
  (and (not (unify t1 t2))              ; X cannot be both A and B
       (= (hash-count bindings) 0)      ; ...and the failure rolled back
       (unify (f 'F (v 'X) (v 'X)) t3)
       (equal? (qa5-deref (v 'X)) (c 'A))))

;; 05 Compound-term unification
(check 05 "compound-term unification"
  (fresh)
  (and (unify (f 'F (f 'G (v 'X)) (v 'Y))
              (f 'F (f 'G (c 'A)) (c 'B)))
       (equal? (qa5-deref (v 'X)) (c 'A))
       (equal? (qa5-deref (v 'Y)) (c 'B))))

;; 06 Predicate mismatch
(check 06 "predicate mismatch"
  (fresh)
  (null? (resolve (cl (p 'P (c 'A))) (cl (n 'Q (c 'A))))))

;; 07 Arity mismatch
(check 07 "arity mismatch"
  (fresh)
  (cl (p 'P (c 'A)))                     ; registers P/1
  (with-handlers ([exn:fail? (lambda (e) #t)])
    (cl (p 'P (c 'A) (c 'B)))
    #f))

;; 08 Occurs-check rejection
(check 08 "occurs-check rejection"
  (fresh)
  (and (not (unify (v 'X) (f 'F (v 'X))))
       (not (unify (v 'X) (f 'F (f 'G (v 'X)))))
       (= (hash-count bindings) 0)))

;; 09 Failed-unification rollback
(check 09 "failed-unification rollback"
  (fresh)
  (and (not (unify (f 'F (v 'X) (c 'A))
                   (f 'F (c 'B) (c 'B))))
       (= (hash-count bindings) 0) (null? trail)
       (equal? (qa5-deref (v 'X)) (v 'X))))

;; 10 Independent clause variables
(check 10 "independent clause variables"
  (fresh)
  (define rule (cl (n 'P (v 'X)) (p 'Q (v 'X))))
  (define r1 (resolve rule (cl (p 'P (c 'A)))))
  (define r2 (resolve rule (cl (p 'P (c 'B)))))
  (and (= (length r1) 1) (= (length r2) 1)
       (equal? (Clause-lits (car r1)) (list (p 'Q (c 'A))))
       (equal? (Clause-lits (car r2)) (list (p 'Q (c 'B))))))

;; 11 Complementary literal resolution
(check 11 "complementary literal resolution"
  (fresh)
  (define res (resolve (cl (p 'P (c 'A))) (cl (n 'P (c 'A)))))
  (and (= (length res) 1) (clause-empty? (car res))))

;; 12 Same-polarity rejection
(check 12 "same-polarity rejection"
  (fresh)
  (and (null? (resolve (cl (p 'P (c 'A))) (cl (p 'P (c 'A)))))
       (null? (resolve (cl (n 'P (c 'A))) (cl (n 'P (c 'A)))))))

;; 13 Recursive substitution
(check 13 "recursive substitution"
  (fresh)
  (and (unify (v 'X) (f 'F (v 'Y)))
       (unify (v 'Y) (c 'A))
       (equal? (apply-subst (v 'X)) (f 'F (c 'A)))
       (equal? (apply-subst-lit (p 'P (v 'X))) (p 'P (f 'F (c 'A))))))

;; 14 Multiple valid resolvents
(check 14 "multiple valid resolvents"
  (fresh)
  (define res (resolve (cl (p 'P (c 'A)) (p 'P (c 'B)))
                       (cl (n 'P (c 'A)) (n 'P (c 'B)))))
  (and (= (length res) 2)
       (member (list (p 'P (c 'B)) (n 'P (c 'B)))
               (map Clause-lits res) equal?)
       (member (list (p 'P (c 'A)) (n 'P (c 'A)))
               (map Clause-lits res) equal?)))

;; 15 Empty-clause derivation
(check 15 "empty-clause derivation"
  (define empty (refutation-search))
  (and empty (clause-empty? empty)
       (eq? search-stop-reason 'EMPTY-CLAUSE)))

;; 16 Factoring
(check 16 "factoring"
  (and
   (let ([factored (begin (fresh)
                          (factor-lits (list (p 'P (v 'X)) (p 'P (c 'A)))))])
     (and (= (length factored) 1)
          (equal? factored (list (p 'P (c 'A))))))
   (let ([res (begin (fresh)
                     (resolve (cl (n 'Q (v 'Z)) (p 'P (v 'X)) (p 'P (v 'Y)))
                              (cl (p 'Q (c 'A)) (n 'P (c 'A)))))])
     (ormap (lambda (r)
              (and (= (length (Clause-lits r)) 2)
                   (member (n 'P (c 'A)) (Clause-lits r) equal?)))
            res))))

;; 17 Sound subsumption
(check 17 "sound subsumption"
  (fresh)
  (and (subsumes (cl (p 'P (v 'X))) (cl (p 'P (c 'A)) (p 'Q (c 'B))))
       (not (subsumes (cl (p 'P (c 'A)) (p 'Q (c 'B))) (cl (p 'P (v 'X)))))
       (not (subsumes (cl (p 'P (c 'A))) (cl (p 'P (v 'X)))))
       (not (subsumes (cl (p 'P (v 'X)) (p 'Q (v 'X)))
                      (cl (p 'P (c 'A)) (p 'Q (c 'B)))))
       (subsumes (cl (p 'P (v 'X)) (p 'Q (v 'Y)))
                 (cl (p 'P (c 'A)) (p 'Q (c 'B))))))

;; 18 Duplicate clause rejection
(check 18 "duplicate clause rejection"
  (fresh)
  (define c1 (cl (p 'P (c 'A)) (p 'Q (v 'X))))
  (and (add-clause! c1)
       (not (add-clause! (cl (p 'P (c 'A)) (p 'Q (v 'X)))))
       (not (add-clause! (cl (p 'Q (v 'Y)) (p 'P (c 'A)))))
       (= (length clause-set) 1)))

;; 19 Reactive event ordering
(check 19 "reactive event ordering"
  (fresh)
  (define seen '())
  (add-demon 'NEW-CLAUSE (lambda (c) (set! seen (cons (Clause-id c) seen))))
  (add-clause! (cl (p 'P (c 'A))))
  (add-clause! (cl (p 'Q (c 'B))))
  (add-clause! (cl (p 'R (c 'C))))
  (let ([seqs (map (lambda (ev) (caddr ev)) event-log)])
    (and (equal? (reverse seen) '(1 2 3))
         (equal? seqs (sort seqs <))
         (= (length seqs) (length event-log)))))

;; 20 Observer execution
(check 20 "observer execution"
  (fresh)
  (define observed '())
  (add-observer (lambda (c)
                  (ormap (lambda (lit)
                           (and (Pos? lit) (eq? (Pos-pred lit) 'MORTAL)))
                         (Clause-lits c)))
                (lambda (c) (set! observed (cons (Clause-id c) observed))))
  (add-clause! (cl (p 'P (c 'A))))
  (add-clause! (cl (p 'MORTAL (c 'SOCRATES))))
  (equal? observed '(2)))

;; 21 Proof ancestry validation
(check 21 "proof ancestry validation"
  (define empty (refutation-search))
  (and empty
       (proof-ancestry-valid? empty)
       (let ([parents (Clause-parents empty)])
         (and (= (length parents) 2)
              (ormap (lambda (par)
                       (and (= (length (Clause-parents par)) 2)
                            (andmap clause-in-set? (Clause-parents par))))
                     parents)))
       (string? (serialise-proof empty))
       (> (string-length (serialise-proof empty)) 0)))

;; 22 QA5 answer extraction
(check 22 "QA5 answer extraction"
  (socrates-theory)
  (define ground (qa5-ask (list (p 'MORTAL (c 'SOCRATES)))))
  (and (equal? ground (list (list (c 'YES))))
       (begin (socrates-theory)
              (equal? (qa5-ask (list (p 'MORTAL (v 'X))))
                      (list (list (c 'SOCRATES)))))))

;; 23 Satisfiable theory rejects false proof
(check 23 "satisfiable theory rejects false proof"
  (fresh)
  (add-clause! (cl (p 'P (c 'A))))
  (add-clause! (cl (n 'P (c 'B))))
  (let ([result (resolution-search-racket)])
    (and (not result)
         (not search-empty-clause)
         (eq? search-stop-reason 'SATURATED))))

;; 24 Contradictory theory detection
(check 24 "contradictory theory detection"
  (fresh)
  (add-clause! (cl (p 'P (c 'A))))
  (add-clause! (cl (n 'P (c 'A))))
  (let ([result (resolution-search-racket)])
    (and result (clause-empty? result)
         (eq? search-stop-reason 'EMPTY-CLAUSE))))

;; 25 Deterministic replay
(check 25 "deterministic replay"
  (define s1 (begin (refutation-search) (serialise-proof search-empty-clause)))
  (define s2 (begin (refutation-search) (serialise-proof search-empty-clause)))
  (and (string? s1) (string=? s1 s2)
       (regexp-match? #rx"Clause 4: \\(POS MORTAL \\(CONST SOCRATES\\)\\) <= \\(1,2\\)" s1)))

;; 26 Resource-bound enforcement
(check 26 "resource-bound enforcement"
  (and
   ;; Depth bound: Socrates needs 2 passes; depth 1 must stop short.
   (let ([saved max-resolution-depth])
     (fresh)
     (set-max-resolution-depth! 1)
     (add-clause! (cl (p 'ANIMAL (c 'SOCRATES))))
     (add-clause! (cl (n 'ANIMAL (v 'X)) (p 'MORTAL (v 'X))))
     (add-clause! (cl (n 'MORTAL (c 'SOCRATES))))
     (let ([ok (and (not (resolution-search-racket))
                    (eq? search-stop-reason 'DEPTH-BOUND))])
       (set-max-resolution-depth! saved)
       ok))
   ;; Clause bound: P(X) -> P(f(X)) generates without end; bound 5 stops it.
   (let ([saved max-clauses])
     (fresh)
     (set-max-clauses! 5)
     (add-clause! (cl (n 'P (v 'X)) (p 'P (f 'F (v 'X)))))
     (add-clause! (cl (p 'P (c 'A))))
     (let ([ok (and (not (resolution-search-racket))
                    (eq? search-stop-reason 'CLAUSE-BOUND))])
       (set-max-clauses! saved)
       ok))))

;; 27 Cross-runtime parity (normalised output)
(check 27 "cross-runtime parity"
  (define empty (refutation-search))
  (define proof (serialise-proof empty))
  (define answers-ground (begin (socrates-theory)
                                (qa5-ask (list (p 'MORTAL (c 'SOCRATES))))))
  (define answers-var (begin (socrates-theory)
                             (qa5-ask (list (p 'MORTAL (v 'X))))))
  ;; Render answers as Lisp-style S-expressions (term->sexp), so the
  ;; normalised file is byte-identical to the SBCL suite's output.
  (define (answers->string answers)
    (format "~a" (map (lambda (args) (map term->sexp args)) answers)))
  (define normalised
    (format "QA5-ANSWER: ~a~%QA5-ANSWER-NONGROUND: ~a~%REFUTATION: EMPTY-CLAUSE~%PROOF:~%~a"
            (answers->string answers-ground)
            (answers->string answers-var)
            proof))
  (define out-path
    (build-path (path-only (find-system-path 'run-file))
                ".." ".." ".." "build" "qa5-normalised-racket.txt"))
  (make-directory* (path-only out-path))
  (call-with-output-file out-path #:exists 'replace
    (lambda (out) (display normalised out)))
  (and (regexp-match? #rx"QA5-ANSWER: \\(\\(\\(CONST YES\\)\\)\\)" normalised)
       (regexp-match? #rx"QA5-ANSWER-NONGROUND: \\(\\(\\(CONST SOCRATES\\)\\)\\)" normalised)
       (regexp-match? #rx"REFUTATION: EMPTY-CLAUSE" normalised)
       (regexp-match? #rx"Clause 4: \\(POS MORTAL \\(CONST SOCRATES\\)\\) <= \\(1,2\\) ; subst X_1=\\(CONST SOCRATES\\)" normalised)))

;; --- summary ---
(printf "RACKET CHECKS PASSED: ~a~%" passed)
(printf "RACKET CHECKS FAILED: ~a~%" failed)
(when (not (null? failures))
  (printf "FAILED CHECKS: ~a~%" (reverse failures)))
(exit (if (zero? failed) 0 1))
