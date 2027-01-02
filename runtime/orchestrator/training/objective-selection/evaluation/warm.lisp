;; SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
;; Load the locked baseline definitions, but not its script entry point.
;; Execute exactly its existing prior/selected ingestion and prediction code.
(let ((baseline "runtime/orchestrator/training/objective-selection/adaptive/lane.lisp")
      (args (rest sb-ext:*posix-argv*)))
  (with-open-file (in baseline)
    (loop for form = (read in nil :eof) until (eq form :eof)
          do (if (and (consp form) (eq (car form) 'destructuring-bind))
                 (progn (assert (eq (read in nil :eof) :eof)) (return))
                 (eval form))))
  (destructuring-bind (prior selected queries output) args
    (flet ((fn (name) (symbol-function (find-symbol name "EPISODIC-MEMORY-ENGINE"))))
      (funcall (fn "LOAD-PRIOR") prior)
      (funcall (fn "EVALUATE-FIXED") selected)
      (setf (symbol-value (find-symbol "*QUERIES*" "EPISODIC-MEMORY-ENGINE"))
            (funcall (fn "ROWS") queries))
      ;; First invocation warms the resident state. Each timed invocation emits
      ;; a batch of 128 complete output files using the same prediction function as #68.
      (funcall (fn "PREDICT-QUERIES") (concatenate 'string output "/warmup.tsv"))
      (dotimes (i 5)
        (let ((start (get-internal-real-time)))
          (dotimes (j 128)
            (funcall (fn "PREDICT-QUERIES") (format nil "~a/warm-~d-~d.tsv" output i j)))
          (format t "~d~c~d~%" i #\Tab
                  (round (* 1000000000 (- (get-internal-real-time) start)) internal-time-units-per-second)))))))
