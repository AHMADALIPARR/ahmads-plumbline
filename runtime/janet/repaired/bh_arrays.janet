# Repaired from Ahmad Parr's supplied bh_arrays.janet source.
# Copyright (c) 2026 SnapKitty Collective. Original received source is locked.
# Numerical geometry uses G=c=hbar=k_B=1. No generated theorem credit until Coq runs.
(defn metric-tensor [g_tt g_rr g_thth g_phph &opt g_tph]
  (default g_tph 0)
  (def m {:g_tt g_tt :g_rr g_rr :g_thth g_thth :g_phph g_phph :g_tph g_tph
          :signature [-1 1 1 1]
          :invariant (fn [m] (and (< (- (* (m :g_tt) (m :g_phph)) (* (m :g_tph) (m :g_tph))) 0)
                                    (> (m :g_rr) 0) (> (m :g_thth) 0)))})
  (assert ((m :invariant) m) "Metric violates Lorentzian block signature")
  m)
(defn metric-determinant [m]
  (* (- (* (m :g_tt) (m :g_phph)) (* (m :g_tph) (m :g_tph))) (m :g_rr) (m :g_thth)))
(defn metric-inverse [m]
  (def det (- (* (m :g_tt) (m :g_phph)) (* (m :g_tph) (m :g_tph))))
  (metric-tensor (/ (m :g_phph) det) (/ 1 (m :g_rr)) (/ 1 (m :g_thth))
                 (/ (m :g_tt) det) (/ (- (m :g_tph)) det)))
(defn contract-positive [name value] (assert (and (number? value) (> value 0)) (string name " must be positive")) value)
(defn contract-non-negative [name value] (assert (and (number? value) (>= value 0)) (string name " must be nonnegative")) value)
(defn contract-in-range [name value lo hi] (assert (and (number? value) (<= lo value) (<= value hi)) (string name " outside range")) value)
(defn contract-physical-black-hole [M a]
  (contract-in-range "Mass" M 1e-9 1000000)
  (contract-in-range "Spin" a 0 M)
  {:M M :a a})
(defn schwarzschild-horizon [M] (contract-physical-black-hole M 0) (* 2 M))
(defn schwarzschild-is-outside-horizon? [M r] (> r (schwarzschild-horizon M)))
(defn schwarzschild-metric [M r]
  (assert (schwarzschild-is-outside-horizon? M r))
  (contract-in-range "Radius" r 1e-9 100000000)
  (def f (- 1 (/ (* 2 M) r)))
  (metric-tensor (- f) (/ 1 f) (* r r) (* r r (math/sin 1) (math/sin 1))))
(defn kerr-outer-horizon [M a] (contract-physical-black-hole M a) (+ M (math/sqrt (* (- M a) (+ M a)))))
(defn kerr-inner-horizon [M a] (contract-physical-black-hole M a) (- M (math/sqrt (* (- M a) (+ M a)))))
(defn kerr-is-outside-horizon? [M a r] (> r (kerr-outer-horizon M a)))
(defn kerr-metric [M a r]
  (assert (kerr-is-outside-horizon? M a r))
  (contract-in-range "Radius" r 1e-9 100000000)
  # Boyer-Lindquist metric at the supplied theta=1 rad; retain t-phi cross term.
  (def sn (math/sin 1)) (def cs (math/cos 1))
  (def sigma (+ (* r r) (* a a cs cs)))
  (def delta (+ (* r r) (* a a) (- (* 2 M r))))
  (def gtt (- (- 1 (/ (* 2 M r) sigma))))
  (def gtp (/ (- (* 2 M a r sn sn)) sigma))
  (def gpp (* sn sn (+ (* r r) (* a a) (/ (* 2 M r a a sn sn) sigma))))
  (metric-tensor gtt (/ sigma delta) sigma gpp gtp))
(defn surface-gravity [metric M &opt a]
  (default a 0)
  (contract-physical-black-hole M a)
  (/ (- (kerr-outer-horizon M a) M) (* 2 M (kerr-outer-horizon M a))))
(defn horizon-area [M &opt a] (default a 0) (* 8 math/pi M (kerr-outer-horizon M a)))
(defn bekenstein-hawking-entropy [M &opt a] (default a 0) (/ (horizon-area M a) 4))
(defn hawking-temperature [M &opt a] (default a 0) (/ (surface-gravity nil M a) (* 2 math/pi)))
(defn angular-velocity [M a] (/ a (* 2 M (kerr-outer-horizon M a))))
(defn first-law-check [M dM &opt a dJ]
  (default a 0) (default dJ 0)
  (contract-physical-black-hole M a)
  (assert (< a M) "Extremal differential is outside this first-law contract")
  (def rp (kerr-outer-horizon M a))
  (def delta (- rp M))
  (def da (/ (- dJ (* a dM)) M))
  (def dr (+ dM (/ (- (* M dM) (* a da)) delta)))
  (def dS (* 2 math/pi (+ (* rp dM) (* M dr))))
  (def kappa (surface-gravity nil M a))
  (def omega (angular-velocity M a))
  (def rhs (+ (* (/ kappa (* 2 math/pi)) dS) (* omega dJ)))
  {:lhs dM :rhs rhs :difference (- dM rhs) :satisfied (< (math/abs (- dM rhs)) (* 1e-10 (max 1 (math/abs dM))))
   :kappa kappa :dS dS :Omega omega})
