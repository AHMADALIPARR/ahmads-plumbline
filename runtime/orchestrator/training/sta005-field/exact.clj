;; SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
(ns sta005.exact
  (:require [clojure.string :as str]
            [sicmutils.env :as e]
            [sicmutils.value :as v]))
(load-file "runtime/vortex/resonance.clj")
(def cap 65536)
(defn exact-rat? [v] (or (integer? v) (ratio? v)))
(defn field [a b]
  (when-not (and (exact-rat? a) (exact-rat? b))
    (throw (ex-info "inexact coefficient" {})))
  {:phi-coef a :const b})
(def one (field 0N 1N))
(def phi (field 1N 0N))
(defn add [{a :phi-coef b :const} {c :phi-coef d :const}]
  (field (+' a c) (+' b d)))
(defn mul [{a :phi-coef b :const} {c :phi-coef d :const}]
  (let [ac (*' a c)]
    (field (+' ac (*' a d) (*' b c)) (+' ac (*' b d)))))
(defn shadow [{a :phi-coef b :const}]
  (field (-' a) (+' a b)))
(defn norm [{a :phi-coef b :const}]
  (+' (*' b b) (*' a b) (-' (*' a a))))
(defn scale [q {a :phi-coef b :const}]
  (field (*' q a) (*' q b)))
(defn inv [z]
  (let [n (norm z)]
    (when (zero? n) (throw (ex-info "zero has no inverse" {})))
    (scale (/ 1N n) (shadow z))))
(defn fib-pair [n]
  (when-not (and (integer? n) (<= 0 n cap))
    (throw (ex-info "materialized exponent outside qualification bound" {})))
  (let [bn (biginteger n)]
    (loop [i (dec (.bitLength bn)) a 0N b 1N]
      (if (neg? i) [a b]
        (let [c (*' a (-' (*' 2N b) a))
              d (+' (*' a a) (*' b b))]
          (if (.testBit bn i)
            (recur (dec i) d (+' c d))
            (recur (dec i) c d)))))))
(defn phi-power [n]
  (when-not (and (integer? n) (<= (- cap) n cap))
    (throw (ex-info "materialized exponent outside qualification bound" {})))
  (let [[a b] (fib-pair (if (neg? n) (-' n) n))
        positive (field a (-' b a))]
    (if (neg? n) (scale (if (odd? n) -1N 1N) (shadow positive)) positive)))
;; Historical source has decimal literals; rational conversion is explicitly
;; decimal interpretation of those supplied tenths, not exact binary doubles.
(defn original-rational-biases []
  (into {} (for [[k bs] sovereign.resonance/BIASES]
             [k (mapv (fn [v] (let [q (rationalize (bigdec v))]
                                (when-not (integer? (*' 10N q))
                                  (throw (ex-info "bias not a decimal tenth" {}))) q)) bs)])))
(defn ratio-str [x] (if (ratio? x) (str (numerator x) "/" (denominator x)) (str x "/1")))
(defn fields [{a :phi-coef b :const}] [(ratio-str a) (ratio-str b)])
(defn parse-rat [s]
  (when-not (re-matches #"-?(0|[1-9][0-9]*)/[1-9][0-9]*" s)
    (throw (ex-info "invalid rational" {:value s})))
  (let [[a b] (str/split s #"/")]
    (/ (bigint a) (bigint b))))
(defn parse-n [s]
  (when-not (re-matches #"-?(0|[1-9][0-9]*)" s)
    (throw (ex-info "invalid exponent" {:value s})))
  (bigint s))
(defn tsv [xs] (str/join "\t" xs))
(defn expect [p] (when-not p (throw (ex-info "exact assertion failed" {}))))
(defn vec-field [m] (apply field m))
(defn from-original [z] (field (:phi-coef z) (:const z)))
(defn trs-records []
  (let [by-symbol (sort-by (comp name key) (original-rational-biases))
        values (mapv (fn [[k b]] [k (from-original (sovereign.resonance/symbol-sum-exact b))]) by-symbol)
        trs (reduce add (field 0N 0N) (map second values))]
    (expect (= trs (field 872/5 534/5)))
    (expect (= (norm trs) -1916/5))
    (concat (map (fn [[k v]] (tsv (concat ["BIAS" (name k)] (fields v)))) values)
            [(tsv (concat ["TRS"] (fields trs) [(ratio-str (norm trs))]))])))
;; Coefficient functions over rational x; phi stays a constant algebraic
;; number. SICMUtils D is applied to each scalar coefficient independently.
(defn poly-fn [cs]
  (fn [x] (reduce (fn [acc c] (e/+ c (e/* x acc))) 0 (reverse cs))))
(defn polynomial-derivative [as bs x]
  (let [da (e/D (poly-fn as)) db (e/D (poly-fn bs))
        sym (e/literal-number 'x)
        want-a (poly-fn (mapv (fn [i a] (*' i a)) (range 1 (count as)) (rest as)))
        want-b (poly-fn (mapv (fn [i b] (*' i b)) (range 1 (count bs)) (rest bs)))]
    ;; Verify actual SICMUtils symbolic expressions, not just numeric points.
    (expect (= 0 (v/freeze (e/simplify (e/- (da sym) (want-a sym))))))
    (expect (= 0 (v/freeze (e/simplify (e/- (db sym) (want-b sym))))))
    (field (da x) (db x))))
(defn case-row [line]
  (let [[op & xs] (str/split line #"\t")]
    (case op
      "PAIR" (do (expect (= (count xs) 4))
                 (let [[a b c d] (map parse-rat xs) z (field a b) w (field c d)
                       p (mul z w) nz (norm z) nw (norm w)]
                   (expect (= z (shadow (shadow z))))
                   (expect (= nz (norm (shadow z))))
                   (expect (= (mul z (shadow z)) (field 0N nz)))
                   (expect (= (norm p) (*' nz nw)))
                   (expect (= (shadow p) (mul (shadow z) (shadow w))))
                   (expect (= (mul z (add w one)) (add p z)))
                   (when-not (zero? nz) (expect (= one (mul z (inv z)))))
                   (tsv (concat [op] xs (fields (add z w)) (fields p)
                                (fields (shadow z)) [(ratio-str nz) (ratio-str (norm p))]
                                (if (zero? nz) ["UNDEFINED" "UNDEFINED"] (fields (inv z)))))))
      "POWER" (do (expect (= (count xs) 1))
                  (let [n (parse-n (first xs)) p (phi-power n)]
                    (expect (= (norm p) (if (odd? n) -1N 1N)))
                    (expect (= one (mul p (phi-power (-' n)))))
                    (when (and (pos? n) (<= n 64))
                      (expect (= p (from-original (sovereign.resonance/phi-power-exact n)))))
                    (tsv (concat [op] xs (fields p) [(ratio-str (norm p))]))))
      "DIFF" (do (expect (= (count xs) 7))
                 (let [v (mapv parse-rat xs) p (polynomial-derivative (subvec v 0 3) (subvec v 3 6) (v 6))]
                   (tsv (concat [op] xs (fields p)))))
      (throw (ex-info "unknown opcode" {:op op})))))
(defn rejection [f]
  (try (f) false (catch Exception _ true)))
(defn original-controls []
  (let [v (sovereign.resonance/trs-exact)]
    (println "ORIGINAL_TRS_COEFFICIENT_TYPES" (class (:phi-coef v)) (class (:const v)))
    (println "ORIGINAL_FIB_92_REJECTED" (rejection #(sovereign.resonance/fib 92)))
    (println "ORIGINAL_PHI_ZERO_REJECTED" (rejection #(sovereign.resonance/phi-power-exact 0)))
    (println "ORIGINAL_SHADOW_NUMERIC" (class (sovereign.resonance/galois-conjugate v)))
    (sovereign.resonance/report)))
(defn negative-controls []
  (doseq [f [#(field 0.5 0) #(parse-rat "1/0") #(parse-rat "2/-3")
             #(inv (field 0 0)) #(phi-power (inc cap)) #(phi-power 1/2)]]
    (expect (rejection f)))
  (println "NEGATIVE_CONTROLS=6/6"))
(defn iterative-power [n]
  (loop [i 0 a 0N b 1N]
    (if (= i n) (field a (-' b a)) (recur (inc i) b (+' a b)))))
(defn benchmark []
  (doseq [n [32 128 512 4096 16384 65536] mode ["fast" "linear"]]
    (let [f (if (= mode "fast") phi-power iterative-power)]
      (f n)
      (doseq [trial (range 1 6)]
        (let [k (- n (dec trial)) start (System/nanoTime) z (f k) stop (System/nanoTime)
              reference ((if (= mode "fast") iterative-power phi-power) k)]
          (expect (= z reference))
          (println (tsv [n mode trial (- stop start) (.bitLength (biginteger (:phi-coef z)))])))))))

(defn transfer []
  (let [z (field 7/11 -5/13) w (field 9/17 4/19) g (phi-power 1)
        checks [["INVOLUTION" (= z (shadow (shadow z)))]
                ["NORM_INVARIANT" (= (norm z) (norm (shadow z)))]
                ["NORM_MULT" (= (norm (mul z w)) (*' (norm z) (norm w)))]
                ["NORM_RATIONAL" (= (mul z (shadow z)) (field 0 (norm z)))]
                ["GEN_NEGATION" (= (shadow g) (scale -1 g))]
                ["GEN_SQUARE_TWO" (= (mul g g) (field 0 2))]
                ["GEN_INVERSE_HALF" (= (mul g (scale 1/2 g)) one)]
                ["ZERO_POWER" (= one (phi-power 0))]]]
    (doseq [[name result] checks] (println (tsv [name (if result "TRUE" "FALSE")])))))

(defn main [mode & args]

  (case mode
    "records" (with-open [r (clojure.java.io/reader (first args))]
                (doseq [row (trs-records)] (println row))
                (doseq [line (line-seq r)] (println (case-row line))))
    "original" (original-controls)
    "negative" (negative-controls)
    "bench" (benchmark)
    "transfer" (transfer)
    (throw (ex-info "invalid mode" {}))))
(apply main *command-line-args*)
