# Repaired executable API derived from Ahmad Parr's supplied bob_quantum code.
# Uses explicit reference ABI library configuration; never loads the mismatched
# user-provided native library names or prototypes by guessing.
(var library nil)
(var functions @{})
(defn use-library [path] (set library (ffi/native path)) (set functions @{}) true)
(defn- call-native [name ret types & args]
  (assert library "Load the qualified native library first")
  (def key [name ret types])
  (def f (or (get functions key)
    (let [ptr (assert (ffi/lookup library name) (string "Missing native symbol " name))
          sig (ffi/signature :default ret ;types)]
      (put functions key (fn [& x] (ffi/call ptr sig ;x)))
      (get functions key))))
  (f ;args))
(defn- check [rc] (assert (= rc 0) (string "native status " rc)) rc)
(defn- buf [n] (def b @"") (for i 0 n (buffer/push-byte b 0)) b)
(defn- ptr [h kind] (assert (and (= (h :type) kind) (h :live)) "Closed or wrong handle") (h :ptr))
(defn- live [p kind] (assert p "Allocation rejected") @{:ptr p :type kind :live true})
(defn- destroy [h kind symbol] (call-native symbol :void [:ptr] (ptr h kind)) (put h :live false))
(defn- number-s64 [b] (int/to-number (ffi/read :s64 b)))
(defn rng-create [&opt seed] (default seed 42) (assert (and (int? seed) (<= 0 seed 9007199254740991))) (live (call-native "bob_rng_create" :ptr [:s64] seed) :rng))
(defn rng-destroy [r] (destroy r :rng "bob_rng_destroy"))
(defn rng-seed [r seed] (assert (and (int? seed) (<= 0 seed 9007199254740991))) (check (call-native "bob_rng_seed" :int [:ptr :s64] (ptr r :rng) seed)))
(defn rng-uniform [r] (def b (buf 8)) (check (call-native "pl_bob_uniform" :int [:ptr :ptr] (ptr r :rng) b)) (ffi/read :double b))
(defn rng-normal [r] (def b (buf 8)) (check (call-native "pl_rng_normal" :int [:ptr :ptr] (ptr r :rng) b)) (ffi/read :double b))
(defn rng-integer [r lo hi] (assert (and (int? lo) (int? hi) (<= -2147483648 lo hi 2147483647))) (def b (buf 8)) (check (call-native "pl_rng_integer" :int [:ptr :s64 :s64 :ptr] (ptr r :rng) lo hi b)) (number-s64 b))
(defn rng-batch-uniform [r n] (assert (and (int? n) (<= 0 n 4096))) (seq [i :range [0 n]] (rng-uniform r)))
(defn rng-batch-normal [r n] (assert (and (int? n) (<= 0 n 4096))) (seq [i :range [0 n]] (rng-normal r)))
(defn rng-get-state [r] (def b (buf 48)) (check (call-native "pl_rng_save" :int [:ptr :ptr] (ptr r :rng) b)) b)
(defn rng-set-state [state] (assert (= (length state) 48)) (live (call-native "pl_rng_restore" :ptr [:ptr] state) :rng))
(defn with-rng [seed f] (def r (rng-create seed)) (defer (rng-destroy r) (f r)))
(defn state-create [n &opt initial seed]
  (default initial :zero) (default seed 42)
  (assert (and (int? n) (<= 1 n 4)))
  (def kind (case initial :zero 0 :plus 1 :random 2 (error "Unknown initial state")))
  (def h (live (call-native "pl_state_init" :ptr [:int :int :s64] n kind seed) :state))
  (put h :n n) (put h :rng (rng-create seed)) h)
(defn state-destroy [s] (rng-destroy (s :rng)) (destroy s :state "bob_state_destroy"))
(defn with-state [n f] (def s (state-create n)) (defer (state-destroy s) (f s)))
(defn state-apply-gate [s gate q &opt params]
  (default params [])
  (assert (and (int? q) (<= 0 q) (< q (s :n))))
  (def code (case gate :i 0 :x 1 :y 2 :z 3 :h 4 :s 5 :t 6 :rx 10 :ry 11 :rz 12 (error "Unknown gate")))
  (if (< code 10)
    (do (assert (empty? params)) (check (call-native "bob_gate_apply" :int [:ptr :int :s64] (ptr s :state) code q)))
    (do (assert (= 1 (length params))) (check (call-native "pl_state_rotate" :int [:ptr :int :s64 :double] (ptr s :state) code q (params 0))))))
