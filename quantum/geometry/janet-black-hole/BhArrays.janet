(defn metric-tensor
  "Lorentzian metric with signature (-,+,+,+) and invariants"
  [g_tt g_rr g_thth g_phph]
  (def m {:g_tt g_tt
          :g_rr g_rr
          :g_thth g_thth
          :g_phph g_phph
          :signature [-1 1 1 1]
          :invariant (fn [m]
                       (and (< (m :g_tt) 0)
                            (> (m :g_rr) 0)
                            (> (m :g_thth) 0)
                            (> (m :g_phph) 0)
                            (> (* (m :g_thth) (m :g_phph)) 0)))})
  (assert ((m :invariant) m) "Metric violates Lorentzian signature")
  m)

(defn metric-determinant
  "Compute determinant of diagonal metric: g_tt * g_rr * g_thth * g_phph"
  [m]
  (* (m :g_tt) (m :g_rr) (m :g_thth) (m :g_phph)))

(defn metric-inverse
  "Compute inverse metric (diagonal case)"
  [m]
  (metric-tensor
    (/ 1 (m :g_tt))
    (/ 1 (m :g_rr))
    (/ 1 (m :g_thth))
    (/ 1 (m :g_phph))))

# =========================================================================
# SCHWARZSCHILD METRIC
# =========================================================================

(defn schwarzschild-metric
  "Exact Schwarzschild metric at radius r"
  [M r]
  (assert (> M 0) "Mass must be positive")
  (assert (> r (* 2 M)) "Radius must be outside event horizon")

  (def rs (* 2 M))
  (def f (- 1 (/ rs r)))

  (metric-tensor
    (- f)                        # g_tt = -(1 - 2M/r)
    (/ 1 f)                      # g_rr = 1/(1 - 2M/r)
    (* r r)                      # g_θθ = r²
    (* r r (math/sin 1) (math/sin 1))))  # g_φφ = r²sin²θ (θ=1 for equatorial)

(defn schwarzschild-horizon
  "Event horizon radius: r_s = 2M"
  [M]
  (* 2 M))

(defn schwarzschild-is-outside-horizon?
  "Check if radius is outside event horizon"
  [M r]
  (> r (schwarzschild-horizon M)))

# =========================================================================
(defn kerr-outer-horizon
  "Outer event horizon: r₊ = M + √(M² - a²)"
  [M a]
  (+ M (math/sqrt (- (* M M) (* a a)))))

(defn kerr-inner-horizon
  "Inner event horizon: r₋ = M - √(M² - a²)"
  [M a]
  (- M (math/sqrt (- (* M M) (* a a)))))

(defn kerr-is-outside-horizon?
  "Check if radius is outside outer horizon"
  [M a r]
  (> r (kerr-outer-horizon M a)))

# =========================================================================
# BLACK HOLE THERMODYNAMICS (VERIFIED OPERATIONS)
# =========================================================================

(defn surface-gravity
  "Surface gravity κ from metric (exact for Schwarzschild/Kerr)"
  [metric M &opt a]
  (default a 0)

  (if (= a 0)
    # Schwarzschild: κ = 1/(4M)
    (/ 1 (* 4 M))
    # Kerr: κ = (r₊ - M) / (2Mr₊)
    (let [r_plus (kerr-outer-horizon M a)]
      (/ (- r_plus M) (* 2 M r_plus)))))

(defn horizon-area
  "Event horizon area A"
  [M &opt a]
  (default a 0)

  (if (= a 0)
    # Schwarzschild: A = 4πr_s² = 16πM²
    (* 16 math/pi M M)
    # Kerr: A = 4π(r₊² + a²)
    (let [r_plus (kerr-outer-horizon M a)]
      (* 4 math/pi (+ (* r_plus r_plus) (* a a))))))

(defn bekenstein-hawking-entropy
  "Bekenstein-Hawking entropy: S = A/4"
  [M &opt a]
  (default a 0)
  (/ (horizon-area M a) 4))

(defn hawking-temperature
  "Hawking temperature: T = κ/(2π)"
  [M &opt a]
  (default a 0)
  (/ (surface-gravity nil M a) (* 2 math/pi)))

(defn angular-velocity
  "Angular velocity Ω = a/(2Mr₊) (Kerr only)"
  [M a]
  (assert (> a 0) "Angular velocity requires rotating black hole")
  (let [r_plus (kerr-outer-horizon M a)]
    (/ a (* 2 M r_plus))))
(defn first-law-check
  "Verify first law: dM = (κ/2π) dS + Ω dJ"
  [M dM &opt a dJ]
  (default a 0)
  (default dJ 0)
  (assert (and (= a 0) (= dJ 0) (> M 0)) "Schwarzschild-only first-law scope")

  (def kappa (surface-gravity nil M a))
  (def S (bekenstein-hawking-entropy M a))

  # For Schwarzschild: dS/dM = 8πM
  (def dS (* 8 math/pi M dM))

  (def lhs dM)
  (def rhs-entropy (* (/ kappa (* 2 math/pi)) dS))
  (def rhs-angular (if (> a 0)
                     (* (angular-velocity M a) dJ)
                     0))
  (def rhs (+ rhs-entropy rhs-angular))

  (def eps 1e-10)
  (def satisfied (< (math/abs (- lhs rhs)) eps))

  {:lhs lhs
   :rhs rhs
   :difference (- lhs rhs)
   :satisfied satisfied
   :kappa kappa
   :dS dS
   :Omega (if (> a 0) (angular-velocity M a) 0)})


(defn bounded-physical [M a]
  (assert (and (number? M) (number? a) (> M 0) (<= M 1000000)
               (>= a 0) (<= a M)) "mass/spin outside bounded numerical domain")
  true)

(defn thermodynamics [M a]
  (bounded-physical M a)
  [(kerr-outer-horizon M a) (kerr-inner-horizon M a) (surface-gravity nil M a)
   (horizon-area M a) (bekenstein-hawking-entropy M a) (hawking-temperature M a)
   (if (= a 0) 0 (angular-velocity M a))])
