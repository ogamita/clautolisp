# Documentation is exported to PDF via Emacs's native org-mode LaTeX
# exporter rather than pandoc; pandoc's org reader trips on a number
# of legitimate AutoLISP-spec constructs (e.g. `\"' inside backticks)
# that org-mode parses correctly. The LaTeX compiler is set to
# xelatex so arbitrary UTF-8 codepoints render without missing-glyph
# errors. Both variables are overridable, e.g.
# `make documentation LATEX_COMPILER=lualatex'.
EMACS          ?= $(shell sh ../scripts/resolve-emacs.sh)
LATEX_COMPILER ?= xelatex
DOCUMENTATION_BIN ?= $(shell sh ../scripts/resolve-documentation-bin.sh)
ifneq ($(DOCUMENTATION_BIN),)
export PATH := $(DOCUMENTATION_BIN):$(PATH)
endif
# Over ssh, Windows gives no LOCALAPPDATA/APPDATA and UIOP cannot start:
# supply them (scripts/windows-environment.mk).
include ../scripts/windows-environment.mk
SBCL   ?= sbcl
CCL    ?= ccl

# Host OS detection — used by the per-platform CAD targets below
# (BricsCAD/AutoCAD on macOS/Windows). The "wrong platform is a
# no-op" policy from issues/closed/test-targets.issue is enforced
# by `$(call require-os-darwin,$@)` at the top of each gated recipe.
HOST_OS := $(shell uname -s)

# require-os-darwin / require-os-windows — Make function macros.
# Used as `$(call require-os-darwin,$@)` from a recipe; the call
# expands to a shell `if` that prints a [skip] line and exit 0s
# when the host doesn't match. $@ is the calling target; we have to
# pass it explicitly because Make does not re-expand $@ inside a
# variable's stored value.
define require-os-darwin
if [ "$(HOST_OS)" != "Darwin" ]; then \
  echo "[skip] $(1): macOS-only (current: $(HOST_OS))"; \
  exit 0; \
fi
endef
define require-os-windows
case "$(HOST_OS)" in MINGW*|MSYS*|CYGWIN*) :;; *) \
  echo "[skip] $(1): Windows-only (current: $(HOST_OS))"; \
  exit 0;; \
esac
endef

ROOT_DIR := $(shell pwd)
# The corpus never writes a real registry / defaults database (SETVAR of
# LISPSYS persists): the host uses this sexp store on every platform.
export CLAUTOLISP_REGISTRY_FILE ?= $(ROOT_DIR)/.cache/test-registry.sexp

# Paths PASSED TO the clautolisp / alfe engine (as *autolisp-test-root*, the
# harness `-l' path, TRUSTEDPATHS) must be NATIVE: on Windows those engines run
# native and cannot resolve the msys `/c/...' form `pwd' yields there — only
# `C:/...'. cygpath -m converts on Windows; identity elsewhere. (make/bash keep
# ROOT_DIR itself, in msys form, for filesystem operations.)
ifneq ($(filter MINGW% MSYS% CYGWIN%,$(HOST_OS)),)
ROOT_DIR_NATIVE := $(shell cygpath -m "$(ROOT_DIR)")
else
ROOT_DIR_NATIVE := $(ROOT_DIR)
endif

# Path to alfe-sbcl / alfe-ccl. Used by the CAD-driven targets that
# load the harness through a real BricsCAD/AutoCAD engine via the
# file-IPC protocol Phase 3 wired up. Defined AFTER ROOT_DIR so the
# `:=` expansion sees the resolved working directory.
ALFE_ROOT := $(ROOT_DIR)/../autolisp-front-end
ALFE_SBCL := $(ALFE_ROOT)/tools/alfe/bin/alfe-sbcl
ALFE_CCL  := $(ALFE_ROOT)/tools/alfe/bin/alfe-ccl
CLAUTOLISP_ROOT := $(ROOT_DIR)/../clautolisp
CLAUTOLISP_ASD := $(CLAUTOLISP_ROOT)/clautolisp.asd
# make-test-loads-installed-clautolisp: loaded right after (require :asdf)
# in every image that LOAD-ASDs the checkout, so this tree's systems win over
# an installed copy the inherited ASDF registry also sees (see the file).
# Relative to this directory, the recipes' cwd: no MSYS /c/... path reaches
# the Lisp reader.
CHECKOUT_REGISTRY_LOAD := --load ../clautolisp/tools/checkout-source-registry.lisp
AUTOLISP_TEST_ASD := $(ROOT_DIR)/autolisp-test.asd

