# Ahmad's Plumbline -- native QA5 recovery targets.
#
# Every target invokes a real implementation. A missing runtime is an
# explicit nonzero failure, never a silent skip. No target modifies
# main, merges anything, or touches .github/workflows.
#
#   make check-lisp             SBCL regression suite (checks 01-27)
#   make check-racket           Racket regression suite (checks 01-27)
#   make check-poplog           Poplog compatibility (fails: no runtime)
#   make check-qa5              both Lisp and Racket suites
#   make check-proof-replay     corrected Socrates replay, both runtimes
#   make check-symbol-interface symbol-interface v1 checks, both runtimes
#   make check-runtime-parity   normalised-output diff Lisp vs Racket

SBCL   ?= sbcl
RACKET ?= racket

.PHONY: check-lisp check-racket check-poplog check-qa5 \
	check-proof-replay check-symbol-interface check-runtime-parity

check-lisp:
	@command -v $(SBCL) >/dev/null 2>&1 || { \
		echo "BLOCKED: sbcl not installed (no SBCL runtime on this host)."; \
		echo "Install SBCL and re-run: make check-lisp"; exit 1; }
	$(SBCL) --script src/Franz/check-qa5.lisp

check-racket:
	@command -v $(RACKET) >/dev/null 2>&1 || { \
		echo "BLOCKED: racket not installed (no Racket runtime on this host)."; \
		echo "Install Racket and re-run: make check-racket"; exit 1; }
	$(RACKET) src/Franz/check-qa5.rkt

check-poplog:
	@command -v poplog >/dev/null 2>&1 || { \
		echo "BLOCKED: Poplog is NOT INSTALLED on this host."; \
		echo "Blocker: no Poplog package for Ubuntu 24.04; the Poplog"; \
		echo "distribution requires a pre-5.8 kernel ABI and libncurses5,"; \
		echo "neither of which is available here. SBCL results must NOT"; \
		echo "be reported as Poplog results."; exit 1; }
	@echo "Poplog runtime found; native Poplog checks are not yet implemented."
	@exit 1

check-qa5: check-lisp check-racket

check-proof-replay:
	@command -v $(SBCL) >/dev/null 2>&1 || { \
		echo "BLOCKED: sbcl not installed (proof replay needs SBCL)."; exit 1; }
	@command -v $(RACKET) >/dev/null 2>&1 || { \
		echo "BLOCKED: racket not installed (proof replay needs Racket)."; exit 1; }
	$(SBCL) --script src/Franz/check-proof-replay.lisp
	$(RACKET) src/Franz/check-proof-replay.rkt

check-symbol-interface:
	@command -v $(SBCL) >/dev/null 2>&1 || { \
		echo "BLOCKED: sbcl not installed (symbol interface needs SBCL)."; exit 1; }
	@command -v $(RACKET) >/dev/null 2>&1 || { \
		echo "BLOCKED: racket not installed (symbol interface needs Racket)."; exit 1; }
	$(SBCL) --script src/Franz/check-symbol-interface.lisp
	$(RACKET) src/Franz/check-symbol-interface.rkt

check-runtime-parity: check-qa5
	@test -f build/qa5-normalised-lisp.txt || { \
		echo "BLOCKED: build/qa5-normalised-lisp.txt missing (run make check-lisp)."; exit 1; }
	@test -f build/qa5-normalised-racket.txt || { \
		echo "BLOCKED: build/qa5-normalised-racket.txt missing (run make check-racket)."; exit 1; }
	diff -u build/qa5-normalised-lisp.txt build/qa5-normalised-racket.txt \
		&& echo "PARITY OK: Lisp and Racket normalised outputs are identical."

.PHONY: check-omega-native
check-omega-native:
	sh omega-alignment-closure/work/verify-native.sh

.PHONY: check-omega-go
check-omega-go:
	cd pueir/kernel/go && GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off $(or $(OMEGA_GO),go) test -count=1 ./...
	cd pueir/kernel/go && GOTOOLCHAIN=local GOPROXY=off GOSUMDB=off $(or $(OMEGA_GO),go) vet ./...

.PHONY: check-plumbline-001 check-plumbline-001-worlds
check-plumbline-001:
	sh research/plumbline-001/check.sh
check-plumbline-001-worlds:
	sh research/plumbline-001/world-restoration/check-worlds.sh all
