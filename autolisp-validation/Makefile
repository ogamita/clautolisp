PYTHON ?= python3

.PHONY: rule-docs check-rule-docs test-registry spec-review-summary
rule-docs:
	$(PYTHON) scripts/generate-rule-docs.py
check-rule-docs:
	$(PYTHON) scripts/generate-rule-docs.py --check
test-registry: check-rule-docs
	$(PYTHON) tests/test-registry.py
	$(PYTHON) tests/test-code-flow-model.py
spec-review-summary:
	$(PYTHON) scripts/inventory-spec.py --summary ../autolisp-spec/documentation/autolisp-visual-lisp-specification-draft.org

SPEC ?= ../autolisp-spec/documentation/autolisp-visual-lisp-specification-draft.org
SPEC_LEDGER ?= documentation/alv-spec-review-0.14.87.tsv
SPEC_SYSVAR_CASES ?= tests/spec-sysvar-cases-0.14.87.tsv
SPEC_SYSVAR_CONTRACTS ?= rules/spec-sysvar-contracts-0.14.87.tsv
SPEC_SYSVAR_CONTRACT_CASES ?= tests/spec-sysvar-contract-cases-0.14.87.tsv
SPEC_COMMAND_CONTRACTS ?= rules/spec-command-contracts-0.14.87.tsv
SPEC_COMMAND_CASES ?= tests/spec-command-contract-cases-0.14.87.tsv
SPEC_BINARY_CASES ?= tests/spec-binary-cases-0.14.87.tsv
.PHONY: spec-review check-spec-review
spec-review:
	$(PYTHON) scripts/review-spec.py "$(SPEC)" --ledger "$(SPEC_LEDGER)" --sysvar-cases "$(SPEC_SYSVAR_CASES)" --binary-cases "$(SPEC_BINARY_CASES)"
	$(PYTHON) scripts/generate-sysvar-contracts.py "$(SPEC)" --catalogue "$(SPEC_SYSVAR_CONTRACTS)" --cases "$(SPEC_SYSVAR_CONTRACT_CASES)"
	$(PYTHON) scripts/generate-command-contracts.py "$(SPEC)" --catalogue "$(SPEC_COMMAND_CONTRACTS)" --cases "$(SPEC_COMMAND_CASES)"
check-spec-review:
	$(PYTHON) scripts/review-spec.py "$(SPEC)" --ledger "$(SPEC_LEDGER)" --sysvar-cases "$(SPEC_SYSVAR_CASES)" --binary-cases "$(SPEC_BINARY_CASES)" --check
	$(PYTHON) scripts/generate-sysvar-contracts.py "$(SPEC)" --catalogue "$(SPEC_SYSVAR_CONTRACTS)" --cases "$(SPEC_SYSVAR_CONTRACT_CASES)" --check
	$(PYTHON) scripts/generate-command-contracts.py "$(SPEC)" --catalogue "$(SPEC_COMMAND_CONTRACTS)" --cases "$(SPEC_COMMAND_CASES)" --check

.PHONY: phase0-inventory check-phase0-inventory
phase0-inventory:
	$(PYTHON) scripts/phase0-inventory.py
check-phase0-inventory:
	$(PYTHON) scripts/phase0-inventory.py --check

# Source tests and standalone programs.
SBCL ?= sbcl
CCL ?= ccl
.PHONY: test-alv-sbcl test-alv-ccl
test-alv-sbcl: ## Run the ALV Lisp tests under SBCL with existing ASDF dependencies
	"$(SBCL)" --noinform --no-userinit --non-interactive --load scripts/test-alv.lisp
test-alv-ccl: ## Run the ALV Lisp tests under CCL with existing ASDF dependencies
	"$(CCL)" --no-init --quiet --batch --load scripts/test-alv.lisp

ALV_BIN := tools/alv/bin
ALV_IMPL ?= sbcl
EXE := $(if $(filter Windows_NT,$(OS)),.exe,)
.PHONY: build build-programs build-alv-sbcl build-alv-ccl
build: build-programs
build-programs: build-alv-$(ALV_IMPL) ## Build alv with ALV_IMPL=sbcl (default) or ccl
	cp "$(ALV_BIN)/alv-$(ALV_IMPL)$(EXE)" "$(ALV_BIN)/alv$(EXE).tmp"
	mv -f "$(ALV_BIN)/alv$(EXE).tmp" "$(ALV_BIN)/alv$(EXE)"

build-alv-sbcl: ## Build the standalone SBCL image
	"$(SBCL)" --noinform --no-userinit --non-interactive --load tools/alv/generate-alv.lisp

build-alv-ccl: ## Build the standalone CCL image
	"$(CCL)" --no-init --quiet --batch --load tools/alv/generate-alv.lisp

.PHONY: test-standalone-sbcl test-standalone-ccl test-standalone
test-standalone: test-standalone-sbcl test-standalone-ccl
test-standalone-sbcl: build-alv-sbcl
	$(PYTHON) tests/test-standalone.py "$(ALV_BIN)/alv-sbcl$(EXE)"
test-standalone-ccl: build-alv-ccl
	$(PYTHON) tests/test-standalone.py "$(ALV_BIN)/alv-ccl$(EXE)"

# The repository stage supplies an empty PREFIX and an absolute DESTDIR.
PREFIX ?= /opt/local
INSTALL_LISPS ?= $(ALV_IMPL)
DEFAULT_LISP ?= $(firstword $(INSTALL_LISPS))
BIN_INSTALL_DIR := $(DESTDIR)$(PREFIX)/bin

.PHONY: install-programs uninstall
install-programs: ## Copy the selected prebuilt images into the program tree
	install -d "$(BIN_INSTALL_DIR)"
	@set -e; for impl in $(INSTALL_LISPS); do \
	  install -m 0755 "$(ALV_BIN)/alv-$$impl$(EXE)" "$(BIN_INSTALL_DIR)/"; \
	done
ifneq ($(filter $(DEFAULT_LISP),$(INSTALL_LISPS)),)
ifeq ($(EXE),)
	ln -sfn "alv-$(DEFAULT_LISP)" "$(BIN_INSTALL_DIR)/alv"
else
	install -m 0755 "$(ALV_BIN)/alv-$(DEFAULT_LISP)$(EXE)" "$(BIN_INSTALL_DIR)/alv$(EXE)"
endif
endif

uninstall:
	rm -f "$(BIN_INSTALL_DIR)/alv" "$(BIN_INSTALL_DIR)/alv.cmd" "$(BIN_INSTALL_DIR)/alv.exe" \
	  "$(BIN_INSTALL_DIR)/alv-sbcl$(EXE)" "$(BIN_INSTALL_DIR)/alv-ccl$(EXE)"
	rm -f "$(DESTDIR)$(PREFIX)"/libexec/clautolisp/binaries/*/*/alv-sbcl$(EXE) \
	  "$(DESTDIR)$(PREFIX)"/libexec/clautolisp/binaries/*/*/alv-ccl$(EXE)

.PHONY: test-installed
test-installed: ## Test the installed launcher with each requested Lisp
	@set -e; for impl in $(INSTALL_LISPS); do \
	  echo "Testing installed alv with $$impl"; \
	  ALV_LISP=$$impl $(PYTHON) tests/test-standalone.py --installed "$(BIN_INSTALL_DIR)/alv"; \
	done

.PHONY: benchmark
benchmark: build-alv-$(ALV_IMPL) ## Score the annotated projects with a fresh image
	$(PYTHON) scripts/benchmark.py "$(ALV_BIN)/alv-$(ALV_IMPL)$(EXE)"