# Native (C:/...) forms of the .asd paths handed to asdf:load-asd below. On
# Windows msys `pwd' yields `/c/...', which native-Windows SBCL/CCL cannot
# resolve, so load-asd never registers the system and test-system reports
# "Component not found". cygpath -m on Windows, identity elsewhere (same idiom
# as ROOT_DIR_NATIVE above and the front-end Makefile). Consumed as
# `#P"$(..._NATIVE)"' so the reader gets a native pathname, not a namestring.
ifneq ($(filter MINGW% MSYS% CYGWIN%,$(HOST_OS)),)
CLAUTOLISP_ASD_NATIVE   := $(shell cygpath -m "$(CLAUTOLISP_ASD)")
AUTOLISP_TEST_ASD_NATIVE := $(shell cygpath -m "$(AUTOLISP_TEST_ASD)")
else
CLAUTOLISP_ASD_NATIVE   := $(CLAUTOLISP_ASD)
AUTOLISP_TEST_ASD_NATIVE := $(AUTOLISP_TEST_ASD)
endif
CLAUTOLISP_SBCL := $(CLAUTOLISP_ROOT)/tools/clautolisp/bin/clautolisp-sbcl
CLAUTOLISP_CCL  := $(CLAUTOLISP_ROOT)/tools/clautolisp/bin/clautolisp-ccl
XDG_CACHE_HOME ?= $(CLAUTOLISP_ROOT)/.cache

# Install destination. Override on the command line:
#   make install PREFIX=/usr/local DESTDIR=/staging
# Default /opt/local matches the MacPorts hierarchy and the
# repo-wide convention documented in the root Makefile.
PREFIX ?= /opt/local
DESTDIR ?=
SUBPROJECT_NAME := autolisp-test

