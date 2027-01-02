;;;
;;; Copyright (c) 2026 BEL ESPRIT D ACCORD TRUST HOLDINGS INC
;;; All rights reserved.

;; quantum_hilbert.lisp - Pure CL quantum state vector simulator
;; Hilbert space formulation of Marlborg-WORM with wormhole geometry

(defpackage :hilbert-wormhole
  (:use :cl)
  (:export
   :hilbert-space :state-vector :tensor-product :inner-product
   :rn-params :horizon-radius :horizon-area :bekenstein-hawking-entropy
   :discretize-throat
   :shift-operator :hadamard-coin :walk-operator
   :density-matrix :state-to-density :trace-distance :von-neumann-entropy
   :entropy-projector
   :evolution-instrument :evolution-step
   :measure-program :born-probability :collapse-state
   :agent-state :run-agent :initialize-quantum-agent))

(in-package :hilbert-wormhole)

;;; ============================================================
;;; 1. HILBERT SPACE INFRASTRUCTURE
;;; ============================================================

(defstruct hilbert-space
  (dimension 0 :type fixnum))

(defun make-state-vector (dim &optional (init 0.0d0))
  (make-array dim :element-type '(complex double-float)
                  :initial-element (complex init 0.0d0)))

(defun normalize! (v)
  "Normalize state vector in place"
  (let ((norm (sqrt (reduce #'+ v :key (lambda (c) (+ (* (realpart c) (realpart c))
                                                      (* (imagpart c) (imagpart c))))))))
    (when (> norm 1.0d-15)
      (dotimes (i (length v))
        (setf (aref v i) (/ (aref v i) norm))))
    v))

(defun inner-product (v1 v2)
  "⟨v1|v2⟩"
  (let ((sum (complex 0.0d0 0.0d0)))
    (dotimes (i (length v1) sum)
      (incf sum (* (conjugate (aref v1 i)) (aref v2 i))))))

