.PHONY: check-omega-native
check-omega-native:
	sh compiler/pueir/stages/verify-native.sh

.PHONY: check-omega-go
check-omega-go:
	cd compiler/pueir/kernel/go && GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off $(or $(OMEGA_GO),go) test -count=1 ./...
	cd compiler/pueir/kernel/go && GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off $(or $(OMEGA_GO),go) vet ./...

.PHONY: check-contracts check-pueir check-dex check-dex-coverage verify release-check
check-contracts:
	sh verify/contracts/check.sh
check-pueir:
	sh compiler/pueir/native/replay.sh all
check-dex:
	sh array/dex/validation/check.sh
check-dex-coverage:
	sh array/dex/validation/coverage/check.sh
verify: check-omega-native check-omega-go check-contracts check-dex-coverage
	sh verify/refinement/pueir/verify.sh liquid
	bash verify/omega/verify.sh
	(cd compiler/pueir/stages && bash verify.sh)
	(cd runtime/panic && sh verify-liquid.sh)
release-check: test verify
	@test -f verify/authority/check.sh || { echo "BLOCKED: persistent authority lane not integrated"; exit 1; }
	sh verify/authority/check.sh

.PHONY: check-dex-native
check-dex-native:
	@test -n "$(DEX_VALIDATION_OUT)" || { echo "BLOCKED: set DEX_VALIDATION_OUT and the pinned Dex toolchain inputs"; exit 1; }
	sh array/dex/validation/check-fresh.sh "$(DEX_VALIDATION_OUT)"

# Native and independent replay are distinct qualification obligations.
verify: check-dex check-dex-native

.PHONY: check-closure
check-closure:
	sh compiler/pueir/closure/build.sh
verify: check-closure

# Imported N-array Omega specification: independent Lean qualification.
.PHONY: check-orchestrator-lean
check-orchestrator-lean:
	sh verify/orchestrator/check.sh

# Shadow circuit: exact algebra and independent numerical reference.
.PHONY: check-orchestrator-shadow
check-orchestrator-shadow:
	sh runtime/orchestrator/shadow/check.sh
# Revised constructive contracts; does not grant the original G7 seal.
.PHONY: check-orchestrator-revised-lean
check-orchestrator-revised-lean:
	sh verify/orchestrator/check-revised.sh

.PHONY: check-somatic-lean
check-somatic-lean:
	sh verify/orchestrator/somatic/check.sh

.PHONY: check-entropy-original check-entropy-revised
check-entropy-original:
	sh verify/entropy-controller/check-original.sh
check-entropy-revised:
	sh verify/entropy-controller/check-revised.sh

.PHONY: check-scala-header check-openqasm3 check-shadow-orchestrator
check-scala-header:
	sh compiler/scala/check.sh
check-openqasm3:
	@test -n "$(QASM_OUT)" || { echo "set QASM_OUT to a new directory"; exit 1; }
	sh quantum/qasm/check-compile.sh "$(QASM_OUT)"
check-shadow-orchestrator:
	@test -n "$(SHADOW_OUT)" || { echo "set SHADOW_OUT to a new directory"; exit 1; }
	sh runtime/orchestrator/shadow/check-orchestrator.sh "$(SHADOW_OUT)"

.PHONY: check-training-t4b-persist
check-training-t4b-persist:
	@test -n "$(T4B_T1_SHARD)" && test -n "$(T4B_CONTINUATION)" && test -n "$(T4B_OUT)" || { echo "set T4B_T1_SHARD, T4B_CONTINUATION and fresh T4B_OUT"; exit 1; }
	sh runtime/orchestrator/training/t4b/learning/persist-admitted.sh "$(T4B_T1_SHARD)/learned.core" "$(T4B_CONTINUATION)" "$(T4B_OUT)"

