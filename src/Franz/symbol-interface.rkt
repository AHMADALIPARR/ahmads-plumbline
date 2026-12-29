#lang racket
;; symbol-interface.rkt -- Versioned S-expression interchange for
;; Monarch interoperation (contract v1, see docs/symbol-interface.md).
;; Racket mirror of symbol-interface.lisp: same schema, same
;; validation, same deterministic serialisation. Racket's `read`
;; yields data only (nothing ingested is ever evaled); exact
;; rationals (4/81) are exact by construction and floats are
;; rejected.

(provide (all-defined-out))

(define symbol-interface-version 1)
(define allowed-topologies '(toroidal spherical planar hyperbolic))

(define symbol-table (make-hash))
(define symbol-order '())

(define (valid-symbol-id? id)
  (and (symbol? id)
       (regexp-match? #rx"^S[0-9]+$" (symbol->string id))))

(define (symbol-record id)
  (hash-ref symbol-table id
            (lambda () (error 'symbol-interface "unknown symbol ~a" id))))

(define (require-registered id)
  (unless (hash-has-key? symbol-table id)
    (error 'symbol-interface "symbol ~a used before (symbol ~a) declaration" id id))
  id)

(define (record-attr id key value)
  (define rec (symbol-record id))
  (when (hash-has-key? rec key)
    (error 'symbol-interface "duplicate ~a definition for ~a" key id))
  (hash-set! rec key value))

(define (record-multi-attr id key value)
  (define rec (symbol-record id))
  (hash-set! rec key (append (hash-ref rec key '()) (list value))))

;; Vocabulary symbols are case-insensitive on ingestion (the
;; canonical serialisation prints them upper-case, as Common Lisp
;; does, so a serialised table must re-ingest identically). Symbol
;; IDs keep their exact case (S001).
(define (norm-sym s) (string->symbol (string-downcase (symbol->string s))))

(define (ingest-form form)
  (unless (and (list? form) (not (null? form)) (symbol? (car form)))
    (error 'symbol-interface "malformed form ~a" form))
  (define kw (norm-sym (car form)))
  (define (arity n)
    (unless (= (length form) n)
      (error 'symbol-interface "wrong arity for ~a: ~a" kw form)))
  (cond
    [(eq? kw 'symbol)
     (arity 2)
     (let ([id (cadr form)])
       (unless (valid-symbol-id? id)
         (error 'symbol-interface "invalid symbol id ~a (want S<digits>)" id))
       (when (hash-has-key? symbol-table id)
         (error 'symbol-interface "duplicate (symbol ~a)" id))
       (hash-set! symbol-table id (make-hash))
       (set! symbol-order (cons id symbol-order)))]
    [(eq? kw 'topology)
     (arity 3)
     (require-registered (cadr form))
     (let ([value (norm-sym (caddr form))])
       (unless (member value allowed-topologies)
         (error 'symbol-interface "unknown topology ~a" (caddr form)))
       (record-attr (cadr form) 'topology value))]
    [(eq? kw 'density)
     (arity 3)
     (require-registered (cadr form))
     (let ([value (caddr form)])
       (unless (and (rational? value) (exact? value))
         (error 'symbol-interface
                "density for ~a must be an exact rational, got ~a" (cadr form) value))
       (record-attr (cadr form) 'density value))]
    [(eq? kw 'unit-fractions)
     (arity 3)
     (require-registered (cadr form))
     (let ([ns (caddr form)])
       (unless (and (list? ns)
                    (andmap (lambda (x) (and (exact-integer? x) (>= x 0))) ns))
         (error 'symbol-interface
                "unit-fractions for ~a must be a list of non-negative integers, got ~a"
                (cadr form) ns))
       (record-attr (cadr form) 'unit-fractions ns))]
    [(eq? kw 'symmetry)
     (arity 3)
     (require-registered (cadr form))
     (unless (symbol? (caddr form))
       (error 'symbol-interface "symmetry for ~a must be a symbol, got ~a" (cadr form) (caddr form)))
     (record-attr (cadr form) 'symmetry (norm-sym (caddr form)))]
    [(eq? kw 'equivalent)
     (arity 3)
     (require-registered (cadr form))
     (require-registered (caddr form))
     (record-multi-attr (cadr form) 'equivalent (caddr form))]
    [(eq? kw 'transforms)
     (arity 3)
     (require-registered (cadr form))
     (require-registered (caddr form))
     (record-multi-attr (cadr form) 'transforms (caddr form))]
    [(eq? kw 'semantics)
     (arity 3)
     (require-registered (cadr form))
     (unless (symbol? (caddr form))
       (error 'symbol-interface "semantics for ~a must be a symbol, got ~a" (cadr form) (caddr form)))
     (record-attr (cadr form) 'semantics (norm-sym (caddr form)))]
    [else (error 'symbol-interface
                 "unknown form ~a (no evaluation of untrusted input)" (car form))]))

(define (finish-ingestion)
  (for ([id symbol-order])
    (unless (hash-has-key? (symbol-record id) 'semantics)
      (error 'symbol-interface "symbol ~a has no (semantics ~a ...) form" id id))))

(define (ingest-forms forms)
  (set! symbol-table (make-hash))
  (set! symbol-order '())
  (for ([form forms]) (ingest-form form))
  (finish-ingestion)
  (reverse symbol-order))

(define (read-all-forms str)
  (define in (open-input-string str))
  (let loop ([forms '()])
    (define form (read in))
    (if (eof-object? form)
        (reverse forms)
        (loop (cons form forms)))))

(define (ingest-string str)
  (ingest-forms (read-all-forms str)))

(define (ingest-file path)
  (ingest-string (file->string path)))

;; --- queries ---
(define (symbol-topology id) (hash-ref (symbol-record id) 'topology #f))
(define (symbol-density id) (hash-ref (symbol-record id) 'density #f))
(define (symbol-unit-fractions id) (hash-ref (symbol-record id) 'unit-fractions #f))
(define (symbol-symmetry id) (hash-ref (symbol-record id) 'symmetry #f))
(define (symbol-transforms id) (hash-ref (symbol-record id) 'transforms #f))
(define (symbol-semantics id) (hash-ref (symbol-record id) 'semantics #f))

(define (symbol-equivalent? id1 id2)
  ;; Geometric equivalence, symmetric at query time. Says nothing
  ;; about semantics: use symbol-semantics for that, separately.
  (or (member id2 (hash-ref (symbol-record id1) 'equivalent '()))
      (member id1 (hash-ref (symbol-record id2) 'equivalent '()))))

(define (symbol-ids)
  (sort symbol-order
        (lambda (a b) (string<? (symbol->string a) (symbol->string b)))))

;; --- deterministic serialisation ---
(define (serialise-symbol-table)
  ;; Canonical serialisation is upper-case (Common Lisp convention),
  ;; so output is byte-identical to the Lisp implementation's.
  (define (up s) (string-upcase (symbol->string s)))
  (define out (open-output-string))
  (fprintf out ";; symbol-interface v~a~%" symbol-interface-version)
  ;; All (symbol ...) declarations first, so the output re-ingests
  ;; under the strict declare-before-use rule even when an attribute
  ;; of an early symbol refers to a later one.
  (for ([id (symbol-ids)])
    (fprintf out "(symbol ~a)~%" (up id)))
  (for ([id (symbol-ids)])
    (define rec (symbol-record id))
    (when (hash-has-key? rec 'topology)
      (fprintf out "(topology ~a ~a)~%" (up id) (up (hash-ref rec 'topology))))
    (when (hash-has-key? rec 'density)
      (fprintf out "(density ~a ~a)~%" (up id) (hash-ref rec 'density)))
    (when (hash-has-key? rec 'unit-fractions)
      (fprintf out "(unit-fractions ~a ~a)~%" (up id) (hash-ref rec 'unit-fractions)))
    (when (hash-has-key? rec 'symmetry)
      (fprintf out "(symmetry ~a ~a)~%" (up id) (up (hash-ref rec 'symmetry))))
    (for ([other (hash-ref rec 'equivalent '())])
      (fprintf out "(equivalent ~a ~a)~%" (up id) (up other)))
    (for ([other (hash-ref rec 'transforms '())])
      (fprintf out "(transforms ~a ~a)~%" (up id) (up other)))
    (when (hash-has-key? rec 'semantics)
      (fprintf out "(semantics ~a ~a)~%" (up id) (up (hash-ref rec 'semantics)))))
  (get-output-string out))