(defn contract-outside-horizon [M a r] (assert (kerr-is-outside-horizon? M a r)) r)
(defn verified-surface-gravity [M &opt a] (default a 0) (contract-non-negative "Surface gravity" (surface-gravity nil M a)))
(defn verified-entropy [M &opt a] (default a 0) (contract-positive "Entropy" (bekenstein-hawking-entropy M a)))
(defn verified-temperature [M &opt a] (default a 0) (contract-non-negative "Temperature" (hawking-temperature M a)))
(defn verified-metric [M a r] (contract-outside-horizon M a r) (if (= a 0) (schwarzschild-metric M r) (kerr-metric M a r)))
(defn emit-coq-record [name fields]
  (string "Record " name " := {\n" (string/join (map (fn [[field type]] (string "  " field " : " type)) fields) ";\n") "\n}."))
(defn emit-coq-definition [name type value] (string "Definition " name " : " type " := " value "."))
(defn emit-coq-theorem [name statement] (string "Theorem " name " : " statement "."))
(defn export-metric-to-coq [m]
  (string "Require Import Reals Lra Field.\nOpen Scope R_scope.\n"
    (emit-coq-record "MetricTensor" [["g_tt" "R"] ["g_rr" "R"] ["g_thth" "R"] ["g_phph" "R"] ["g_tph" "R"]]) "\n"
    (emit-coq-definition "example_metric" "MetricTensor"
      (string "{| g_tt := " (string/format "%.17f" (m :g_tt))
        "; g_rr := " (string/format "%.17f" (m :g_rr))
        "; g_thth := " (string/format "%.17f" (m :g_thth))
        "; g_phph := " (string/format "%.17f" (m :g_phph))
        "; g_tph := " (string/format "%.17f" (m :g_tph)) " |}")) "\n"))
(defn export-invariant-to-coq []
  (string "Definition block_det (m:MetricTensor) := g_tt m * g_phph m - g_tph m * g_tph m.\n"
    "Theorem lorentzian_block_determinant : forall m, block_det m < 0 -> g_rr m > 0 -> g_thth m > 0 -> block_det m * g_rr m * g_thth m < 0.\nProof. intros m Hd Hr Ht. replace 0 with (0 * g_thth m) by ring. apply Rmult_lt_compat_r; [exact Ht|]. replace 0 with (0 * g_rr m) by ring. apply Rmult_lt_compat_r; assumption. Qed.\n"))
(defn export-schwarzschild-to-coq []
  "Definition entropy (M:R) := 4 * PI * M * M.\nTheorem schwarzschild_entropy_formula : forall M:R, M > 0 -> entropy M = 4 * PI * M * M.\nProof. intros; reflexivity. Qed.\n")
(defn export-first-law-to-coq []
  "Theorem first_law_schwarzschild : forall M dM:R, M>0 -> dM = (1/(4*M)/(2*PI))*(8*PI*M*dM).\nProof. intros M dM H. field. split; [lra|pose proof PI_RGT_0; lra]. Qed.\n")
# Core FFI, explicit library path; no fabricated external ABI.
(var fortran-ffi nil)
(defn use-fortran [path] (set fortran-ffi (ffi/native path)))
(defn fortran-available? [] (not (nil? fortran-ffi)))
(defn cross-check-entropy [M &opt a]
  (default a 0) (contract-physical-black-hole M a)
  (assert (fortran-available?) "Load the independently compiled bh_numerics derivative")
  (def f (assert (ffi/lookup fortran-ffi "bh_entropy")))
  (def expected (bekenstein-hawking-entropy M a))
  (def native (ffi/call f (ffi/signature :default :double :double :double) M a))
  (def difference (math/abs (- expected native)))
  {:janet expected :fortran native :difference difference :agrees (< difference (* 1e-12 (max 1 (math/abs expected))))})
(defn black-hole [M &opt a]
  (default a 0) (contract-physical-black-hole M a)
  {:M M :a a :type (if (= a 0) :schwarzschild :kerr)
   :r_horizon (kerr-outer-horizon M a) :kappa (surface-gravity nil M a)
   :S (bekenstein-hawking-entropy M a) :T (hawking-temperature M a)
   :Omega (angular-velocity M a)
   :metric (fn [r] (verified-metric M a r))
   :first-law-check (fn [dM &opt dJ] (default dJ 0) (first-law-check M dM a dJ))})
(defn example-schwarzschild [] (def b (black-hole 1)) (pp b) (pp ((b :first-law-check) 0.01)) (pp (cross-check-entropy 1)))
(defn example-kerr [] (def b (black-hole 1 0.5)) (pp b) (pp ((b :first-law-check) 0.01 0.001)) (pp (cross-check-entropy 1 0.5)))
(defn example-coq-export []
  (string (export-metric-to-coq (schwarzschild-metric 1 5)) (export-invariant-to-coq)
          (export-schwarzschild-to-coq) (export-first-law-to-coq)))