(defun tensor-product-vectors (v1 v2)
  "Kronecker product of two state vectors"
  (let* ((d1 (length v1))
         (d2 (length v2))
         (result (make-array (* d1 d2) :element-type '(complex double-float))))
    (dotimes (i d1 result)
      (dotimes (j d2)
        (setf (aref result (+ (* i d2) j))
              (* (aref v1 i) (aref v2 j)))))))

(defun tensor-product-matrices (m1 d1 m2 d2)
  "Kronecker product of two matrices (stored as 1D, row-major)"
  (let* ((n (* d1 d2))
         (result (make-array (* n n) :element-type '(complex double-float) :initial-element #C(0.0d0 0.0d0))))
    (dotimes (i d1 result)
      (dotimes (j d1)
        (dotimes (k d2)
          (dotimes (l d2)
            (setf (aref result (+ (* (+ (* i d2) k) n) (+ (* j d2) l)))
                  (* (aref m1 (+ (* i d1) j))
                     (aref m2 (+ (* k d2) l))))))))))

(defun matrix-multiply (m1 m2 dim)
  "Multiply two dim×dim matrices (1D row-major)"
  (let ((result (make-array (* dim dim) :element-type '(complex double-float) :initial-element #C(0.0d0 0.0d0))))
    (dotimes (i dim result)
      (dotimes (j dim)
        (dotimes (k dim)
          (incf (aref result (+ (* i dim) j))
                (* (aref m1 (+ (* i dim) k))
                   (aref m2 (+ (* k dim) j)))))))))

(defun apply-matrix (m v dim)
  "Apply dim×dim matrix to dim-vector"
  (let ((result (make-array dim :element-type '(complex double-float) :initial-element #C(0.0d0 0.0d0))))
    (dotimes (i dim result)
      (dotimes (j dim)
        (incf (aref result i)
              (* (aref m (+ (* i dim) j)) (aref v j)))))))

;;; ============================================================
;;; 2. DENSITY MATRICES
;;; ============================================================

(defun state-to-density (v)
  "|ψ⟩⟨ψ|"
  (let* ((dim (length v))
         (rho (make-array (* dim dim) :element-type '(complex double-float))))
    (dotimes (i dim rho)
      (dotimes (j dim)
        (setf (aref rho (+ (* i dim) j))
              (* (aref v i) (conjugate (aref v j))))))))

(defun trace-matrix (rho dim)
  "Tr(ρ)"
  (let ((tr #C(0.0d0 0.0d0)))
    (dotimes (i dim tr)
      (incf tr (aref rho (+ (* i dim) i))))))

(defun trace-distance (rho sigma dim)
  "D(ρ,σ) = ½||ρ-σ||₁ (simplified: Frobenius norm as proxy)"
  (let ((sum 0.0d0))
    (dotimes (i (* dim dim))
      (let ((diff (- (aref rho i) (aref sigma i))))
        (incf sum (+ (* (realpart diff) (realpart diff))
                     (* (imagpart diff) (imagpart diff))))))
    (/ (sqrt sum) 2.0d0)))

(defun von-neumann-entropy (rho dim)
  "S(ρ) = -Tr(ρ log ρ) via eigenvalues of diagonal"
  (let ((entropy 0.0d0))
    (dotimes (i dim entropy)
      (let ((p (realpart (aref rho (+ (* i dim) i)))))
        (when (> p 1.0d-15)
          (decf entropy (* p (log p))))))))

;;; ============================================================
;;; 3. WORMHOLE GEOMETRY
;;; ============================================================

(defstruct rn-params
  (M 1.0d0 :type double-float)
  (Q 0.5d0 :type double-float)
  (G 1.0d0 :type double-float)
  (hbar 1.0d0 :type double-float))

(defun horizon-radius (p)
  (+ (rn-params-M p)
     (sqrt (- (expt (rn-params-M p) 2)
              (expt (rn-params-Q p) 2)))))

(defun horizon-area (p)
  (* 4.0d0 pi (expt (horizon-radius p) 2)))

(defun bekenstein-hawking-entropy (p)
  (/ (horizon-area p) (* 4.0d0 (rn-params-G p) (rn-params-hbar p))))

(defun discretize-throat (p n-points)
  "Position basis for quantum walk on throat"
  (let ((circumference (* 2.0d0 pi (horizon-radius p))))
    (loop for i below n-points
          collect (* circumference (/ (coerce i 'double-float) n-points)))))

;;; ============================================================
;;; 4. QUANTUM WALK OPERATOR
;;; ============================================================

(defun shift-operator (n)
  "Shift on position⊗coin space (2N × 2N matrix)"
  (let* ((dim (* 2 n))
         (S (make-array (* dim dim) :element-type '(complex double-float) :initial-element #C(0.0d0 0.0d0))))
    (dotimes (x n S)
      ;; |x+1⟩⟨x| ⊗ |1⟩⟨1| (right-moving)
      (let ((x1 (mod (1+ x) n)))
        (setf (aref S (+ (* (+ (* x1 2) 1) dim) (+ (* x 2) 1))) #C(1.0d0 0.0d0)))
      ;; |x-1⟩⟨x| ⊗ |0⟩⟨0| (left-moving)
      (let ((x1 (mod (+ x n -1) n)))
        (setf (aref S (+ (* (+ (* x1 2) 0) dim) (+ (* x 2) 0))) #C(1.0d0 0.0d0))))))

(defun hadamard-coin ()
  "2×2 Hadamard matrix"
  (let ((h (make-array 4 :element-type '(complex double-float)))
        (inv-sqrt2 (/ 1.0d0 (sqrt 2.0d0))))
    (setf (aref h 0) (complex inv-sqrt2 0.0d0)   ; H[0,0]
          (aref h 1) (complex inv-sqrt2 0.0d0)   ; H[0,1]
          (aref h 2) (complex inv-sqrt2 0.0d0)   ; H[1,0]
          (aref h 3) (complex (- inv-sqrt2) 0.0d0)) ; H[1,1]
    h))

(defun identity-matrix (dim)
  (let ((I (make-array (* dim dim) :element-type '(complex double-float) :initial-element #C(0.0d0 0.0d0))))
    (dotimes (i dim I)
      (setf (aref I (+ (* i dim) i)) #C(1.0d0 0.0d0)))))

(defun walk-operator (n)
  "W = S · (I_pos ⊗ H_coin) on 2N-dimensional space"
  (let* ((dim (* 2 n))
         (S (shift-operator n))
         (I-pos (identity-matrix n))
         (H (hadamard-coin))
         (I-tensor-H (tensor-product-matrices I-pos n H 2))
         (W (matrix-multiply S I-tensor-H dim)))
    W))

;;; ============================================================
;;; 5. ENTROPY PROJECTION
;;; ============================================================

(defun entropy-projector (state s-bh)
  "Project state to satisfy S ≤ S_BH"
  (let* ((dim (length state))
         (rho (state-to-density state))
         (S (von-neumann-entropy rho dim)))
    (if (<= S s-bh)
        state
        ;; Collapse to basis state with lowest entropy (most peaked)
        (let ((max-idx 0)
              (max-prob 0.0d0))
          (dotimes (i dim)
            (let ((p (+ (* (realpart (aref state i)) (realpart (aref state i)))
                        (* (imagpart (aref state i)) (imagpart (aref state i))))))
              (when (> p max-prob)
                (setf max-prob p max-idx i))))
          (let ((projected (make-state-vector dim)))
            (setf (aref projected max-idx) #C(1.0d0 0.0d0))
            projected)))))

;;; ============================================================
;;; 6. MEASUREMENT & BORN RULE
;;; ============================================================

(defun born-probabilities (state)
  "Compute |α_i|² for all basis states"
  (map 'vector (lambda (c) (+ (* (realpart c) (realpart c))
                               (* (imagpart c) (imagpart c))))
       state))

(defun sample-from-distribution (probs)
  "Sample index according to probability distribution"
  (let ((r (random 1.0d0))
        (cumulative 0.0d0))
    (dotimes (i (length probs) (1- (length probs)))
      (incf cumulative (aref probs i))
      (when (< r cumulative)
        (return i)))))

(defun collapse-state (state outcome)
  "Collapse to basis state |outcome⟩"
  (let ((new-state (make-state-vector (length state))))
    (setf (aref new-state outcome) #C(1.0d0 0.0d0))
    new-state))

(defun measure-program (state)
  "Projective measurement → (outcome, post-measurement state)"
  (let* ((probs (born-probabilities state))
         (outcome (sample-from-distribution probs))
         (collapsed (collapse-state state outcome)))
    (values outcome collapsed)))

;;; ============================================================
;;; 7. EVOLUTION INSTRUMENT
;;; ============================================================

(defun evolution-step-quantum (state walk-op dim s-bh)
  "Single evolution: Walk → Entropy check → Measure → Collapse"
  (let* (;; 1. Quantum walk
         (walked (apply-matrix walk-op state dim))
         ;; 2. Entropy projection
         (projected (entropy-projector walked s-bh))
         ;; 3. Normalize
         (normalized (normalize! projected)))
    ;; 4. Measure (collapse for self-modification)
    (multiple-value-bind (outcome post-state) (measure-program normalized)
      (values outcome post-state (von-neumann-entropy (state-to-density post-state) dim)))))

;;; ============================================================
;;; 8. AGENT
;;; ============================================================

(defstruct agent-state
  (state nil)
  (walk-op nil)
  (dim 0 :type fixnum)
  (s-bh 0.0d0 :type double-float)
  (step 0 :type fixnum)
  (trajectory nil :type list))

(defun run-agent (agent max-steps)
  (loop for t from 0 below max-steps
        do (multiple-value-bind (outcome new-state entropy)
               (evolution-step-quantum (agent-state-state agent)
                                       (agent-state-walk-op agent)
                                       (agent-state-dim agent)
                                       (agent-state-s-bh agent))
             (setf (agent-state-state agent) new-state)
             (incf (agent-state-step agent))
             (push (list :step t :outcome outcome :entropy entropy)
                   (agent-state-trajectory agent))
             (format t "[Step ~3D] outcome=~A entropy=~,6f (bound=~,6f)~%"
                     t outcome entropy (agent-state-s-bh agent)))
        finally (return (nreverse (agent-state-trajectory agent)))))

(defun initialize-quantum-agent (&key (n-geometry 16) (M 1.0d0) (Q 0.1d0))
  "Initialize quantum agent on discretized wormhole throat"
  (let* ((params (make-rn-params :M M :Q Q :G 1.0d0 :hbar 1.0d0))
         (s-bh (bekenstein-hawking-entropy params))
         (dim (* 2 n-geometry)) ; position ⊗ coin
         (W (walk-operator n-geometry))
         ;; Initial state: uniform superposition on position, |→⟩ coin
         (psi0 (make-state-vector dim)))
    ;; |ψ₀⟩ = (1/√N) Σ_x |x⟩|→⟩
    (let ((amp (complex (/ 1.0d0 (sqrt (coerce n-geometry 'double-float))) 0.0d0)))
      (dotimes (x n-geometry)
        (setf (aref psi0 (+ (* x 2) 1)) amp))) ; coin=1 means |→⟩
    (format t "~%=== Quantum Marlborg-Wormhole Agent ===~%")
    (format t "Geometry: N=~A points on throat~%" n-geometry)
    (format t "Wormhole: M=~A Q=~A r+=~,4f~%" M Q (horizon-radius params))
    (format t "Bekenstein-Hawking entropy bound: S_BH=~,6f~%" s-bh)
    (format t "Hilbert space dim: ~A~%~%" dim)
    (make-agent-state :state psi0 :walk-op W :dim dim :s-bh s-bh)))

;;; Entry point
(defun main ()
  (let* ((agent (initialize-quantum-agent :n-geometry 32 :M 2.0d0 :Q 0.5d0))
         (trajectory (run-agent agent 50)))
    (format t "~%Evolution complete. ~A steps.~%" (length trajectory))
    (format t "Final entropy: ~,6f~%" (getf (car (last trajectory)) :entropy))
    trajectory))