.PHONY: check-training-t4b-expanded
check-training-t4b-expanded:
	@test -n "$(T4B_T1_SHARD)" && test -n "$(T4B_T3_SHARD)" && test -n "$(T4B_OUT)" || { echo "set T4B_T1_SHARD, T4B_T3_SHARD and fresh T4B_OUT"; exit 1; }
	sh runtime/orchestrator/training/t4b/learning/expanded-check.sh "$(T4B_T3_SHARD)/qualified.tsv" "$(T4B_T1_SHARD)/learned.core" "$(T4B_OUT)"

.PHONY: check-training-t4b
check-training-t4b:
	@test -n "$(T4B_T1_SHARD)" && test -n "$(T4B_T3_SHARD)" && test -n "$(T4B_OUT)" || { echo "set T4B_T1_SHARD, T4B_T3_SHARD and fresh T4B_OUT"; exit 1; }
	sh runtime/orchestrator/training/t4b/check.sh "$(T4B_T1_SHARD)" "$(T4B_T3_SHARD)" "$(T4B_OUT)"

.PHONY: check-training-admission
check-training-admission:
	@test -n "$(TRAINING_OUT)" || { echo "set TRAINING_OUT to a fresh local output directory"; exit 1; }
	sh runtime/orchestrator/training/check.sh "$(TRAINING_OUT)" $(if $(TRAINING_PLAN),"$(TRAINING_PLAN)")

.PHONY: check-training-t1
check-training-t1:
	@test -n "$(T1_OUT)" || { echo "set T1_OUT to a fresh local output directory"; exit 1; }
	sh runtime/orchestrator/training/t1/check.sh "$(T1_OUT)"

.PHONY: check-training-t2
check-training-t2:
	@test -n "$(T2_T1_SHARD)" && test -n "$(T2_OUT)" || { echo "set T2_T1_SHARD and fresh T2_OUT"; exit 1; }
	sh runtime/orchestrator/training/t2/check.sh "$(T2_T1_SHARD)" "$(T2_OUT)"

.PHONY: check-training-t3
check-training-t3:
	@test -n "$(T3_T1_SHARD)" && test -n "$(T3_T2_SHARD)" && test -n "$(T3_OUT)" || { echo "set T3_T1_SHARD, T3_T2_SHARD and fresh T3_OUT"; exit 1; }
	sh runtime/orchestrator/training/t3/check.sh "$(T3_T1_SHARD)" "$(T3_T2_SHARD)" "$(T3_OUT)"

.PHONY: check-training-t4a
check-training-t4a:
	@test -n "$(T4A_T3_SHARD)" && test -n "$(T4A_OUT)" || { echo "set T4A_T3_SHARD and fresh T4A_OUT"; exit 1; }
	sh runtime/orchestrator/training/t4a/check.sh "$(T4A_T3_SHARD)" "$(T4A_OUT)"

.PHONY: check-sta001
check-sta001:
	@test -n "$(STA_T1_CORE)" && test -n "$(STA_T4B_OBSERVED)" && test -n "$(STA_OUT)" || { echo "set STA_T1_CORE, STA_T4B_OBSERVED and fresh STA_OUT"; exit 1; }
	sh runtime/orchestrator/training/sta001/check.sh "$(STA_T1_CORE)" "$(STA_T4B_OBSERVED)" "$(STA_OUT)"

.PHONY: check-sta002
check-sta002:
	@test -n "$(STA_T1_CORE)" && test -n "$(STA001_LEARNING)" && test -n "$(STA002_OUT)" || { echo "set STA_T1_CORE, STA001_LEARNING and fresh STA002_OUT"; exit 1; }
	sh runtime/orchestrator/training/sta002/check.sh "$(STA_T1_CORE)" "$(STA001_LEARNING)" "$(STA002_OUT)"

.PHONY: check-sta003
check-sta003:
	@test -n "$(STA_T1_CORE)" && test -n "$(STA002_PERSISTENCE)" && test -n "$(STA003_OUT)" || { echo "set STA_T1_CORE, STA002_PERSISTENCE and fresh STA003_OUT"; exit 1; }
	sh runtime/orchestrator/training/sta003/check.sh "$(STA_T1_CORE)" "$(STA002_PERSISTENCE)" "$(STA003_OUT)"

