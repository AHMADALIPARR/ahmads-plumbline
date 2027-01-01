;; Independent Clojure/JVM replay candidate; run with clojure temporal.clj [reduce].
(import '[java.math BigInteger])
(def n 1021)
(def one BigInteger/ONE)
(def m (.subtract (.shiftLeft one 170) one))
(def mask (.subtract (.shiftLeft one n) one))
(defn rot [^BigInteger s k]
  (if (zero? k) s
    (.or (.and (.shiftLeft s (int k)) mask) (.shiftRight s (int (- n k))))))
(let [raw (BigInteger. (read-line) 2)
      seed (BigInteger. (apply str (reverse (read-line))) 2)
      e (if (and (= "reduce" (first *command-line-args*)) (pos? (.signum raw)))
          (.add (.mod (.subtract raw one) m) one) raw)
      result (loop [i 0 k 1 s seed]
               (if (= i (.bitLength e)) s
                 (recur (inc i) (mod (* 2 k) n)
                   (if (.testBit e i) (.xor (rot s k) (rot s (- n k))) s))))]
  (println (apply str (map #(if (.testBit result %) \1 \0) (range n)))))
