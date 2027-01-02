;;;
;;; Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC
;;; All rights reserved.

(defpackage :marlborg.worm.test.marlborg
  (:use :cl :marlborg.worm.primitives)
  (:export :run-marlborg-tests))

(in-package :marlborg.worm.test.marlborg)

(defun run-marlborg-tests ()
  (format t "~%=== Marlborg Rewrite Tests ===~%")
  (test-pattern-matching)
  (test-rewrite-application)
  (test-fixed-point-detection)
  (test-edit-distance)
  (test-contraction)
  (format t "All Marlborg tests passed.~%"))

(defun test-pattern-matching ()
  (multiple-value-bind (matched bindings)
      (match-pattern '(a b c) '(1 2 3))
    (assert matched () "Pattern (a b c) must match (1 2 3)")
    (assert (equal (cdr (assoc 'a bindings)) 1) ()
            "a must bind to 1")
    (assert (equal (cdr (assoc 'b bindings)) 2) ()
            "b must bind to 2")
    (assert (equal (cdr (assoc 'c bindings)) 3) ()
            "c must bind to 3"))
  (multiple-value-bind (matched bindings)
      (match-pattern '(_ x _) '(foo bar baz))
    (declare (ignore bindings))
    (assert matched () "Wildcard pattern must match"))
  (format t "  pattern matching: PASS~%"))

(defun test-rewrite-application ()
  (let ((rule (make-rule 'double
                '(x)
                :body (lambda (&rest bindings)
                        (let ((x (cdr (assoc 'x (car bindings)))))
                          (list x x))))))
    (register-trusted-rule-name 'double)
    (install-rule rule)
    (let ((result (apply-rules '(42))))
      (assert (equal result '(42 42)) ()
              "Double rule must duplicate: got ~A" result))
    (format t "  rewrite application: PASS~%")))

(defun test-fixed-point-detection ()
  (let ((gen (lambda (ast)
               (if (null ast)
                   '(a b c)
                   ast))))
    (assert (fixed-point-p gen :max-iter 10) ()
            "Identity-after-init must be a fixed point"))
  (format t "  fixed point detection: PASS~%"))

(defun test-edit-distance ()
  (assert (= 0 (edit-distance 'a 'a)) ()
          "Same atom: distance 0")
  (assert (> (edit-distance '(a b) '(a c)) 0) ()
          "Different atoms in list: distance > 0")
  (assert (= 0 (edit-distance '(a (b c)) '(a (b c)))) ()
          "Equal nested: distance 0")
  (format t "  edit distance: PASS~%"))

(defun test-contraction ()
  (let* ((ast1 '(a b c d e))
         (ast2 '(a b c d))
         (ast3 '(a b c))
         (alpha (contraction-factor ast1 ast2 ast3)))
    (assert (<= alpha 1) ()
            "Contraction factor must be ≤ 1, got ~A" alpha)
    (format t "  contraction factor (~,3f): PASS~%" alpha)))

;;; Combined test runner
(defpackage :marlborg.worm.test
  (:use :cl)
  (:export :run-all-tests))

(in-package :marlborg.worm.test)

(defun run-all-tests ()
  (marlborg.worm.test.crypto:run-crypto-tests)
  (marlborg.worm.test.worm:run-worm-tests)
  (marlborg.worm.test.marlborg:run-marlborg-tests)
  (format t "~%=== ALL TESTS PASSED ===~%"))
