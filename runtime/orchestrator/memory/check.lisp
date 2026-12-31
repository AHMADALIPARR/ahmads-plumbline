(in-package #:episodic-memory-engine)

(defun check-ratio-text (x)
  (format nil "~D/~D" (numerator x) (denominator x)))

(defun check-csv (xs)
  (format nil "~{~D~^,~}" xs))

(defun check-parity ()
  (let ((states (loop for a from 0 to 1 append
                      (loop for b from 0 to 1 append
                            (loop for c from 0 to 1 collect (list a b c))))))
    (loop for rule from 0 to 255 do
      (let* ((observations (loop for s in states for i from 0
                                 collect (list i s (ca-step rule s))))
             (eng (ingest-trace (make-empty-engine 3) observations)))
        (unless (and (eql (induce-rule eng) rule) (null (rule-conflicts eng)))
          (error "complete rule induction"))
        (loop for s in states for i from 0 do
          (let* ((p (predict-state eng s))
                 (recs (recall-top-k eng 3 s)))
            (multiple-value-bind (ok total) (verify-against-rule rule s p)
              (unless (and (= ok 3) (= total 3)
                           (equal (step-prediction-provenance p)
                                  '(:symbolic-exact :symbolic-exact :symbolic-exact)))
                (error "symbolic prediction")))
            (format t "~D|~D|~A|~A|~A|~{~A~^,~}|~{~A~^,~}~%"
                    rule i (check-csv (step-prediction-bits p))
                    (check-csv (hebbian-weights eng))
                    (check-csv (memory-engine-superpos eng))
                    (loop for k from 0 to 7 collect
                          (check-ratio-text (neighborhood-confidence eng k)))
                    (loop for r in recs collect
                          (format nil "~D:~D:~D:~A"
                                  (episode-id (recall-result-episode r))
                                  (recall-result-hamming-sim r)
                                  (recall-result-dot-product r)
                                  (check-ratio-text (recall-result-resonance-sq r)))))))))))

(check-parity)
