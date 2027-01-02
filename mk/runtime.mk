.PHONY: build test check-worlds check-panic save restore benchmark check-plumbline-001 check-plumbline-001-worlds
build:
	cabal build all --offline
test: build check-pueir check-omega-go check-panic check-knowledge check-inhibition check-fitness check-symbolic check-calculus
	cabal test native-circuits --offline
check-worlds:
	sh kernel/knowledge/world-restoration/check-worlds.sh all
check-panic: check-panic-cognitive
	sh runtime/panic/build.sh

COGNITIVE_PANIC_OUT ?= /tmp/plumbline-panic-cognitive
.PHONY: check-panic-cognitive
check-panic-cognitive:
	sh runtime/vortex/upstream-cognitive/replay.sh "$(COGNITIVE_PANIC_OUT)"
check-plumbline-001: check-knowledge
check-plumbline-001-worlds: check-worlds

# The native world gate writes authenticated checkpoints into a new output directory.
# Its restore leg verifies the image and executes fresh queries.
WORLD_OUT ?= build/world
save:
	@mkdir -p "$(dir $(WORLD_OUT))"
	sh kernel/world/check.sh "$(WORLD_OUT)"
restore:
	sh kernel/knowledge/world-restoration/check-worlds.sh all
benchmark:
	sh verify/contracts/world-reconstruction/check-poplog.sh

# Standalone imported C99 scheduler demo; not a formal release gate.
.PHONY: check-orchestrator
check-orchestrator:
	sh runtime/orchestrator/check.sh
# Qualified resonance experiment; original imported smoke gate stays independent.
.PHONY: check-orchestrator-resonance
check-orchestrator-resonance:
	sha256sum -c runtime/orchestrator/resonance/crypto/vendor.sha256
	$(MAKE) -C runtime/orchestrator/resonance test all
	$(MAKE) -C runtime/orchestrator/resonance original-probe
	runtime/orchestrator/resonance/build/sovereign_orchestrator

.PHONY: check-entropy-generations
check-entropy-generations:
	@test -n "$(ENTROPY_GENERATION_OUT)" || { echo "set ENTROPY_GENERATION_OUT to a new directory"; exit 1; }
	sh runtime/orchestrator/resonance/generation/check.sh "$(ENTROPY_GENERATION_OUT)"

.PHONY: check-deed-contract
check-deed-contract:
	@test -n "$(DEED_OUT)" || { echo "set DEED_OUT to a new directory"; exit 1; }
	sh runtime/orchestrator/resonance/deed/check.sh "$(DEED_OUT)"

.PHONY: check-world-ticks
check-world-ticks:
	sh runtime/orchestrator/ticks/check.sh

.PHONY: check-plasma-leases
check-plasma-leases:
	@test -n "$(PLASMA_OUT)" || { echo "set PLASMA_OUT to a new directory"; exit 1; }
	sh runtime/orchestrator/resonance/plasma/check.sh "$(PLASMA_OUT)"

.PHONY: check-episodic-memory
check-episodic-memory:
	sh runtime/orchestrator/memory/check.sh

.PHONY: check-trust-episodic-memory
check-trust-episodic-memory:
	@test -n "$(EPISODIC_OUT)" || { echo "set EPISODIC_OUT to a new directory"; exit 1; }
	sh kernel/knowledge/episodic/check.sh "$(EPISODIC_OUT)"

.PHONY: check-native-cli
check-native-cli:
	@test -n "$(CLI_OUT)" || { echo "set CLI_OUT to a new directory"; exit 1; }
	sh runtime/orchestrator/frontend/check.sh "$(CLI_OUT)"

.PHONY: check-sta005-field
check-sta005-field:
	@test -n "$(STA_T1_CORE)" && test -n "$(STA002_PERSISTENCE)" && test -n "$(STA005_FIELD_OUT)" || { echo "set STA_T1_CORE, STA002_PERSISTENCE and fresh STA005_FIELD_OUT"; exit 1; }
	sh runtime/orchestrator/training/sta005-field/check.sh "$(STA_T1_CORE)" "$(STA002_PERSISTENCE)" "$(STA005_FIELD_OUT)"

.PHONY: check-sia001 check-sia001-formal
check-sia001:
	@test -n "$(STA_T1_CORE)" && test -n "$(STA002_PERSISTENCE)" && test -n "$(SIA_OUT)" || { echo "set STA_T1_CORE, STA002_PERSISTENCE and fresh SIA_OUT"; exit 1; }
	sh runtime/orchestrator/training/sia001/check.sh "$(STA_T1_CORE)" "$(STA002_PERSISTENCE)" "$(SIA_OUT)"

# Exact toolchain/project prerequisites are supplied by the caller.
# This gate is nonzero while any original module is unresolved.
check-sia001-formal:
	sh runtime/orchestrator/training/sia001/formal/replay-formal.sh

