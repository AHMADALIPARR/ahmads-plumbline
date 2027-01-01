(require '[clojure.string :as str])
(let [records (str/split-lines (slurp "corpus.tsv"))]
  (doseq [[i row] (map-indexed vector records)]
    (let [[bits seed expected] (str/split row #"\t")]
      (doseq [mode ["direct" "reduce"]]
        (let [actual (binding [*in* (java.io.BufferedReader. (java.io.StringReader. (str bits "\n" seed "\n")))
                               *command-line-args* [mode]]
                       (with-out-str (load-file "temporal.clj")))]
          (assert (= expected (str/trim actual)) (str "CLOJURE_MISMATCH " i " " mode))))))
  (println (str "CLOJURE_CASES=" (count records) " DIRECT_REDUCED=" (* 2 (count records)) "/" (* 2 (count records)))))