(defn state-apply-controlled [s gate c t &opt params]
  (default params []) (assert (empty? params))
  (assert (and (int? c) (int? t) (<= 0 c) (< c (s :n)) (<= 0 t) (< t (s :n)) (not= c t)))
  (def code (case gate :x 7 :cnot 7 :z 8 :cz 8 :swap 9 (error "Unsupported controlled gate")))
  (check (call-native "pl_state_control" :int [:ptr :int :s64 :s64] (ptr s :state) code c t)))
(defn state-amplitudes [s]
  (seq [k :range [0 (blshift 1 (s :n))]]
    (def re (buf 8)) (def im (buf 8))
    (check (call-native "pl_bob_state_amp" :int [:ptr :s64 :ptr :ptr] (ptr s :state) k re im))
    [(ffi/read :double re) (ffi/read :double im)]))
(defn state-normalize [s] (check (call-native "bob_state_normalize" :int [:ptr] (ptr s :state))))
(defn state-clone [s] (def h (live (call-native "pl_state_clone" :ptr [:ptr] (ptr s :state)) :state)) (put h :n (s :n)) (put h :rng (rng-set-state (rng-get-state (s :rng)))) h)
(defn state-measure [s q]
  (assert (and (int? q) (<= 0 q) (< q (s :n))))
  (def bit (buf 8)) (def prob (buf 8))
  (check (call-native "pl_state_measure" :int [:ptr :ptr :s64 :ptr :ptr] (ptr s :state) (ptr (s :rng) :rng) q bit prob))
  [(number-s64 bit) (ffi/read :double prob)])
(defn state-measure-multi [s qs]
  (assert (= (length qs) (length (distinct qs))))
  (var p 1) (def bits @[])
  (each q qs (def [bit pr] (state-measure s q)) (array/push bits bit) (set p (* p pr)))
  [bits p])
(defn state-fidelity [s t]
  (assert (= (s :n) (t :n)))
  (var re 0) (var im 0)
  (def aa (state-amplitudes s)) (def bb (state-amplitudes t))
  (for i 0 (length aa) (def [ar ai] (aa i)) (def [br bi] (bb i)) (+= re (+ (* ar br) (* ai bi))) (+= im (- (* ar bi) (* ai br))))
  (+ (* re re) (* im im)))
(defn state-expectation [s operator-str]
  # Supplied string interface: bounded single Pauli X/Y/Z + decimal qubit index.
  (assert (and (string? operator-str) (= 2 (length operator-str))))
  (def gate (case (string/slice operator-str 0 1) "X" :x "Y" :y "Z" :z (error "Expected Xq, Yq or Zq")))
  (def q (scan-number (string/slice operator-str 1)))
  (assert (and (int? q) (<= 0 q) (< q (s :n))))
  (def t (state-clone s))
  (defer (state-destroy t)
    (state-apply-gate t gate q)
    (var re 0)
    (def aa (state-amplitudes s)) (def bb (state-amplitudes t))
    (for i 0 (length aa) (def [ar ai] (aa i)) (def [br bi] (bb i)) (+= re (+ (* ar br) (* ai bi))))
    re))
(defn lattice-create [nx ny nz coupling &opt seed]
  (default seed 42)
  (each n [nx ny nz] (assert (and (int? n) (<= 2 n 4))))
  (assert (and (number? coupling) (<= -1 coupling 1)))
  (def h (live (call-native "pl_lattice_create" :ptr [:s64 :s64 :s64 :double :s64] nx ny nz coupling seed) :lattice))
  (put h :size [nx ny nz]) h)
(defn lattice-destroy [l] (destroy l :lattice "bob_lattice_destroy"))
(defn with-lattice [nx ny nz coupling f] (def l (lattice-create nx ny nz coupling)) (defer (lattice-destroy l) (f l)))
(defn lattice-energy [l] (call-native "bob_lattice_get_energy" :double [:ptr] (ptr l :lattice)))
(defn lattice-evolve [l steps] (assert (and (int? steps) (<= 0 steps 64))) (for i 0 steps (check (call-native "bob_lattice_evolve" :int [:ptr :double] (ptr l :lattice) 0.01))) (lattice-energy l))
(defn lattice-connectivity [l] (def b (buf 8)) (check (call-native "pl_lattice_entropy" :int [:ptr :ptr] (ptr l :lattice) b)) (ffi/read :double b))
(defn lattice-entropy [l]
  # The authorized reference exposes connectivity, not a density spectrum.
  (ptr l :lattice) (error "Von Neumann lattice entropy requires the supplied native density-operator ABI"))
(defn lattice-site [l i j k]
  (def [nx ny nz] (l :size)) (assert (and (int? i) (int? j) (int? k) (<= 1 i nx) (<= 1 j ny) (<= 1 k nz)))
  (def re (buf 8)) (def im (buf 8)) (def en (buf 8))
  (check (call-native "pl_lattice_site" :int [:ptr :s64 :s64 :s64 :ptr :ptr :ptr] (ptr l :lattice) i j k re im en))
  [(ffi/read :double re) (ffi/read :double im) (ffi/read :double en)])
