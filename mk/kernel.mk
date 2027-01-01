SBCL   ?= sbcl
RACKET ?= racket

.PHONY: check-lisp check-racket check-poplog check-qa5 \
	check-proof-replay check-symbol-interface check-runtime-parity

check-lisp:
	@command -v $(SBCL) >/dev/null 2>&1 || { \
		echo "BLOCKED: sbcl not installed (no SBCL runtime on this host)."; \
		echo "Install SBCL and re-run: make check-lisp"; exit 1; }
	$(SBCL) --script kernel/logic/qa5/check-qa5.lisp

check-racket:
	@command -v $(RACKET) >/dev/null 2>&1 || { \
		echo "BLOCKED: racket not installed (no Racket runtime on this host)."; \
		echo "Install Racket and re-run: make check-racket"; exit 1; }
	$(RACKET) kernel/logic/qa5/check-qa5.rkt

check-poplog:
	sh kernel/knowledge/world-restoration/check-worlds.sh poplog

check-qa5: check-lisp check-racket

check-proof-replay:
	@command -v $(SBCL) >/dev/null 2>&1 || { \
		echo "BLOCKED: sbcl not installed (proof replay needs SBCL)."; exit 1; }
	@command -v $(RACKET) >/dev/null 2>&1 || { \
		echo "BLOCKED: racket not installed (proof replay needs Racket)."; exit 1; }
	$(SBCL) --script kernel/logic/qa5/check-proof-replay.lisp
	$(RACKET) kernel/logic/qa5/check-proof-replay.rkt

check-symbol-interface:
	@command -v $(SBCL) >/dev/null 2>&1 || { \
		echo "BLOCKED: sbcl not installed (symbol interface needs SBCL)."; exit 1; }
	@command -v $(RACKET) >/dev/null 2>&1 || { \
		echo "BLOCKED: racket not installed (symbol interface needs Racket)."; exit 1; }
	$(SBCL) --script kernel/logic/qa5/check-symbol-interface.lisp
	$(RACKET) kernel/logic/qa5/check-symbol-interface.rkt

check-runtime-parity: check-qa5
	@test -f build/qa5-normalised-lisp.txt || { \
		echo "BLOCKED: build/qa5-normalised-lisp.txt missing (run make check-lisp)."; exit 1; }
	@test -f build/qa5-normalised-racket.txt || { \
		echo "BLOCKED: build/qa5-normalised-racket.txt missing (run make check-racket)."; exit 1; }
	diff -u build/qa5-normalised-lisp.txt build/qa5-normalised-racket.txt \
		&& echo "PARITY OK: Lisp and Racket normalised outputs are identical."

.PHONY: check-knowledge check-inhibition check-fitness check-symbolic check-calculus
check-knowledge:
	sh kernel/knowledge/check.sh
check-inhibition:
	sh kernel/inhibition/check.sh
check-fitness:
	sh kernel/fitness/check.sh
check-symbolic:
	@d=$$(mktemp -d); rmdir "$$d"; sh kernel/symbolic/check.sh "$$d"
check-calculus:
	@d=$$(mktemp -d); rmdir "$$d"; sh kernel/calculus/check.sh "$$d"

.PHONY: check-vanishing check-vanishing-upstream
check-vanishing:
	@test -n "$(VANISH_OUT)" || { echo "set VANISH_OUT to a fresh output directory"; exit 1; }
	sh kernel/calculus/vanishing/check.sh "$(VANISH_OUT)"

check-vanishing-upstream:
	@test -n "$(VANISH_UPSTREAM_OUT)" || { echo "set VANISH_UPSTREAM_OUT to a fresh output directory"; exit 1; }
	sh kernel/calculus/vanishing/upstream-audit/check.sh archive/upstream/vanishing-calculator/original "$(VANISH_UPSTREAM_OUT)"

.PHONY: check-vasm001
check-vasm001:
	@test -n "$(VASM_OUT)" || { echo "set VASM_OUT to a fresh output directory"; exit 1; }
	sh kernel/calculus/vanishing/vasm/check.sh "$(VASM_OUT)"

.PHONY: check-vasm001-scale
check-vasm001-scale:
	@test -n "$(VASM_NATIVE)" && test -n "$(VASM_SCALE_OUT)" || { echo "set VASM_NATIVE to qualified native output and VASM_SCALE_OUT to a fresh directory"; exit 1; }
	sh kernel/calculus/vanishing/vasm/scale/check.sh "$(VASM_NATIVE)" "$(VASM_SCALE_OUT)"

.PHONY: check-vasm002-resident check-vasm002-scale check-vasm002-catalog
check-vasm002-resident:
	@test -n "$(VASM_NATIVE)" && test -n "$(VASM_SCALE)" && test -n "$(VASM002_OUT)" || { echo "set VASM_NATIVE, VASM_SCALE and fresh VASM002_OUT"; exit 1; }
	sh kernel/calculus/vanishing/vasm002/check-resident.sh "$(VASM_NATIVE)" "$(VASM_SCALE)" "$(VASM002_OUT)"

check-vasm002-scale:
	@test -n "$(VASM_NATIVE)" && test -n "$(VASM_SCALE)" && test -n "$(VASM002_OUT)" || { echo "set VASM_NATIVE, VASM_SCALE and fresh VASM002_OUT"; exit 1; }
	taskset -c "$${SCALE_CPU:-2}" sh kernel/calculus/vanishing/vasm002/scale/check.sh "$(VASM_NATIVE)" "$(VASM_SCALE)" "$(VASM002_OUT)"

check-vasm002-catalog:
	@test -n "$(VASM001_ARCHIVE)" && test -n "$(VASM002_RESIDENT)" && test -n "$(VASM002_OUT)" || { echo "set VASM001_ARCHIVE, VASM002_RESIDENT and fresh VASM002_OUT"; exit 1; }
	sh kernel/calculus/vanishing/vasm002/catalog.sh "$(VASM001_ARCHIVE)" "$(VASM002_RESIDENT)" "$(VASM002_OUT)"

.PHONY: check-vasm003
check-vasm003:
	@test -n "$(VASM001_ARCHIVE)" && test -n "$(VASM003_OUT)" || { echo "set VASM001_ARCHIVE and fresh VASM003_OUT"; exit 1; }
	sh kernel/calculus/vanishing/vasm003/check.sh "$(VASM001_ARCHIVE)" "$(VASM003_OUT)"

# Bounded typed hypergraph port. No private CAS import or automatic admission.
.PHONY: check-multiway check-multiway-formal check-multiway-pwc
check-multiway:
	@test -n "$(MULTIWAY_OUT)" || { echo "set MULTIWAY_OUT to a fresh output directory"; exit 1; }
	sh kernel/symbolic/multiway/check.sh "$(MULTIWAY_OUT)"
check-multiway-formal:
	@test -n "$(MULTIWAY_FORMAL_OUT)" || { echo "set MULTIWAY_FORMAL_OUT to a fresh output directory"; exit 1; }
	sh kernel/symbolic/multiway/check-formal.sh "$(MULTIWAY_FORMAL_OUT)"
check-multiway-pwc:
	@test -n "$(QLAMBDA_ROOT)" && test -n "$(MULTIWAY_PWC_OUT)" || { echo "set QLAMBDA_ROOT to an authorized local checkout and MULTIWAY_PWC_OUT to a fresh directory"; exit 1; }
	sh kernel/symbolic/multiway/replay-legacy.sh "$(QLAMBDA_ROOT)" "$(MULTIWAY_PWC_OUT)"