.PHONY: check-oneiric
check-oneiric:
	sh research/oneiric/native/check.sh "$(ONEIRIC_ARCHIVES)" "$(ONEIRIC_OUT)"

.PHONY: check-oneiric-parrmath
check-oneiric-parrmath:
	sh research/oneiric/parrmath/check.sh "$(ONEIRIC_PARR_OUT)"

.PHONY: build-parr-portable check-parr-portable check-parr-symbolic
build-parr-portable:
	sh research/oneiric/parrmath/portable/build.sh "$(PARR_PORTABLE_OUT)"
check-parr-portable:
	sh research/oneiric/parrmath/portable/verify.sh "$(PARR_PORTABLE_OUT)"
check-parr-symbolic:
	sh research/oneiric/parrmath/portable/symbolic-check.sh "$(PARR_SYMBOLIC_OUT)"

.PHONY: check-dreamplanet-gd
check-dreamplanet-gd:
	sh research/oneiric/dreamplanet/check.sh "$(DREAMPLANET_ARCHIVES)" "$(DREAMPLANET_OUT)"

.PHONY: check-dreamplanet-scene
check-dreamplanet-scene:
	sh research/oneiric/dreamplanet/scene-check.sh "$(DREAMPLANET_RUN)" "$(DREAMPLANET_SCENE_OUT)"

.PHONY: check-jcl-gate-readout
check-jcl-gate-readout:
	sh research/jcl-gate-crossover/readout/check.sh "$(JCL_READOUT_OUT)"

.PHONY: check-mqs-recovery
check-mqs-recovery:
	sh research/mqs/check.sh "$(MQS_OUT)"

.PHONY: check-bio001
check-bio001:
	@test -n "$(BIO_OUT)" || { echo "set BIO_OUT to a fresh output directory"; exit 1; }
	sh runtime/orchestrator/training/bio001/check.sh "$(BIO_OUT)"

# Stable training and semantic entry points. Historical replay scripts retain
# their pinned paths and source-digest contracts; implementation lives by role.
.PHONY: check-selfplay-generation check-selfplay-admission check-selfplay-persistence check-semantic-observations
check-selfplay-generation:
	sh research/go-selfplay/experience/replay.sh "$(SELFPLAY_OUT)"
check-selfplay-admission:
	sh research/go-selfplay/experience/admission/replay.sh "$(SELFPLAY_RECORDS)" "$(SELFPLAY_ADMISSION_OUT)"
check-selfplay-persistence:
	sh research/go-selfplay/persistence/replay.sh "$(SELFPLAY_ADMISSION_DIR)" "$(SELFPLAY_PERSIST_OUT)"
check-semantic-observations:
	sh research/bio-semantics/replay.sh "$(BIO_SEMANTICS_UPSTREAM)" "$(BIO_SEMANTICS_OUT)"

.PHONY: check-objective-selection
check-objective-selection:
	sh runtime/orchestrator/training/objective-selection/replay.sh "$(OBJECTIVE_UPSTREAM)" "$(OBJECTIVE_OUT)"

.PHONY: check-adaptive-objective-selection
check-adaptive-objective-selection:
	sh runtime/orchestrator/training/objective-selection/adaptive/replay.sh "$(OBJECTIVE_PRIOR)" "$(ADAPTIVE_OUT)"

.PHONY: check-adaptive-objective-robustness bench-adaptive-objective-robustness
check-adaptive-objective-robustness:
	sh runtime/orchestrator/training/objective-selection/evaluation/replay.sh "$(OBJECTIVE_PRIOR)" "$(ROBUSTNESS_OUT)"

bench-adaptive-objective-robustness:
	sh runtime/orchestrator/training/objective-selection/evaluation/benchmark.sh "$(OBJECTIVE_PRIOR)" "$(ROBUSTNESS_OUT)"

.PHONY: check-ternary-bifurcation
check-ternary-bifurcation:
	sh verify/ternary-agent/replay.sh "$(TERNARY_OUT)"

.PHONY: check-ternary-coupling
check-ternary-coupling:
	sh verify/ternary-agent/coupling-replay.sh "$(COUPLING_OUT)"

.PHONY: check-ternary-symbolic-life
check-ternary-symbolic-life:
	sh verify/ternary-agent/life-replay.sh "$(SYMBOLIC_LIFE_OUT)"

.PHONY: check-ternary-proof-learning
check-ternary-proof-learning:
	sh verify/ternary-agent/reverse-replay.sh "$(REVERSE_OUT)"

.PHONY: check-ternary-cellular-grammar
check-ternary-cellular-grammar:
	sh verify/ternary-agent/cellular-replay.sh "$(CELLULAR_OUT)"
