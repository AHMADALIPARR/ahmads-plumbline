# test_vm.janet - Tests for the Janet VM

(import ../src/marlborg_vm :as vm)

(defn test-push-pop []
  (def state @{:pc 0 :stack @[] :env @{} :chain nil :nonce 0 :program-hash nil :keypair nil})
  (def program [[:push 42] [:push 7] [:add] [:halt]])
  (vm/run state program 100)
  (assert (= (last (state :stack)) 49)
          (string "Expected 49, got " (last (state :stack))))
  (print "  push/pop/add: PASS"))

(defn test-jmp-if []
  (def state @{:pc 0 :stack @[] :env @{} :chain nil :nonce 0 :program-hash nil :keypair nil})
  (def program [[:push 1] [:jmp-if 3] [:push 99] [:push 42] [:halt]])
  (vm/run state program 100)
  (assert (= (last (state :stack)) 42)
          (string "Expected 42 (jumped), got " (last (state :stack))))
  (print "  jmp-if: PASS"))

(defn test-store-load []
  (def state @{:pc 0 :stack @[] :env @{} :chain nil :nonce 0 :program-hash nil :keypair nil})
  (def program [[:push 100] [:store :x] [:load :x] [:halt]])
  (vm/run state program 100)
  (assert (= (last (state :stack)) 100)
          (string "Expected 100, got " (last (state :stack))))
  (assert (= (get (state :env) :x) 100)
          "Expected :x = 100 in env")
  (print "  store/load: PASS"))

(defn test-compiler []
  (def bytecode (vm/compile-marlborg [:progn [:push 10] [:push 20] [:add] [:halt]]))
  (assert (> (length bytecode) 0) "Compiler must produce bytecode")
  (def state @{:pc 0 :stack @[] :env @{} :chain nil :nonce 0 :program-hash nil :keypair nil})
  (vm/run state bytecode 100)
  (assert (= (last (state :stack)) 30)
          (string "Expected 30, got " (last (state :stack))))
  (print "  compiler: PASS"))

(defn test-rewrite []
  (def ast [:progn [:push 42]])
  (def rewritten (vm/marlborg-rewrite ast :evolve-chain-proof))
  (assert (not= ast rewritten) "Rewrite must change AST")
  (assert (= (get rewritten 0) :progn) "Rewritten must still be :progn")
  (print "  rewrite: PASS"))

(defn main [&]
  (print "\n=== Janet VM Tests ===")
  (test-push-pop)
  (test-jmp-if)
  (test-store-load)
  (test-compiler)
  (test-rewrite)
  (print "\nAll Janet VM tests passed."))

(main)
