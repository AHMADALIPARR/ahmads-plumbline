CC ?= cc
CFLAGS ?= -O2
BASE = -std=c99 -Wall -Wextra -Werror -pedantic -I.
SRC = sovereign_orchestrator.c narray.c deed/deed.c generation/cooling.c crypto/sha256.c crypto/vendor/monocypher.c crypto/vendor/monocypher-ed25519.c
BUILD ?= build
LEAN ?= lean
.PHONY: all debug verify test lean-verify clean replay
all: $(BUILD)/sovereign_orchestrator
$(BUILD):
	mkdir -p $@
$(BUILD)/sovereign_orchestrator: $(SRC) demo.c | $(BUILD)
	$(CC) $(BASE) $(CFLAGS) $(SRC) demo.c -o $@
$(BUILD)/test: $(SRC) tests/test_orchestrator.c | $(BUILD)
	$(CC) $(BASE) $(CFLAGS) $(SRC) tests/test_orchestrator.c -lm -o $@
replay: $(BUILD)/test
	@$(BUILD)/test --replay
test: $(BUILD)/test
	$(BUILD)/test
debug:
	$(MAKE) BUILD=build-debug CFLAGS="-O0 -g" all
verify:
	$(MAKE) BUILD=build-sanitize CFLAGS="-O0 -g -fsanitize=address,undefined -fno-omit-frame-pointer -fno-pie -no-pie" test
lean-verify:
	$(LEAN) ../../../verify/orchestrator/NArrayOperatorSystem.lean
	$(LEAN) ../../../verify/orchestrator/OrchestratorProofs.lean
clean:
	rm -rf build build-debug build-sanitize

.PHONY: original-probe
$(BUILD)/original-probe: tests/original_probe.c ../orchestrator.c | $(BUILD)
	$(CC) -std=c99 -pedantic -Wall -Wextra -O2 tests/original_probe.c -lm -o $@
original-probe: $(BUILD)/original-probe
	$(BUILD)/original-probe

.PHONY: generation-check
$(BUILD)/generation-check: $(SRC) generation/check_generation.c | $(BUILD)
	$(CC) $(BASE) $(CFLAGS) $(SRC) generation/check_generation.c -o $@
generation-check: $(BUILD)/generation-check