.PHONY: check-sta003-cross
check-sta003-cross:
	@test -n "$(STA003_CROSS_OUT)" || { echo "set STA003_CROSS_OUT to a new output directory"; exit 1; }
	sh runtime/orchestrator/training/sta003-cross/check.sh "$(STA003_CROSS_OUT)"

.PHONY: check-sta005-levy
check-sta005-levy:
	@test -n "$(STA_T1_CORE)" && test -n "$(STA002_PERSISTENCE)" && test -n "$(STA005_LEVY_OUT)" || { echo "set STA_T1_CORE, STA002_PERSISTENCE and fresh STA005_LEVY_OUT"; exit 1; }
	sh runtime/orchestrator/training/sta005-levy/check.sh "$(STA_T1_CORE)" "$(STA002_PERSISTENCE)" "$(STA005_LEVY_OUT)"
	sh runtime/orchestrator/training/sta005-levy/formal/revised/check.sh "$(STA005_LEVY_OUT)/revised-formal"

# Revised STA-005 formal gate; independent of archived upstream failure.
.PHONY: check-sta005-levy-formal
check-sta005-levy-formal:
	@test -n "$(STA005_FORMAL_OUT)" || { echo "set fresh STA005_FORMAL_OUT"; exit 1; }
	sh runtime/orchestrator/training/sta005-levy/formal/revised/check.sh "$(STA005_FORMAL_OUT)"

.PHONY: check-photon-sterilization
check-photon-sterilization:
	sh quantum/photon/curation/sterilization/replay.sh "$(PHOTON_OLD)" "$(PHOTON_FRESH)" "$(PHOTON_STERILE_OUT)"

# Connected bounded symbolic Life composition; fresh output directory required.
COMPOSITION_OUT ?= /tmp/plumbline-composition
.PHONY: check-sovereign-composition
check-sovereign-composition:
	sh runtime/orchestrator/training/morphogenesis/ternary-agent/composition/replay.sh "$(COMPOSITION_OUT)"

# Frozen symbolic learning baseline; additional runtimes are separate lanes.
LEARNING_OUT ?= /tmp/plumbline-learning
.PHONY: check-sovereign-learning
check-sovereign-learning:
	sh runtime/orchestrator/training/morphogenesis/ternary-agent/learning/blind/replay.sh "$(LEARNING_OUT)"

# Independent native arithmetic and numerical retry qualification.
SAE_OUT ?= /tmp/plumbline-sae
.PHONY: check-sovereign-fortran
check-sovereign-fortran:
	sh kernel/math/fortran/sovereign-algorithm/replay.sh "$(SAE_OUT)"

# Separate Janet reference ABI and supplied pure numerical array qualification.
JANET_OUT ?= /tmp/plumbline-janet
.PHONY: check-janet-bob
check-janet-bob:
	sh runtime/janet/bob-reference/replay.sh "$(JANET_OUT)"

JANET_REPAIRED_OUT ?= /tmp/plumbline-janet-repaired
.PHONY: check-janet-repaired
check-janet-repaired:
	sh runtime/janet/repaired/replay.sh "$(JANET_REPAIRED_OUT)"

# Exact recovered-source compiler repair and linked native replay.
CONNECTIVE_OUT ?= /tmp/plumbline-connective-compiler
.PHONY: check-connective-compiler
check-connective-compiler:
	sh research/learning-math-intake/derivative/connective-compiler/replay.sh "$(CONNECTIVE_OUT)"

# Resident retrieval is isolated from the frozen learning baseline.
RESIDENT_QA5_OUT ?= /tmp/plumbline-resident-qa5
.PHONY: check-resident-qa5
check-resident-qa5:
	sh runtime/orchestrator/training/morphogenesis/ternary-agent/learning/resident/replay.sh "$(LEARNING_OUT)" "$(RESIDENT_QA5_OUT)"

# Public, abstract proof binding; private GGUF and private proofs excluded.
.PHONY: check-mutmal-proof-binding
check-mutmal-proof-binding:
	sh verify/ternary-agent/proof-binding/replay.sh
