;; SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
;; Copyright (C) 2026 SnapKittyWest. Ahmad Ali Parr, Bel Esprit D'Accord Irrevocable Trust.
(in-package #:episodic-memory-engine)

(defun training-bits (s)
  (map 'list (lambda (c) (if (char= c #\1) 1 0)) s))

(defun training-render (s)
  (format nil "~{~D~}" s))

(defun training-split (s)
  (loop for start = 0 then (1+ end)
        for end = (position #\Tab s :start start)
        collect (subseq s start end) while end))

(defun training-generate (path)
  (with-open-file (f path)
    (loop for line = (read-line f nil nil) while line
          do (destructuring-bind (r seed steps) (training-split line)
               (dolist (transition (ca-trace (parse-integer r) (parse-integer steps) (training-bits seed)))
                 (destructuring-bind (tick initial result) transition
                   (declare (ignore tick))
                   (format t "~A~C~A~C~A~%" r #\Tab
                           (training-render initial) #\Tab (training-render result))))))))

(defun training-states (n)
  (if (zerop n) (list nil)
      (loop for b from 0 to 1 append
            (mapcar (lambda (xs) (cons b xs)) (training-states (1- n))))))

(defun training-learn (path induction-only)
  (let ((rows (with-open-file (f path) (loop for line = (read-line f nil nil) while line collect (training-split line)))))
    (unless (= (length rows) 3) (error "exactly three training seeds required"))
    (dolist (rule '(30 90 110))
      (let* ((seed (training-bits "00010111"))
             (matches (remove-if-not (lambda (r) (and (= (length r) 3)
                         (string= (first r) (write-to-string rule))
                         (string= (second r) "00010111"))) rows))
             (engine (if (= (length matches) 1)
                         (ingest-episode (make-empty-engine 8) 0 seed (training-bits (third (first matches))))
                         (error "missing or duplicate admitted induction seed")))
             (inferred (induce-rule engine)))
        (unless (and inferred (null (rule-conflicts engine))) (error "rule induction failed"))
        (if induction-only
            (format t "~D~C~D~%" rule #\Tab inferred)
            (dolist (state (remove seed (training-states 8) :test #'equal))
              (let ((p (predict-state engine state)))
                (unless (every (lambda (x) (eq x :symbolic-exact)) (step-prediction-provenance p))
                  (error "unsupported held-out prediction"))
                (format t "~D~C~A~C~A~C~D~CSymbolicExact~%" rule #\Tab
                        (training-render state) #\Tab (training-render (step-prediction-bits p))
                        #\Tab inferred #\Tab))))))))

(let ((args (rest sb-ext:*posix-argv*)))
  (cond ((and (string= (first args) "generate") (= (length args) 2))
         (training-generate (second args)))
        ((and (member (first args) '("learn" "induce") :test #'string=) (= (length args) 2)) (training-learn (second args) (string= (first args) "induce")))
        (t (error "usage: generate PLAN | learn TRAIN.tsv | induce TRAIN.tsv"))))
