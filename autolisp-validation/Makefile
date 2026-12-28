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
.PHONY: build build-programs build-alva-sbcl build-alva-ccl
build: build-programs
build-programs: build-alva-$(ALV_IMPL) ## Build alva with ALV_IMPL=sbcl (default) or ccl
	cp "$(ALV_BIN)/alva-$(ALV_IMPL)$(EXE)" "$(ALV_BIN)/alva$(EXE).tmp"
	mv -f "$(ALV_BIN)/alva$(EXE).tmp" "$(ALV_BIN)/alva$(EXE)"

build-alva-sbcl: ## Build the standalone SBCL image
	"$(SBCL)" --noinform --no-userinit --non-interactive --load tools/alv/generate-alv.lisp

build-alva-ccl: ## Build the standalone CCL image
	"$(CCL)" --no-init --quiet --batch --load tools/alv/generate-alv.lisp

.PHONY: test-standalone-sbcl test-standalone-ccl test-standalone
test-standalone: test-standalone-sbcl test-standalone-ccl
test-standalone-sbcl: build-alva-sbcl
	$(PYTHON) tests/test-standalone.py "$(ALV_BIN)/alva-sbcl$(EXE)"
test-standalone-ccl: build-alva-ccl
	$(PYTHON) tests/test-standalone.py "$(ALV_BIN)/alva-ccl$(EXE)"

# The repository stage supplies an empty PREFIX and an absolute DESTDIR.
PREFIX ?= /opt/local
INSTALL_LISPS ?= $(ALV_IMPL)
DEFAULT_LISP ?= $(firstword $(INSTALL_LISPS))
BIN_INSTALL_DIR := $(DESTDIR)$(PREFIX)/bin

.PHONY: install-programs uninstall
install-programs: ## Copy the selected prebuilt images into the program tree
	install -d "$(DESTDIR)$(PREFIX)/share/bash-completion/completions" "$(DESTDIR)$(PREFIX)/share/emacs/site-lisp" "$(DESTDIR)$(PREFIX)/share/man/man1"
	install -m 644 integrations/alva.bash "$(DESTDIR)$(PREFIX)/share/bash-completion/completions/alva"
	install -m 644 integrations/alv-compile.el "$(DESTDIR)$(PREFIX)/share/emacs/site-lisp/"
	install -m 644 documentation/alva.1.man "$(DESTDIR)$(PREFIX)/share/man/man1/alva.1"
	install -d "$(BIN_INSTALL_DIR)"
	@set -e; for impl in $(INSTALL_LISPS); do \
	  install -m 0755 "$(ALV_BIN)/alva-$$impl$(EXE)" "$(BIN_INSTALL_DIR)/"; \
	done
ifneq ($(filter $(DEFAULT_LISP),$(INSTALL_LISPS)),)
ifeq ($(EXE),)
	ln -sfn "alva-$(DEFAULT_LISP)" "$(BIN_INSTALL_DIR)/alva"
else
	install -m 0755 "$(ALV_BIN)/alva-$(DEFAULT_LISP)$(EXE)" "$(BIN_INSTALL_DIR)/alva$(EXE)"
endif
endif

uninstall:
	@if test -f "$(INFO_INSTALL)/alv-user-manual.info"; then install-info --delete --info-dir="$(INFO_INSTALL)" "$(INFO_INSTALL)/alv-user-manual.info"; fi
	rm -f "$(INFO_INSTALL)/alv-user-manual.info" "$(INFO_INSTALL)/alv-specifications.info"
	rm -f "$(DESTDIR)$(PREFIX)/share/man/man1/alva.1" "$(DESTDIR)$(PREFIX)/share/bash-completion/completions/alva" "$(DESTDIR)$(PREFIX)/share/emacs/site-lisp/alv-compile.el"
	@for src in documentation/*.org; do rm -f "$(DOC_INSTALL)/$$(basename "$$src")"; done
	rm -f "$(DOC_INSTALL)/alv-user-manual.pdf" "$(DOC_INSTALL)/alv-specifications.pdf"
	rm -f "$(BIN_INSTALL_DIR)/alva" "$(BIN_INSTALL_DIR)/alva.cmd" "$(BIN_INSTALL_DIR)/alva.exe" \
	  "$(BIN_INSTALL_DIR)/alva-sbcl$(EXE)" "$(BIN_INSTALL_DIR)/alva-ccl$(EXE)"
	rm -f "$(DESTDIR)$(PREFIX)"/libexec/clautolisp/binaries/*/*/alva-sbcl$(EXE) \
	  "$(DESTDIR)$(PREFIX)"/libexec/clautolisp/binaries/*/*/alva-ccl$(EXE)