(defn lattice-magnetization [l site]
  (assert (= 3 (length site))) (get (lattice-site l ;site) 0))
(defn lattice-snapshot [l]
  (def [nx ny nz] (l :size)) (def a @[])
  (for k 1 (+ 1 nz) (for j 1 (+ 1 ny) (for i 1 (+ 1 nx) (array/push a (lattice-site l i j k)))))
  a)
(defn lattice-correlation [l distance]
  # Explicit reference observable: periodic x-directed real phase correlation.
  (def [nx ny nz] (l :size)) (assert (and (int? distance) (<= 0 distance nx)))
  (var total 0)
  (for k 1 (+ 1 nz) (for j 1 (+ 1 ny) (for i 1 (+ 1 nx)
    (def [ar ai ae] (lattice-site l i j k))
    (def [br bi be] (lattice-site l (+ 1 (% (+ (- i 1) distance) nx)) j k))
    (+= total (+ (* ar br) (* ai bi))))))
  (/ total (* nx ny nz)))
(defn lattice-apply-field [l min-x min-y min-z max-x max-y max-z strength]
  (check (call-native "pl_lattice_field" :int [:ptr :s64 :s64 :s64 :s64 :s64 :s64 :double] (ptr l :lattice) min-x min-y min-z max-x max-y max-z strength)))
(defn hamiltonian-create [n &opt ham-type]
  (default ham-type :dense) (assert (and (int? n) (<= 1 n 4) (= ham-type :dense)) "Reference Hamiltonian supports dense diagonal terms")
  (def h (live (call-native "bob_hamiltonian_create" :ptr [:s64] (blshift 1 n)) :ham)) (put h :n n) h)
(defn hamiltonian-destroy [h] (destroy h :ham "bob_hamiltonian_destroy"))
(defn with-hamiltonian [n f] (def h (hamiltonian-create n)) (defer (hamiltonian-destroy h) (f h)))
(defn hamiltonian-add-term [h coeff-re coeff-im qubits]
  # Bare qubit lists denote explicit diagonal Pauli-Z products in this derivative.
  (assert (= coeff-im 0) "Non-Hermitian coefficient rejected")
  (var mask 0)
  (each q qubits (assert (and (int? q) (<= 0 q) (< q (h :n)))) (set mask (bor mask (blshift 1 q))))
  (check (call-native "pl_ham_add_z" :int [:ptr :double :s64] (ptr h :ham) coeff-re mask)))
(defn hamiltonian-expectation [h s]
  (assert (= (h :n) (s :n))) (def x (buf 8))
  (check (call-native "pl_ham_expect" :int [:ptr :ptr :ptr] (ptr h :ham) (ptr s :state) x))
  [(ffi/read :double x) 0])
(defn hamiltonian-eigenvalues [h n-vals]
  (assert (and (int? n-vals) (<= 1 n-vals (blshift 1 (h :n)))))
  (def vals (seq [i :range [0 (blshift 1 (h :n))]]
    (def x (buf 8)) (check (call-native "pl_ham_diag" :int [:ptr :s64 :ptr] (ptr h :ham) i x)) (ffi/read :double x)))
  (slice (sort vals) 0 n-vals))
(defn hamiltonian-time-evolve [h s time]
  (assert (= (h :n) (s :n)))
  (def q (live (call-native "pl_ham_evolve" :ptr [:ptr :ptr :double] (ptr h :ham) (ptr s :state) time) :state))
  (put q :n (s :n)) (put q :rng (rng-set-state (rng-get-state (s :rng)))) q)
(defn example-simple-rng []
  (with-rng 12345 (fn [r] [(rng-uniform r) (rng-normal r) (rng-integer r 0 100)])))
(defn example-quantum-circuit []
  (with-state 2 (fn [s] (state-apply-gate s :h 0) (state-apply-controlled s :x 0 1) (state-measure s 0))))
(defn example-lattice-evolution []
  (with-lattice 2 2 2 1 (fn [l]
    (seq [i :range [0 10]] (do (lattice-evolve l 1) {:energy (lattice-energy l) :connectivity (lattice-connectivity l)})))))
(defn example-vqe-ansatz []
  (with-hamiltonian 2 (fn [h] (hamiltonian-add-term h 1 0 [0])
    (with-state 2 (fn [s] (state-apply-gate s :ry 0 [1.5]) (state-apply-gate s :rz 0 [0.7]) (hamiltonian-expectation h s))))))
