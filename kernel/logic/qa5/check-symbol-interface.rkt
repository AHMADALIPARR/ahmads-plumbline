#lang racket
;; check-symbol-interface.rkt -- Native Racket checks for the
;; symbol-interface v1 contract (see docs/symbol-interface.md).
;; Racket mirror of check-symbol-interface.lisp.
;; Run with:  racket src/Franz/check-symbol-interface.rkt
;; or via:    make check-symbol-interface
;; Exits nonzero if any check fails.

(require "symbol-interface.rkt")

(define passed 0)
(define failed 0)
(define failures '())

(define (fixture-path name)
  (build-path (path-only (find-system-path 'run-file))
              ".." ".." ".." "tests" "fixtures" "symbol-interface" name))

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

(define (rejects? name)
  (with-handlers ([exn:fail? (lambda (e) #t)])
    (ingest-file (fixture-path name))
    #f))

(check 01 "valid-1 ingests: topology, density, fractions, symmetry"
  (ingest-file (fixture-path "valid-1.sexp"))
  (and (eq? (symbol-topology 'S001) 'toroidal)
       (equal? (symbol-density 'S001) 4/81)
       (equal? (symbol-unit-fractions 'S001) '(21 567))
       (eq? (symbol-symmetry 'S001) 'rotate-90)
       (eq? (symbol-semantics 'S001) 'unassigned)))

(check 02 "exact rational arithmetic: density 4/81 * 81 = 4"
  (ingest-file (fixture-path "valid-1.sexp"))
  (and (rational? (symbol-density 'S001))
       (exact? (symbol-density 'S001))
       (= (* (symbol-density 'S001) 81) 4)))

(check 03 "equivalence is geometric only, not semantic"
  (ingest-file (fixture-path "valid-1.sexp"))
  (and (symbol-equivalent? 'S001 'S002)
       (symbol-equivalent? 'S002 'S001)
       (not (symbol-equivalent? 'S001 'S003))
       (eq? (symbol-semantics 'S001) 'unassigned)
       (eq? (symbol-semantics 'S002) 'unassigned)))

(check 04 "transforms recorded; valid-2 ingests with integer density"
  (ingest-file (fixture-path "valid-1.sexp"))
  (and (equal? (symbol-transforms 'S001) '(S003))
       (begin (ingest-file (fixture-path "valid-2.sexp"))
              (and (eq? (symbol-topology 'S010) 'spherical)
                   (= (symbol-density 'S011) 2)
                   (eq? (symbol-semantics 'S010) 'verified-manifold)))))

(check 05 "deterministic serialisation round-trips"
  (let ([s1 (begin (ingest-file (fixture-path "valid-1.sexp"))
                   (serialise-symbol-table))])
    (ingest-string s1)
    (and (string=? s1 (serialise-symbol-table))
         (regexp-match? #rx"\\(density S001 4/81\\)" s1)
         (regexp-match? #rx"\\(semantics S001 UNASSIGNED\\)" s1))))

(check 06 "invalid fixtures are all rejected"
  (and (rejects? "invalid-float.sexp")
       (rejects? "invalid-eval.sexp")
       (rejects? "invalid-unknown.sexp")
       (rejects? "invalid-unregistered.sexp")
       (rejects? "invalid-missing-semantics.sexp")
       (rejects? "invalid-duplicate.sexp")
       (rejects? "invalid-bad-id.sexp")))

(check 07 "unknown symbol query is an error, not a silent nil"
  (ingest-file (fixture-path "valid-1.sexp"))
  (with-handlers ([exn:fail? (lambda (e) #t)])
    (symbol-topology 'S999)
    #f))

(printf "SYMBOL INTERFACE CHECKS PASSED: ~a~%" passed)
(printf "SYMBOL INTERFACE CHECKS FAILED: ~a~%" failed)
(when (not (null? failures))
  (printf "FAILED CHECKS: ~a~%" (reverse failures)))
(exit (if (zero? failed) 0 1))
