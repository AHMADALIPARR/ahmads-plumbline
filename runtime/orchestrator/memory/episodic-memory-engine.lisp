;;;; episodic-memory-engine.lisp
;;;; Neuro-symbolic EpisodicMemoryEngine for 1D Elementary Cellular Automata.
;;;; ANSI Common Lisp, zero external dependencies, zero floating-point math.

(defpackage #:episodic-memory-engine
  (:use #:cl)
  (:export #:episode
           #:memory-engine
           #:recall-result
           #:step-prediction
           #:make-empty-engine
           #:ca-step
           #:ca-trace
           #:ingest-episode
           #:ingest-trace
           #:induce-rule
           #:rule-conflicts
           #:hebbian-weights
           #:neighborhood-confidence
           #:query-resonance-sq
           #:recall-top-k
           #:predict-state
           #:verify-against-rule
           #:render-state
           #:run-demo))

(in-package #:episodic-memory-engine)

(defstruct episode
  (id 0 :type integer)
  (tick 0 :type integer)
  (input nil :type list)
  (next nil :type list)
  (bipolar nil :type list)
  (bound nil :type list))

(defstruct memory-engine
  (width 1 :type integer)
  (next-id 0 :type integer)
  (episodes nil :type list)
  (supports (loop repeat 8 collect (cons 0 0)) :type list)
  (superpos nil :type list))

(defstruct recall-result
  (episode nil)
  (hamming-sim 0 :type integer)
  (dot-product 0 :type integer)
  (resonance-sq 0 :type rational))

(defstruct step-prediction
  (bits nil :type list)
  (provenance nil :type list))

(defun make-empty-engine (width)
  "Create a fresh EpisodicMemoryEngine for a toroidal CA ring of WIDTH cells."
  (let ((w (max 1 width)))
    (make-memory-engine
     :width w
     :next-id 0
     :episodes nil
     :supports (loop repeat 8 collect (cons 0 0))
     :superpos (loop repeat w collect 0))))

(defun to-bipolar (state)
  "Map binary {0,1} list to bipolar {-1,+1} list."
  (mapcar (lambda (b) (if (zerop b) -1 1)) state))

(defun shift-right-1 (lst)
  "Toroidal shift right by 1 position."
  (if (null lst)
      nil
      (cons (car (last lst)) (butlast lst))))

(defun bind-vec (a b)
  "HD elementwise binding on bipolar vectors."
  (mapcar #'* a b))

(defun dot-vec (a b)
  "Exact integer dot product."
  (reduce #'+ (mapcar #'* a b) :initial-value 0))

(defun neighborhoods (state)
  "Extract radius-1 toroidal neighborhood index in [0..7] for each cell."
  (let ((n (length state)))
    (if (zerop n)
        nil
        (let ((vec (coerce state 'vector)))
          (loop for i below n
                for l = (aref vec (mod (1- i) n))
                for c = (aref vec i)
                for r = (aref vec (mod (1+ i) n))
                collect (+ (* 4 l) (* 2 c) r))))))

(defun ca-step (rule state)
  "Deterministic 1-step Elementary Cellular Automaton transition."
  (mapcar (lambda (k) (logand (ash rule (- k)) 1))
          (neighborhoods state)))

(defun ca-trace (rule ticks s0)
  "Generate T transitions as (tick input-state next-state) triples."
  (loop with cur = s0
        for tick below ticks
        for nxt = (ca-step rule cur)
        collect (list tick cur nxt)
        do (setf cur nxt)))

(defun bump-support (supports k bit)
  "Immutably increment support count (zero . one) for neighborhood K."
  (loop for i from 0
        for cell in supports
        collect (if (= i k)
                    (if (zerop bit)
                        (cons (1+ (car cell)) (cdr cell))
                        (cons (car cell) (1+ (cdr cell))))
                    cell)))

(defun ingest-episode (engine tick inp nxt)
  "Ingest one observed CA transition into symbolic and HD superposition memory."
  (let* ((w (memory-engine-width engine))
         (eid (memory-engine-next-id engine))
         (bip-in (to-bipolar inp))
         (bip-nx (to-bipolar nxt))
         (bound (bind-vec bip-in (shift-right-1 bip-nx)))
         (ep (make-episode :id eid
                           :tick tick
                           :input inp
                           :next nxt
                           :bipolar bip-in
                           :bound bound))
         (sups (memory-engine-supports engine)))
    (loop for k in (neighborhoods inp)
          for b in nxt
          do (setf sups (bump-support sups k b)))
    (make-memory-engine
     :width w
     :next-id (1+ eid)
     :episodes (cons ep (memory-engine-episodes engine))
     :supports sups
     :superpos (mapcar #'+ (memory-engine-superpos engine)
                       (subseq bound 0 (min w (length bound)))))))

(defun ingest-trace (engine trace)
  "Ingest a list of (tick input next) transition triples."
  (reduce (lambda (e triple)
            (ingest-episode e (first triple) (second triple) (third triple)))
          trace
          :initial-value engine))

(defun hebbian-weights (engine)
  "Exact integer Hebbian weights w[k] = count(1) - count(0)."
  (mapcar (lambda (s) (- (cdr s) (car s)))
          (memory-engine-supports engine)))

(defun neighborhood-confidence (engine k)
  "Exact rational confidence |count(1) - count(0)| / (count(0) + count(1))."
  (if (or (< k 0) (> k 7))
      0
      (let* ((cell (nth k (memory-engine-supports engine)))
             (z (car cell))
             (o (cdr cell))
             (total (+ z o)))
        (if (zerop total)
            0
            (/ (abs (- o z)) total)))))

(defun rule-conflicts (engine)
  "Return neighborhood indices with contradictory observations (both 0 and 1)."
  (loop for k from 0
        for cell in (memory-engine-supports engine)
        when (and (> (car cell) 0) (> (cdr cell) 0))
          collect k))

(defun induce-rule (engine)
  "Induce exact rule integer in [0..255] iff all 8 neighborhoods are observed
with zero conflicts; otherwise return NIL."
  (let ((sups (memory-engine-supports engine)))
    (if (some (lambda (c)
                (or (and (zerop (car c)) (zerop (cdr c)))
                    (and (> (car c) 0) (> (cdr c) 0))))
              sups)
        nil
        (loop for k from 0
              for cell in sups
              sum (if (> (cdr cell) 0) (ash 1 k) 0)))))

(defun query-resonance-sq (a b)
  "Exact rational squared-cosine resonance proxy: dot(a,b)^2 / (||a||^2 * ||b||^2)."
  (let ((d (dot-vec a b))
        (na (dot-vec a a))
        (nb (dot-vec b b)))
    (if (or (zerop na) (zerop nb))
        0
        (/ (* d d) (* na nb)))))

(defun recall-top-k (engine k query)
  "Retrieve top-K closest episodes ranked by exact Hamming similarity,
breaking ties by recency (higher episode id first)."
  (let* ((q-bip (to-bipolar query))
         (scored (mapcar
                  (lambda (ep)
                    (let ((hsim (loop for a in query
                                      for b in (episode-input ep)
                                      count (= a b)))
                          (dp (dot-vec q-bip (episode-bipolar ep)))
                          (res (query-resonance-sq q-bip (episode-bipolar ep))))
                      (make-recall-result :episode ep
                                          :hamming-sim hsim
                                          :dot-product dp
                                          :resonance-sq res)))
                  (memory-engine-episodes engine)))
         (sorted (sort scored
                       (lambda (r1 r2)
                         (cond
                           ((/= (recall-result-hamming-sim r1)
                                (recall-result-hamming-sim r2))
                            (> (recall-result-hamming-sim r1)
                               (recall-result-hamming-sim r2)))
                           (t (> (episode-id (recall-result-episode r1))
                                 (episode-id (recall-result-episode r2)))))))))
    (subseq sorted 0 (min (max 0 k) (length sorted)))))

(defun predict-state (engine query)
  "Neuro-symbolic arbitration gate predicting next CA state and per-cell provenance:
:SYMBOLIC-EXACT, :EPISODE-REPLAY, :NEURO-HEBBIAN, or :PRIOR-ZERO."
  (let* ((exact-ep (find query (memory-engine-episodes engine)
                         :key #'episode-input
                         :test #'equal))
         (sups (memory-engine-supports engine))
         (bits nil)
         (provs nil))
    (loop for i from 0
          for k in (neighborhoods query)
          for cell = (nth k sups)
          for z = (car cell)
          for o = (cdr cell)
          for w = (- o z)
          do (cond
               ((and (> z 0) (zerop o))
                (push 0 bits) (push :symbolic-exact provs))
               ((and (> o 0) (zerop z))
                (push 1 bits) (push :symbolic-exact provs))
               (exact-ep
                (push (nth i (episode-next exact-ep)) bits)
                (push :episode-replay provs))
               ((> w 0)
                (push 1 bits) (push :neuro-hebbian provs))
               ((< w 0)
                (push 0 bits) (push :neuro-hebbian provs))
               (t
                (push 0 bits) (push :prior-zero provs))))
    (make-step-prediction :bits (nreverse bits)
                          :provenance (nreverse provs))))

(defun verify-against-rule (rule query prediction)
  "Return (values matches total) comparing PREDICTION against ground-truth RULE."
  (let* ((truth (ca-step rule query))
         (matches (loop for p in (step-prediction-bits prediction)
                        for g in truth
                        count (= p g))))
    (values matches (length truth))))

(defun render-state (state)
  "Render binary CA state using '.' and '#'."
  (coerce (mapcar (lambda (b) (if (zerop b) #\. #\#)) state) 'string))

(defun run-demo ()
  "Deterministic Rule 110 episodic memory demo on a width-16 ring."
  (let* ((width 16)
         (rule 110)
         (ticks 12)
         (seed (loop for i below width collect (if (= i 15) 1 0)))
         (trace (ca-trace rule ticks seed))
         (engine (ingest-trace (make-empty-engine width) trace))
         (last-next (third (car (last trace))))
         (query (ca-step rule last-next))
         (top3 (recall-top-k engine 3 query))
         (pred (predict-state engine query)))
    (multiple-value-bind (ok tot) (verify-against-rule rule query pred)
      (format t "CA Rule Ground Truth : ~D~%" rule)
      (format t "Episodes Ingested    : ~D~%" (length (memory-engine-episodes engine)))
      (format t "Induced Rule         : ~S~%" (induce-rule engine))
      (format t "Rule Conflicts       : ~S~%" (rule-conflicts engine))
      (format t "Hebbian Weights[0..7]: ~S~%" (hebbian-weights engine))
      (format t "HD Superposition     : ~S~%" (memory-engine-superpos engine))
      (format t "Query State          : ~A~%" (render-state query))
      (format t "Predicted Next       : ~A~%" (render-state (step-prediction-bits pred)))
      (format t "Ground Truth Next    : ~A~%" (render-state (ca-step rule query)))
      (format t "Verification Matches : ~D/~D~%" ok tot)
      (format t "Top-3 Episodic Recalls:~%")
      (dolist (r top3)
        (let ((ep (recall-result-episode r)))
          (format t "  ep#~D hSim=~D dot=~D resSq=~S in=~A~%"
                  (episode-id ep)
                  (recall-result-hamming-sim r)
                  (recall-result-dot-product r)
                  (recall-result-resonance-sq r)
                  (render-state (episode-input ep))))))))