DOCUMENTATION_ORG := $(wildcard documentation/*.org) $(wildcard harness/*.org) $(wildcard tests/*.org)
# Generated documentation is written under build/ mirroring the source
# sub-hierarchy, so the source tree stays free of build artefacts and nothing
# PDF-shaped is tracked in git. install-documentation collects from here.
BUILD_DIR := build
PDF_FILES := $(patsubst %.org,$(BUILD_DIR)/%.pdf,$(DOCUMENTATION_ORG))

# Inline AutoLISP snippet that the standalone clautolisp executables
# evaluate to launch the conformance harness. Sets *clautolisp-version*
# so platform-detect identifies the implementation as clautolisp,
# clears *autolisp-test-debug-p* so harness errors are caught and
# reported (rather than dropping into the debugger), then loads
# run.lsp and invokes (autolisp-test-run-all).
HARNESS_SNIPPET := \
  (setq *clautolisp-version* "0.x") \
  (setq *autolisp-test-debug-p* nil) \
  (setq *autolisp-test-root* "$(ROOT_DIR_NATIVE)/") \
  (vl-catch-all-apply (quote setvar) (list "TRUSTEDPATHS" (strcat *autolisp-test-root* "..."))) \
  (load (strcat *autolisp-test-root* "harness/run.lsp")) \
  (autolisp-test-run-all)

# Debug variant: enables both the harness-side and CL-side guards
# bypass so any escaped error trips the host debugger. Use only for
# interactive investigation.
HARNESS_DEBUG_SNIPPET := \
  (setq *clautolisp-version* "0.x") \
  (setq *autolisp-test-debug-p* T) \
  (setq *autolisp-test-root* "$(ROOT_DIR_NATIVE)/") \
  (vl-catch-all-apply (quote setvar) (list "TRUSTEDPATHS" (strcat *autolisp-test-root* "..."))) \
  (load (strcat *autolisp-test-root* "harness/run.lsp")) \
  (autolisp-test-run-all)

# Source files the standalone clautolisp executable depends on.
# When any of these is newer than the binary, the test targets below
# rebuild the binary first so a `make test-clautolisp-sbcl' run after
# editing runtime source never executes a stale binary.
CLAUTOLISP_SOURCES := \
  $(wildcard $(CLAUTOLISP_ROOT)/autolisp-reader/source/*.lisp) \
  $(wildcard $(CLAUTOLISP_ROOT)/autolisp-runtime/source/*.lisp) \
  $(wildcard $(CLAUTOLISP_ROOT)/autolisp-builtins-core/source/*.lisp) \
  $(wildcard $(CLAUTOLISP_ROOT)/autolisp-file-compat/source/*.lisp) \
  $(wildcard $(CLAUTOLISP_ROOT)/tools/clautolisp/source/*.lisp) \
  $(CLAUTOLISP_ROOT)/clautolisp.asd

.PHONY: all build documentation test test-clautolisp-sbcl test-clautolisp-ccl \
        test-clautolisp-sbcl-debug test-clautolisp-ccl-debug \
        test-asdf-sbcl test-asdf-ccl harness-self-test \
        test-asdf-sbcl-debug test-asdf-ccl-debug \
        build-clautolisp-sbcl build-clautolisp-ccl clean-pdf \
        test-clautolisp-sbcl-strict test-clautolisp-sbcl-clautolisp \
        test-clautolisp-sbcl-bricscad test-clautolisp-sbcl-autocad \
        test-clautolisp-ccl-strict  test-clautolisp-ccl-clautolisp \
        test-clautolisp-ccl-bricscad test-clautolisp-ccl-autocad \
        test-clautolisp-sbcl-all test-clautolisp-ccl-all test-clautolisp-all \
        test-bricscad-macos test-bricscad-macos-strict test-bricscad-macos-bricscad \
        test-bricscad-windows test-bricscad-windows-strict test-bricscad-windows-bricscad \
        test-autocad-windows test-autocad-windows-strict test-autocad-windows-autocad \
        sysvar-corpus check-sysvar-corpus

all: documentation

# `build` is a convenience alias for `documentation` so the
# repo-wide `make build && sudo make install` pattern works
# uniformly across subprojects — autolisp-test ships only docs +
# AutoLISP source (no compiled executables), so there's nothing
# else to produce before install.
build: documentation  ## Build everything `install` would ship (docs only — no executables for this subproject).

documentation: $(PDF_FILES)

# `test' is the umbrella target invoked by the parent Makefile. It
# runs the canonical SBCL path (via the standalone executable) so the
# implementation identification matches what AutoCAD and BricsCAD
# would report when they load run.lsp themselves.
test: harness-self-test test-clautolisp-sbcl

# Harness self-test snippet: mirrors HARNESS_SNIPPET's path setup but
# deliberately does NOT pre-set *clautolisp-version*, so detection is
# exercised the way the asdf / bare -x paths hit it (the recap-crash
# repro). Loads run.lsp then the self-test, which exits non-zero on
# any failed check.
HARNESS_SELFTEST_SNIPPET := \
  (setq *autolisp-test-root* "$(ROOT_DIR_NATIVE)/") \
  (vl-catch-all-apply (quote setvar) (list "TRUSTEDPATHS" (strcat *autolisp-test-root* "..."))) \
  (load (strcat *autolisp-test-root* "harness/run.lsp")) \
  (load (strcat *autolisp-test-root* "harness/self-test.lsp"))

# --- The generated sysvar corpus ------------------------------------
# tests/sysvar/inventory-coverage.lsp is GENERATED from the spec's
# system-variables inventory and TRACKED: an inventory edit must regenerate
# it in the same commit (sysvar-corpus-generator-drift: three inventory
# changes went unregenerated for months). The check regenerates into
# $(BUILD_DIR)/sysvar-corpus-check/ (overwritten each time) and compares.
SYSVAR_INVENTORY := ../autolisp-spec/documentation/system-variables-inventory.sexp
SYSVAR_GENERATOR := tools/generate-sysvar-corpus.lisp
SYSVAR_CORPUS    := tests/sysvar/inventory-coverage.lsp
SYSVAR_CHECK_DIR := $(BUILD_DIR)/sysvar-corpus-check

sysvar-corpus:  ## Regenerate tests/sysvar/inventory-coverage.lsp from the spec's sysvar inventory.
	"$(SBCL)" --noinform --non-interactive --no-userinit --disable-debugger \
	        --load $(SYSVAR_GENERATOR) \
	        --eval '(generate :inventory "$(SYSVAR_INVENTORY)" :out-dir "tests/sysvar/")'

check-sysvar-corpus:  ## Fail if the tracked sysvar corpus is stale w.r.t. the inventory or its generator.
	@mkdir -p "$(SYSVAR_CHECK_DIR)"
	@"$(SBCL)" --noinform --non-interactive --no-userinit --disable-debugger \
	        --load $(SYSVAR_GENERATOR) \
	        --eval '(generate :inventory "$(SYSVAR_INVENTORY)" :out-dir "$(SYSVAR_CHECK_DIR)/")' >/dev/null
	@if diff -u "$(SYSVAR_CORPUS)" "$(SYSVAR_CHECK_DIR)/inventory-coverage.lsp"; then \
	   echo "sysvar corpus is up to date"; \
	 else \
	   echo "ERROR: $(SYSVAR_CORPUS) is stale."; \
	   echo "       Run: make -C autolisp-test sysvar-corpus"; \
	   exit 1; \
	 fi

harness-self-test: $(CLAUTOLISP_SBCL)  ## Harness regression tests (detection + matrix; guards the recap-crash bug).
	"$(CLAUTOLISP_SBCL)" -norc -x '$(HARNESS_SELFTEST_SNIPPET)'

# --- Path 1: the standalone clautolisp executable ------------------
# The executables under clautolisp/tools/clautolisp/bin/ are built
# (or rebuilt) automatically when any clautolisp source file is newer
# than the existing binary. This avoids running stale binaries after
# a runtime fix.

$(CLAUTOLISP_SBCL): $(CLAUTOLISP_SOURCES)
	"$(MAKE)" -C "$(CLAUTOLISP_ROOT)" build-clautolisp-sbcl

$(CLAUTOLISP_CCL): $(CLAUTOLISP_SOURCES)
	"$(MAKE)" -C "$(CLAUTOLISP_ROOT)" build-clautolisp-ccl

build-clautolisp-sbcl: $(CLAUTOLISP_SBCL)
build-clautolisp-ccl:  $(CLAUTOLISP_CCL)

test-clautolisp-sbcl: $(CLAUTOLISP_SBCL)
	"$(CLAUTOLISP_SBCL)" -norc -x '$(HARNESS_SNIPPET)'

test-clautolisp-sbcl-debug: $(CLAUTOLISP_SBCL)
	"$(CLAUTOLISP_SBCL)" -norc -x '$(HARNESS_DEBUG_SNIPPET)'

test-clautolisp-ccl: $(CLAUTOLISP_CCL)
	"$(CLAUTOLISP_CCL)" -norc -x '$(HARNESS_SNIPPET)'

test-clautolisp-ccl-debug: $(CLAUTOLISP_CCL)
	"$(CLAUTOLISP_CCL)" -norc -x '$(HARNESS_DEBUG_SNIPPET)'

# --- Path 2: SBCL/CCL + ASDF driver --------------------------------
# Loads the autolisp-test/clautolisp-driver system, which installs
# the core builtins, exports *clautolisp-version*, and invokes the
# AutoLISP harness inside a fresh runtime session. No executable
# build is required.

test-asdf-sbcl:
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	"$(SBCL)" --noinform --no-userinit --non-interactive \
		--eval '(let ((ql (merge-pathnames #P"quicklisp/setup.lisp" (user-homedir-pathname)))) (when (probe-file ql) (load ql)))' \
		--eval '(require :asdf)' \
		$(CHECKOUT_REGISTRY_LOAD) \
		--eval '(asdf:load-asd #P"$(CLAUTOLISP_ASD_NATIVE)")' \
		--eval '(asdf:load-asd #P"$(AUTOLISP_TEST_ASD_NATIVE)")' \
		--eval '(asdf:load-system "autolisp-test/clautolisp-driver")' \
		--eval '(autolisp-test.clautolisp-driver:run-autolisp-test-suite)'

test-asdf-sbcl-debug:
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	"$(SBCL)" --noinform --no-userinit \
		--eval '(let ((ql (merge-pathnames #P"quicklisp/setup.lisp" (user-homedir-pathname)))) (when (probe-file ql) (load ql)))' \
		--eval '(require :asdf)' \
		$(CHECKOUT_REGISTRY_LOAD) \
		--eval '(asdf:load-asd #P"$(CLAUTOLISP_ASD_NATIVE)")' \
		--eval '(asdf:load-asd #P"$(AUTOLISP_TEST_ASD_NATIVE)")' \
		--eval '(asdf:load-system "autolisp-test/clautolisp-driver")' \
		--eval '(autolisp-test.clautolisp-driver:run-autolisp-test-suite :debug t)'

test-asdf-ccl:
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	"$(CCL)" --no-init --quiet --batch \
		--eval '(let ((ql (merge-pathnames #P"quicklisp/setup.lisp" (user-homedir-pathname)))) (when (probe-file ql) (load ql)))' \
		--eval '(require :asdf)' \
		$(CHECKOUT_REGISTRY_LOAD) \
		--eval '(asdf:load-asd #P"$(CLAUTOLISP_ASD_NATIVE)")' \
		--eval '(asdf:load-asd #P"$(AUTOLISP_TEST_ASD_NATIVE)")' \
		--eval '(asdf:load-system "autolisp-test/clautolisp-driver")' \
		--eval '(autolisp-test.clautolisp-driver:run-autolisp-test-suite)' \
		--eval '(ccl:quit)'

test-asdf-ccl-debug:
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	"$(CCL)" --no-init --quiet \
		--eval '(let ((ql (merge-pathnames #P"quicklisp/setup.lisp" (user-homedir-pathname)))) (when (probe-file ql) (load ql)))' \
		--eval '(require :asdf)' \
		$(CHECKOUT_REGISTRY_LOAD) \
		--eval '(asdf:load-asd #P"$(CLAUTOLISP_ASD_NATIVE)")' \
		--eval '(asdf:load-asd #P"$(AUTOLISP_TEST_ASD_NATIVE)")' \
		--eval '(asdf:load-system "autolisp-test/clautolisp-driver")' \
		--eval '(autolisp-test.clautolisp-driver:run-autolisp-test-suite :debug t)'

# Very large org docs can exceed TeX's default main_memory and abort with "TeX
# capacity exceeded". A repo-local web2c/texmf.cnf raises the memory parameters;
# we build a private xelatex format with them into a cache dir (TEXMFVAR) so no
# machine-wide texmf.cnf edit or root access is needed. The trailing empty
# component on TEXMFCNF appends the system search path.
TEX_WEB2C    := $(ROOT_DIR)/documentation/web2c
TEXFMT_CACHE := $(XDG_CACHE_HOME)/texmf-var
ifneq ($(filter MINGW% MSYS% CYGWIN%,$(shell uname -s)),)
TEX_PATH_SEPARATOR := ;
TEX_WEB2C_SEARCH := $(shell cygpath -m "$(TEX_WEB2C)")
TEX_DOCUMENTATION_SEARCH := $(shell cygpath -m "$(ROOT_DIR)/documentation")
else
TEX_PATH_SEPARATOR := :
TEX_WEB2C_SEARCH := $(TEX_WEB2C)
TEX_DOCUMENTATION_SEARCH := $(ROOT_DIR)/documentation
endif
export TEXMFCNF := $(TEX_WEB2C_SEARCH)$(TEX_PATH_SEPARATOR)
export TEXMFVAR := $(TEXFMT_CACHE)
ifeq ($(LATEX_COMPILER),xelatex)
TEX_FMT_DEP := $(TEXFMT_CACHE)/web2c/xetex/xelatex.fmt
$(TEX_FMT_DEP): $(TEX_WEB2C)/texmf.cnf
	@mkdir -p "$(TEXFMT_CACHE)"
	fmtutil -user --byfmt xelatex
else
TEX_FMT_DEP :=
endif

# clautolisp-doc-preamble.sty gives xelatex the fonts for the Unicode glyphs
# Latin Modern lacks (see documentation/clautolisp-doc-preamble.sty); injected
# via org-latex-packages-alist, with TEXINPUTS pointing at documentation/ so the
# .sty is found regardless of the .tex's directory (e.g. harness/, tests/).
# org export writes next to the .org; we move the result under build/ (mirroring
# the source path) and delete the intermediate .tex so the source tree stays clean.
$(BUILD_DIR)/%.pdf: %.org | $(TEX_FMT_DEP)
	@mkdir -p "$(@D)"
	TEXINPUTS="$(TEX_DOCUMENTATION_SEARCH)$(TEX_PATH_SEPARATOR)$$TEXINPUTS" sh ../scripts/run-emacs.sh "$(EMACS)" --batch \
		--eval '(progn (require (quote ox-latex)) (setq org-latex-compiler "$(LATEX_COMPILER)") (setq org-export-with-broken-links t) (add-to-list (quote org-latex-packages-alist) (quote ("" "clautolisp-doc-preamble" t ("xelatex" "lualatex"))) t) (setq org-latex-pdf-process (list (concat "$(LATEX_COMPILER)" " -interaction nonstopmode -output-directory %o %f") (concat "$(LATEX_COMPILER)" " -interaction nonstopmode -output-directory %o %f"))))' \
		--visit "$<" \
		--funcall org-latex-export-to-pdf
	@mv -f "$(<:.org=.pdf)" "$@"
	@rm -f "$(<:.org=.tex)"

clean-pdf:
	rm -rf "$(BUILD_DIR)"

# ---------------------------------------------------------------------
# autolisp-test × clautolisp × dialect matrix
# ---------------------------------------------------------------------
# Per issues/closed/test-targets.issue, expose eight leaf targets
# (2 implementations × 4 dialects) plus three aggregate targets so a
# tester can drive a single combination or run the whole grid with
# one command.
#
# The dialect is selected via clautolisp-sbcl's --dialect CLI flag,
# whose accepted values are documented in
# clautolisp/tools/clautolisp/source/main.lisp: strict,
# autocad-2026, bricscad-v26. The :clautolisp dialect the alfe
# runtime exposes is internally an alias for :strict — the
# standalone clautolisp executable does not accept "clautolisp" at
# the --dialect flag, so the -clautolisp targets below pass
# `--dialect strict` and rely on the documented alias. Kept as a
# separate target name (rather than dropped) so the tester-facing
# surface matches what the test-targets issue requested.
#
# All targets re-use the existing HARNESS_SNIPPET so a change in
# the harness entry point only needs editing one place.

test-clautolisp-sbcl-strict: $(CLAUTOLISP_SBCL)
	"$(CLAUTOLISP_SBCL)" -norc --dialect strict -x '$(HARNESS_SNIPPET)'

test-clautolisp-sbcl-clautolisp: $(CLAUTOLISP_SBCL)
	"$(CLAUTOLISP_SBCL)" -norc --dialect strict -x '$(HARNESS_SNIPPET)'

test-clautolisp-sbcl-bricscad: $(CLAUTOLISP_SBCL)
	"$(CLAUTOLISP_SBCL)" -norc --dialect bricscad-v26 -x '$(HARNESS_SNIPPET)'

test-clautolisp-sbcl-autocad: $(CLAUTOLISP_SBCL)
	"$(CLAUTOLISP_SBCL)" -norc --dialect autocad-2026 -x '$(HARNESS_SNIPPET)'

test-clautolisp-ccl-strict: $(CLAUTOLISP_CCL)
	"$(CLAUTOLISP_CCL)" -norc --dialect strict -x '$(HARNESS_SNIPPET)'

test-clautolisp-ccl-clautolisp: $(CLAUTOLISP_CCL)
	"$(CLAUTOLISP_CCL)" -norc --dialect strict -x '$(HARNESS_SNIPPET)'

test-clautolisp-ccl-bricscad: $(CLAUTOLISP_CCL)
	"$(CLAUTOLISP_CCL)" -norc --dialect bricscad-v26 -x '$(HARNESS_SNIPPET)'

test-clautolisp-ccl-autocad: $(CLAUTOLISP_CCL)
	"$(CLAUTOLISP_CCL)" -norc --dialect autocad-2026 -x '$(HARNESS_SNIPPET)'

# Aggregate: every dialect against one implementation.
test-clautolisp-sbcl-all: \
    test-clautolisp-sbcl-strict \
    test-clautolisp-sbcl-clautolisp \
    test-clautolisp-sbcl-bricscad \
    test-clautolisp-sbcl-autocad

test-clautolisp-ccl-all: \
    test-clautolisp-ccl-strict \
    test-clautolisp-ccl-clautolisp \
    test-clautolisp-ccl-bricscad \
    test-clautolisp-ccl-autocad

# Aggregate: every (dialect, implementation) pair.
test-clautolisp-all: test-clautolisp-sbcl-all test-clautolisp-ccl-all

# ---------------------------------------------------------------------
# autolisp-test × real-CAD matrix (BricsCAD/AutoCAD via alfe)
# ---------------------------------------------------------------------
# These targets drive the autolisp-test harness inside a real
# BricsCAD or AutoCAD engine via alfe's file-IPC protocol (Phase 3
# of the alfe rollout). Each is gated on the host OS — running a
# macOS target on Linux prints a [skip] line and exits 0, matching
# the "wrong platform is a no-op" policy from the issue.
#
# The recipes assume alfe-sbcl is built (see autolisp-front-end's
# build-alfe-sbcl). The actual real-CAD drive is itself gated by
# the matching $BRICSCAD_EXE / $AUTOCAD_EXE; without those, alfe's
# DETECT phase will exit 69 (EX_UNAVAILABLE) and the test reports the engine as
# unavailable.

# alfe driving the autolisp-test harness inside a CAD engine.
# Loads harness/run.lsp (which the runtime then runs through its
# autolisp-test-run-all entry) and asks alfe to evaluate the entry
# point. The CAD-side runtime publishes status transitions; alfe's
# eval-plan waits for DONE between each action.
ALFE_HARNESS_LOAD := -l "$(ROOT_DIR_NATIVE)/harness/run.lsp"
ALFE_HARNESS_RUN  := -x "(autolisp-test-run-all)"

test-bricscad-macos-strict:
	@$(call require-os-darwin,$@); \
	 "$(ALFE_SBCL)" --no-init --bricscad --dialect strict $(ALFE_HARNESS_LOAD) $(ALFE_HARNESS_RUN)

test-bricscad-macos-bricscad:
	@$(call require-os-darwin,$@); \
	 "$(ALFE_SBCL)" --no-init --bricscad --dialect bricscad-v26 $(ALFE_HARNESS_LOAD) $(ALFE_HARNESS_RUN)

test-bricscad-macos: test-bricscad-macos-strict test-bricscad-macos-bricscad

test-bricscad-windows-strict:
	@$(call require-os-windows,$@); \
	 "$(ALFE_SBCL)" --no-init --bricscad --dialect strict $(ALFE_HARNESS_LOAD) $(ALFE_HARNESS_RUN)

test-bricscad-windows-bricscad:
	@$(call require-os-windows,$@); \
	 "$(ALFE_SBCL)" --no-init --bricscad --dialect bricscad-v26 $(ALFE_HARNESS_LOAD) $(ALFE_HARNESS_RUN)

test-bricscad-windows: test-bricscad-windows-strict test-bricscad-windows-bricscad

test-autocad-windows-strict:
	@$(call require-os-windows,$@); \
	 "$(ALFE_SBCL)" --no-init --autocad --dialect strict $(ALFE_HARNESS_LOAD) $(ALFE_HARNESS_RUN)

test-autocad-windows-autocad:
	@$(call require-os-windows,$@); \
	 "$(ALFE_SBCL)" --no-init --autocad --dialect autocad-2026 $(ALFE_HARNESS_LOAD) $(ALFE_HARNESS_RUN)

test-autocad-windows: test-autocad-windows-strict test-autocad-windows-autocad

# ---------------------------------------------------------------------
# Install / uninstall.
#
# Layout follows the repo-wide convention (see the root Makefile):
#
#   $(PREFIX)/libexec/autolisp-test/                harness/*.lsp +
#                                                   tests/*.lsp — the
#                                                   actual conformance
#                                                   AutoLISP source the
#                                                   user runs via
#                                                   `clautolisp -l
#                                                    <…>/harness/run.lsp`
#   $(PREFIX)/share/doc/autolisp-test/              .org + .pdf docs
#
# autolisp-test ships no user-facing executables — the harness is
# loaded INTO a running AutoLISP engine (AutoCAD / BricsCAD /
# clautolisp-sbcl) rather than spawned as its own process. So the
# 'libexec' slot houses the harness + test files for the engine to
# load. The 'bin' install dir stays empty for this subproject.

LIBEXEC_INSTALL_DIR := $(DESTDIR)$(PREFIX)/libexec/$(SUBPROJECT_NAME)
DOC_INSTALL_DIR     := $(DESTDIR)$(PREFIX)/share/doc/$(SUBPROJECT_NAME)
INFO_INSTALL_DIR    := $(DESTDIR)$(PREFIX)/share/info
INSTALL_INFO        ?= install-info

.PHONY: install install-programs install-documentation uninstall

install: build  ## Install harness + tests + docs into $$PREFIX (build first; sudo-friendly).
	"$(MAKE)" install-programs
	"$(MAKE)" install-documentation

install-programs:  ## Install just the autolisp-test harness + tests (no docs).
	install -d "$(LIBEXEC_INSTALL_DIR)/harness"
	install -d "$(LIBEXEC_INSTALL_DIR)/tests"
	@if [ -d harness ]; then \
	  for f in harness/*.lsp; do \
	    [ -f "$$f" ] && install -m 0644 "$$f" "$(LIBEXEC_INSTALL_DIR)/harness/" ; \
	  done ; \
	fi
	@if [ -d tests ]; then \
	  for f in tests/*.lsp tests/*/*.lsp; do \
	    if [ -f "$$f" ]; then \
	      target="$(LIBEXEC_INSTALL_DIR)/$$f" ; \
	      mkdir -p "$$(dirname "$$target")" ; \
	      install -m 0644 "$$f" "$$target" ; \
	    fi ; \
	  done ; \
	fi
	@echo "programs installed: PREFIX=$(PREFIX) DESTDIR=$(DESTDIR)"

install-documentation:  ## Install just the autolisp-test documentation.
	install -d "$(DOC_INSTALL_DIR)"
	@for f in documentation/*.org $(BUILD_DIR)/documentation/*.pdf; do \
	  if [ -f "$$f" ]; then install -m 0644 "$$f" "$(DOC_INSTALL_DIR)/" ; fi ; \
	done
	install -d "$(INFO_INSTALL_DIR)"
	@for f in $(BUILD_DIR)/documentation/*.info; do \
	  if [ -f "$$f" ]; then \
	    install -m 0644 "$$f" "$(INFO_INSTALL_DIR)/" ; \
	    installed="$(INFO_INSTALL_DIR)/$$(basename "$$f")" ; \
	    "$(INSTALL_INFO)" --info-dir="$(INFO_INSTALL_DIR)" "$$installed" 2>/dev/null \
	      || echo "[skip] install-info dir update for $$installed" ; \
	  fi ; \
	done
	@echo "documentation installed: PREFIX=$(PREFIX) DESTDIR=$(DESTDIR)"

uninstall:  ## Remove the autolisp-test install from $$PREFIX.
	rm -rf "$(LIBEXEC_INSTALL_DIR)" "$(DOC_INSTALL_DIR)"
	@for f in documentation/*.info; do \
	  if [ -f "$$f" ]; then \
	    "$(INSTALL_INFO)" --remove --info-dir="$(INFO_INSTALL_DIR)" "$$f" 2>/dev/null \
	      || true ; \
	    rm -f "$(INFO_INSTALL_DIR)/$$(basename "$$f")" ; \
	  fi ; \
	done
