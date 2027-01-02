;;;
;;; Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC
;;; All rights reserved.

(defsystem "marlborg-worm"
  :version "1.0.0"
  :author "Ahmad Ali Parr"
  :license "MIT"
  :depends-on ("uiop")
  :components
  ((:module "src"
    :components
    ((:file "primitives"))))
  :in-order-to ((test-op (test-op "marlborg-worm/test"))))

(defsystem "marlborg-worm/test"
  :depends-on ("marlborg-worm")
  :components
  ((:module "test"
    :components
    ((:file "test_crypto")
     (:file "test_worm")
     (:file "test_marlborg"))))
  :perform (test-op (o c)
    (uiop:symbol-call :marlborg.worm.test :run-all-tests)))
