#lang racket
;; check-proof-replay.rkt -- Replay the CORRECTED Socrates derivation
;; (Racket mirror of check-proof-replay.lisp; see that file and
;; docs/qa5-verified-trace.txt for the derivation and the invalidity
;; note on the historical proof-popped.txt clauses 4-5).
;;
;; Run with:  racket src/Franz/check-proof-replay.rkt
;; or via:    make check-proof-replay
;; Exits nonzero if any replay step fails.

(require "qa5-reactive.rkt")

(define passed 0)
(define failed 0)
(define failures '())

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

(define (v name) (Var name))
(define (c name) (Const name))
(define (p pred . args) (Pos pred args))
(define (n pred . args) (Neg pred args))
(define (cl . lits) (make-clause lits))
(define (ids clauses) (map Clause-id clauses))

(reset-reactive)
(reset-engine)
(define c1 (add-clause! (cl (p 'ANIMAL (c 'SOCRATES)))))
(define c2 (add-clause! (cl (n 'ANIMAL (v 'X)) (p 'MORTAL (v 'X)))))
(define c3 (add-clause! (cl (n 'MORTAL (c 'SOCRATES)))))
(define r1 #f)
(define r2 #f)
(define proof-text #f)

(check 01 "theory clauses have ids 1, 2, 3 in order"
  (equal? (ids (list c1 c2 c3)) '(1 2 3)))

(check 02 "step R1: resolve(C2, C3) is exactly {¬ANIMAL(SOCRATES)}"
  (define res (resolve c2 c3))
  (and (= (length res) 1)
       (equal? (Clause-lits (car res)) (list (n 'ANIMAL (c 'SOCRATES))))
       (equal? (ids (Clause-parents (car res))) '(2 3))
       (begin (set! r1 (car res)) #t)))

(check 03 "step R1 substitution is X := SOCRATES (one binding)"
  (define subst (cdr (assoc 'substitution (Clause-derivation r1))))
  (and (= (length subst) 1)
       (equal? (cdr (car subst)) (c 'SOCRATES))))

(check 04 "step R2: resolve(C1, R1) is exactly the empty clause"
  (define res (resolve c1 r1))
  (and (= (length res) 1)
       (clause-empty? (car res))
       (equal? (ids (Clause-parents (car res))) '(1 4))
       (begin (set! r2 (car res)) #t)))

(check 05 "full search re-derives the same empty clause"
  (reset-engine)
  (add-clause! (cl (p 'ANIMAL (c 'SOCRATES))))
  (add-clause! (cl (n 'ANIMAL (v 'X)) (p 'MORTAL (v 'X))))
  (add-clause! (cl (n 'MORTAL (c 'SOCRATES))))
  (let ([empty (resolution-search-racket)])
    (and empty (clause-empty? empty)
         (eq? search-stop-reason 'EMPTY-CLAUSE)
         (proof-ancestry-valid? empty)
         (begin (set! proof-text (serialise-proof empty)) #t)
         (regexp-match? #rx"Clause 4: \\(POS MORTAL \\(CONST SOCRATES\\)\\) <= \\(1,2\\)"
                        proof-text))))

(check 06 "historical clause 4 is not a resolvent of C1/C2/C3"
  (reset-engine)
  (let* ([cc1 (add-clause! (cl (p 'ANIMAL (c 'SOCRATES))))]
         [cc2 (add-clause! (cl (n 'ANIMAL (v 'X)) (p 'MORTAL (v 'X))))]
         [cc3 (add-clause! (cl (n 'MORTAL (c 'SOCRATES))))]
         [claimed-4 (cl (p 'ANSWER (c 'YES))
                        (n 'ANIMAL (v 'X)) (p 'MORTAL (v 'X)))]
         [all-resolvents
          (append (resolve cc1 cc2) (resolve cc1 cc3) (resolve cc2 cc3))])
    (and (not (member (canonical-clause-form claimed-4)
                      (map canonical-clause-form all-resolvents)
                      equal?))
         (let ([res (resolve claimed-4 cc1)])
           (and (= (length res) 1)
                (not (clause-empty? (car res)))
                (equal? (Clause-lits (car res))
                        (list (p 'ANSWER (c 'YES))
                              (p 'MORTAL (c 'SOCRATES)))))))))

(check 07 "QA5 variant: query MORTAL(X) answers ANSWER(SOCRATES)"
  (reset-engine)
  (add-clause! (cl (p 'ANIMAL (c 'SOCRATES))))
  (add-clause! (cl (n 'ANIMAL (v 'X)) (p 'MORTAL (v 'X))))
  (let ([answers (qa5-ask (list (p 'MORTAL (v 'X))))])
    (and (equal? answers (list (list (c 'SOCRATES))))
         (ormap (lambda (clause)
                  (and (= (length (Clause-lits clause)) 1)
                       (equal? (Clause-lits clause)
                               (list (p 'ANSWER (c 'SOCRATES))))
                       (proof-ancestry-valid? clause)))
                clause-set))))

(printf "PROOF REPLAY CHECKS PASSED: ~a~%" passed)
(printf "PROOF REPLAY CHECKS FAILED: ~a~%" failed)
(when (not (null? failures))
  (printf "FAILED CHECKS: ~a~%" (reverse failures)))
(exit (if (zero? failed) 0 1))
