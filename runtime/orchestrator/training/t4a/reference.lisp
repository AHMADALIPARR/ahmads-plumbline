;; SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
;; Exact shortest terms over the admitted T3 signature catalog.
(defun fields (line)
  (loop for begin = 0 then (1+ end)
        for end = (position #\Tab line :start begin)
        collect (subseq line begin end)
        while end))

(defun checked-signature (s)
  (unless (and (= (length s) 32)
               (every (lambda (c) (find c "01")) s))
    (error "Invalid signature"))
  s)

(defun load-bases (filename)
  (let ((v (make-array 256)))
    (with-open-file (in filename)
      (dotimes (r 256)
        (destructuring-bind (i s) (fields (read-line in))
          (unless (string= i (write-to-string r)) (error "Invalid base order"))
          (setf (aref v r) (checked-signature s))))
      (when (read-line in nil nil) (error "Excess base rows")))
    v))

(defun load-compositions (filename)
  (let ((v (make-array '(256 256))))
    (with-open-file (in filename)
      (dotimes (a 256)
        (dotimes (b 256)
          (destructuring-bind (x y s) (fields (read-line in))
            (unless (and (string= x (write-to-string a))
                         (string= y (write-to-string b)))
              (error "Invalid composition order"))
            (setf (aref v a b) (checked-signature s)))))
      (when (read-line in nil nil) (error "Excess composition rows")))
    v))

(defun shorter (x y)
  (destructuring-bind (lx ax bx) x
    (destructuring-bind (ly ay by) y
      (or (< lx ly)
          (and (= lx ly)
               (or (< ax ay) (and (= ax ay) (< bx by))))))))

(defun reduce-catalog (base composition)
  (let ((representatives (make-hash-table :test 'equal)))
    (flet ((insert (s candidate)
             (let ((present (gethash s representatives)))
               (when (or (not present) (shorter candidate present))
                 (setf (gethash s representatives) candidate)))))
      ;; Reverse insertion order, so shortest choice is explicitly compared.
      (loop for a downfrom 255 to 0 do
        (loop for b downfrom 255 to 0 do
          (insert (aref composition a b) (list 2 a b))))
      (loop for a downfrom 255 to 0 do (insert (aref base a) (list 1 a -1)))
      (insert "00001111000011110000111100001111" '(0 -1 -1)))
    (dotimes (a 256)
      (dotimes (b 256)
        (let* ((s (aref composition a b))
               (term (gethash s representatives)))
          (destructuring-bind (len x y) term
            (format t "~D~C~D~C~D~C~A~C~A~C~A~%" a #\Tab b #\Tab len
                    #\Tab (if (minusp x) "-" x) #\Tab (if (minusp y) "-" y) #\Tab s)))))))

(let ((args (cdr sb-ext:*posix-argv*)))
  (unless (= (length args) 2) (error "usage: reference.lisp BASE.tsv COMPOSITIONS.tsv"))
  (reduce-catalog (load-bases (first args)) (load-compositions (second args))))
