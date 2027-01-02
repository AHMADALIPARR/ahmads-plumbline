# quantum_vm.janet - Janet VM with quantum/Hilbert space semantics
# Quantum walk on wormhole geometry, BH entropy bound, measurement-induced evolution

(defn complex [r i] {:re r :im i})
(defn c+ [a b] (complex (+ (a :re) (b :re)) (+ (a :im) (b :im))))
(defn c* [a b] (complex (- (* (a :re) (b :re)) (* (a :im) (b :im)))
                        (+ (* (a :re) (b :im)) (* (a :im) (b :re)))))
(defn c-conj [a] (complex (a :re) (- (a :im))))
(defn c-abs2 [a] (+ (* (a :re) (a :re)) (* (a :im) (a :im))))
(defn c-scale [s a] (complex (* s (a :re)) (* s (a :im))))

(def ZERO (complex 0 0))
(def ONE (complex 1 0))

# Wormhole parameters
(defn make-rn-params [M Q G hbar]
  {:M M :Q Q :G G :hbar hbar})

(defn horizon-radius [p]
  (+ (p :M) (math/sqrt (- (* (p :M) (p :M)) (* (p :Q) (p :Q))))))

(defn horizon-area [p]
  (* 4 math/pi (math/pow (horizon-radius p) 2)))

(defn bekenstein-hawking-entropy [p]
  (/ (horizon-area p) (* 4 (p :G) (p :hbar))))

# State vector operations
(defn make-state [dim]
  (array/new-filled dim ZERO))

(defn normalize [state]
  (var norm 0)
  (each amp state
    (+= norm (c-abs2 amp)))
  (set norm (math/sqrt norm))
  (if (> norm 1e-15)
    (map |(c-scale (/ 1 norm) $) state)
    state))

(defn inner-product [v1 v2]
  (var sum ZERO)
  (for i 0 (length v1)
    (set sum (c+ sum (c* (c-conj (get v1 i)) (get v2 i)))))
  sum)

# Quantum walk
(defn shift-operator [N]
  "Build 2N×2N shift matrix as function"
  (fn [state]
    (def dim (* 2 N))
    (def result (make-state dim))
    (for x 0 N
      # Right-moving: |x+1⟩⟨x| ⊗ |1⟩⟨1|
      (let [x1 (% (+ x 1) N)
            src-idx (+ (* x 2) 1)
            dst-idx (+ (* x1 2) 1)]
        (put result dst-idx (c+ (get result dst-idx) (get state src-idx))))
      # Left-moving: |x-1⟩⟨x| ⊗ |0⟩⟨0|
      (let [x1 (% (+ x N -1) N)
            src-idx (+ (* x 2) 0)
            dst-idx (+ (* x1 2) 0)]
        (put result dst-idx (c+ (get result dst-idx) (get state src-idx)))))
    result))

(defn hadamard-coin [state N]
  "Apply Hadamard to coin register for each position"
  (def inv-sqrt2 (/ 1 (math/sqrt 2)))
  (def result (make-state (* 2 N)))
  (for x 0 N
    (let [a0 (get state (+ (* x 2) 0))  # |←⟩ amplitude
          a1 (get state (+ (* x 2) 1))  # |→⟩ amplitude
          new0 (c-scale inv-sqrt2 (c+ a0 a1))
          new1 (c-scale inv-sqrt2 (c+ a0 (c-scale -1 a1)))]  # H|1⟩ = (|0⟩-|1⟩)/√2
      (put result (+ (* x 2) 0) new0)
      (put result (+ (* x 2) 1) new1)))
  result)

(defn walk-step [state N]
  "W = S · (I⊗H)"
  (-> state
      (hadamard-coin N)
      ((shift-operator N))))

# Entropy
(defn von-neumann-entropy [state]
  "S = -Σ p_i log(p_i) where p_i = |α_i|²"
  (var S 0)
  (each amp state
    (let [p (c-abs2 amp)]
      (when (> p 1e-15)
        (-= S (* p (math/log p))))))
  S)

(defn entropy-project [state S_BH]
  "Project onto S ≤ S_BH subspace"
  (let [S (von-neumann-entropy state)]
    (if (<= S S_BH)
      state
      # Collapse to most probable basis state
      (do
        (var max-idx 0)
        (var max-p 0)
        (for i 0 (length state)
          (let [p (c-abs2 (get state i))]
            (when (> p max-p)
              (set max-p p)
              (set max-idx i))))
        (def collapsed (make-state (length state)))
        (put collapsed max-idx ONE)
        collapsed))))

# Measurement
(defn born-probabilities [state]
  (map c-abs2 state))

(defn sample-outcome [probs]
  (def r (math/random))
  (var cumulative 0)
  (var result (- (length probs) 1))
  (for i 0 (length probs)
    (+= cumulative (get probs i))
    (when (< r cumulative)
      (set result i)
      (break)))
  result)

(defn measure-and-collapse [state]
  (def probs (born-probabilities state))
  (def outcome (sample-outcome probs))
  (def collapsed (make-state (length state)))
  (put collapsed outcome ONE)
  {:outcome outcome :state collapsed :probs probs})

# Evolution instrument
(defn evolution-step [state N S_BH]
  "Φ(|ψ⟩) = Project ∘ Walk"
  (-> state
      (walk-step N)
      (entropy-project S_BH)
      normalize))

# Agent
(defn run-quantum-agent [&named n-geometry M Q max-steps]
  (default n-geometry 16)
  (default M 1.0)
  (default Q 0.1)
  (default max-steps 50)

  (def params (make-rn-params M Q 1.0 1.0))
  (def S_BH (bekenstein-hawking-entropy params))
  (def dim (* 2 n-geometry))

  (print (string/format "=== Quantum Marlborg-Wormhole Agent (Janet) ==="))
  (print (string/format "Geometry: N=%d points on throat" n-geometry))
  (print (string/format "Wormhole: M=%.2f Q=%.2f r+=%.4f" M Q (horizon-radius params)))
  (print (string/format "Bekenstein-Hawking entropy: S_BH=%.6f" S_BH))
  (print (string/format "Hilbert space dim: %d" dim))
  (print "")

  # Initial state: uniform on position, |→⟩ coin
  (var state (make-state dim))
  (def amp (c-scale (/ 1 (math/sqrt n-geometry)) ONE))
  (for x 0 n-geometry
    (put state (+ (* x 2) 1) amp))

  (def trajectory @[])

  (for t 0 max-steps
    (set state (evolution-step state n-geometry S_BH))
    (def S (von-neumann-entropy state))
    (def measurement (measure-and-collapse state))
    (set state (measurement :state))
    (def record {:step t :outcome (measurement :outcome) :entropy S})
    (array/push trajectory record)
    (print (string/format "[Step %3d] outcome=%d entropy=%.6f (bound=%.6f)"
                          t (measurement :outcome) S S_BH)))

  (print (string/format "\nEvolution complete. %d steps." (length trajectory)))
  trajectory)

# Main
(defn main [&]
  (run-quantum-agent :n-geometry 32 :M 2.0 :Q 0.5 :max-steps 50))