.PHONY: test-installed
test-installed: ## Test the installed launcher with each requested Lisp
	@set -e; for impl in $(INSTALL_LISPS); do \
	  echo "Testing installed alva with $$impl"; \
	  ALV_LISP=$$impl $(PYTHON) tests/test-standalone.py --installed "$(BIN_INSTALL_DIR)/alva"; \
	done

.PHONY: benchmark
benchmark: build-alva-$(ALV_IMPL) ## Score the annotated projects with a fresh image
	$(PYTHON) scripts/benchmark.py "$(ALV_BIN)/alva-$(ALV_IMPL)$(EXE)"

EMACS ?= $(shell sh ../scripts/resolve-emacs.sh)
MAKEINFO ?= makeinfo
DOC_BUILD = build/documentation
DOC_INSTALL = $(DESTDIR)$(PREFIX)/share/doc/autolisp-validation
INFO_INSTALL = $(DESTDIR)$(PREFIX)/share/info
DOC_NAMES = alv-user-manual alv-specifications
.PHONY: documentation install-documentation clean-pdf integration-check ci-sbcl ci-ccl
documentation: $(foreach ext,pdf info,$(addprefix $(DOC_BUILD)/,$(addsuffix .$(ext),$(DOC_NAMES))))
.PRECIOUS: $(DOC_BUILD)/%.tex
$(DOC_BUILD)/%.tex: documentation/%.org scripts/render.el
	install -d "$(DOC_BUILD)"
	cp "$<" "$(DOC_BUILD)/$*.org"
	sh ../scripts/run-emacs.sh "$(EMACS)" -Q --batch "$(DOC_BUILD)/$*.org" -l "$(abspath scripts/render.el)"
$(DOC_BUILD)/%.pdf: $(DOC_BUILD)/%.tex
	cd "$(DOC_BUILD)" && for pass in 1 2; do xelatex -halt-on-error -interaction=nonstopmode "$*.tex" > "$*.outlog" || { tail -25 "$*.outlog"; exit 1; }; done
$(DOC_BUILD)/%.info: $(DOC_BUILD)/%.tex
	"$(MAKEINFO)" --no-split -o "$@" "$(DOC_BUILD)/$*.texi"
install-documentation:
	install -d "$(DOC_INSTALL)" "$(INFO_INSTALL)" "$(DESTDIR)$(PREFIX)/share/man/man1"
	install -m 644 documentation/*.org "$(DOC_INSTALL)/"
	install -m 644 documentation/alva.1.man "$(DESTDIR)$(PREFIX)/share/man/man1/alva.1"
	@set -e; for name in $(DOC_NAMES); do \
	  install -m 644 "$(DOC_BUILD)/$$name.pdf" "$(DOC_INSTALL)/"; \
	  install -m 644 "$(DOC_BUILD)/$$name.info" "$(INFO_INSTALL)/"; \
	done
	install-info --info-dir="$(INFO_INSTALL)" "$(INFO_INSTALL)/alv-user-manual.info"
clean-pdf:
	rm -rf "$(DOC_BUILD)"
integration-check:
	bash -n integrations/alva.bash
	bash -c '. integrations/alva.bash; complete -p alva >/dev/null || exit 1; COMP_WORDS=(alva --format sar); COMP_CWORD=2; _alv_complete; test "$${COMPREPLY[0]}" = sarif'
	bash -c '. integrations/alva.bash; COMP_WORDS=(alva --profile security,por); COMP_CWORD=2; _alv_complete; test "$${COMPREPLY[0]}" = security,portability'
ci-sbcl: test-alv-sbcl test-standalone-sbcl integration-check
	$(PYTHON) scripts/check-interface.py "$(ALV_BIN)/alva-sbcl$(EXE)"
	$(PYTHON) scripts/benchmark.py "$(ALV_BIN)/alva-sbcl$(EXE)" --runs 1
ci-ccl: test-alv-ccl test-standalone-ccl integration-check
	$(PYTHON) scripts/check-interface.py "$(ALV_BIN)/alva-ccl$(EXE)"
	$(PYTHON) scripts/benchmark.py "$(ALV_BIN)/alva-ccl$(EXE)" --runs 1
