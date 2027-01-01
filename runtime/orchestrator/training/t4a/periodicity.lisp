;; SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
(in-package #:episodic-memory-engine)

(defun t4a-fields (line)
  (loop for begin = 0 then (1+ end)
        for end = (position #\Tab line :start begin)
        collect (subseq line begin end)
        while end))

(defun t4a-state (width index)
  (loop for k downfrom (1- width) to 0 collect (if (logbitp k index) 1 0)))

(defun t4a-render (st)
  (map 'string (lambda (bit) (if (= bit 0) #\0 #\1)) st))

(defun t4a-row (&rest fields)
  (loop for f in fields for i from 0 do (unless (zerop i) (write-char #\Tab)) (princ f))
  (terpri))

(defun t4a-orbit (rule initial)
  (let ((seen (make-hash-table :test 'equal))
        (state initial))
    (loop for tick from 0 to (ash 1 (length initial)) do
      (multiple-value-bind (previous found) (gethash state seen)
        (when found (return-from t4a-orbit (values previous (- tick previous) state)))
        (setf (gethash state seen) tick state (ca-step rule state))))
    (error "Finite orbit bound violated")))

(defun t4a-pairs ()
  (sort (remove-duplicates
         (loop for a below 256 append
           (list (list a a) (list a 204) (list 204 a) (list a (mod (+ (* 73 a) 19) 256))))
         :test #'equal)
        (lambda (x y) (or (< (first x) (first y))
                          (and (= (first x) (first y)) (< (second x) (second y)))))))

(defun t4a-evaluate (len a b state)
  (ecase len
    (0 (unless (and (string= a "-") (string= b "-")) (error "Invalid identity term")) state)
    (1 (unless (string= b "-") (error "Invalid unary term")) (ca-step (parse-integer a) state))
    (2 (ca-step (parse-integer a) (ca-step (parse-integer b) state)))))

(defun t4a-main (path)
  (let ((rows (with-open-file (f path)
                (coerce (loop for line = (read-line f nil nil) while line collect (t4a-fields line)) 'vector))))
    (unless (= (length rows) 65536) (error "Catalog size"))
    (dotimes (r 256)
      (loop for w from 1 to 5 do
        (dotimes (i (ash 1 w))
          (let ((state (t4a-state w i)))
            (multiple-value-bind (mu lambda entry) (t4a-orbit r state)
              (t4a-row "O" r w (t4a-render state) mu lambda (t4a-render entry)))))))
    (dolist (pair (t4a-pairs))
      (destructuring-bind (a b) pair
        (destructuring-bind (x y len ra rb sig) (aref rows (+ (* a 256) b))
          (declare (ignore sig))
          (unless (and (= a (parse-integer x)) (= b (parse-integer y))) (error "Invalid catalog row"))
          (loop for w from 1 to 5 do
            (dotimes (i (ash 1 w))
              (let* ((state (t4a-state w i))
                     (result (ca-step a (ca-step b state)))
                     (reduced (t4a-evaluate (parse-integer len) ra rb state)))
                (unless (equal result reduced) (error "Ring reduction mismatch"))
                (t4a-row "R" a b w (t4a-render state) (t4a-render result))))))))))

(let ((args (cdr sb-ext:*posix-argv*)))
  (unless (= (length args) 1) (error "usage: periodicity.lisp REDUCTION.tsv"))
  (t4a-main (first args)))
