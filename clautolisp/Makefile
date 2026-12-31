# Over ssh, Windows gives no LOCALAPPDATA/APPDATA and UIOP cannot start:
# supply them (scripts/windows-environment.mk).
include ../scripts/windows-environment.mk
CCL  ?= ccl
SBCL ?= sbcl
LISP ?= $(SBCL)
# Documentation is exported to PDF via Emacs's native org-mode LaTeX
# exporter rather than pandoc; pandoc's org reader trips on a number
# of legitimate AutoLISP-spec constructs (e.g. `\"' inside backticks)
# that org-mode parses correctly. The LaTeX compiler is set to
# xelatex so arbitrary UTF-8 codepoints (such as set-theoretic `∩')
# render without missing-glyph errors. Both variables are
# overridable, e.g. `make documentation LATEX_COMPILER=lualatex'.
EMACS          ?= $(shell sh ../scripts/resolve-emacs.sh)
MAKEINFO       ?= makeinfo
INSTALL_INFO   ?= install-info
LATEX_COMPILER ?= xelatex
ROOT_DIR := $(shell pwd)
DOCUMENTATION_BIN ?= $(shell sh ../scripts/resolve-documentation-bin.sh)
ifneq ($(DOCUMENTATION_BIN),)
export PATH := $(DOCUMENTATION_BIN):$(PATH)
endif
# NOTE: never interpolate $(ROOT_DIR)-derived absolute paths into Lisp
# forms — under the Windows runner's MSYS shell `pwd` yields /c/… which
# SBCL cannot parse; the test targets merge the bare file name against
# (uiop:getcwd), which is always spelled natively (c:/… on Windows).
ASD_FILE := $(ROOT_DIR)/clautolisp.asd
XDG_CACHE_HOME ?= $(ROOT_DIR)/.cache
# The test suites never write a real registry / defaults database: SETVAR
# of LISPSYS persists, and CLAUTOLISP_REGISTRY_FILE makes the host use this
# sexp store instead, on every platform (lispsys persistence, 2026-10-04).
TEST_REGISTRY_FILE ?= $(XDG_CACHE_HOME)/test-registry.sexp
test test-sbcl test-ccl test-ecl test-compiler-equivalence test-lexical-locals test-debug-compiled check-docstrings test-shipped-compiler test-shipped-compiler-ccl test-shipped-debug-flag test-shipped-debug-flag-ccl test-shipped-interrupt test-shipped-interrupt-ccl: export CLAUTOLISP_REGISTRY_FILE = $(TEST_REGISTRY_FILE)

# Install destination. Override on the command line:
#   make install PREFIX=/usr/local DESTDIR=/staging
# Default /opt/local matches the MacPorts hierarchy and the
# repo-wide convention documented in the root Makefile.
PREFIX ?= /opt/local
DESTDIR ?=
SUBPROJECT_NAME := clautolisp

# ---------------------------------------------------------------------
# Available Common Lisp implementations (probed at Make-parse time).
#
# The user-facing 'build' / 'install' targets walk this list and
# build for every implementation that's on the host. Per-impl
# targets (build-sbcl / build-ccl / install-sbcl / install-ccl)
# fail loudly when their implementation is missing — that's the
# strict path.
#
# Adding a new implementation (ecl, abcl, clisp, …): probe its
# binary into HAVE_<IMPL>, append a token to
# AVAILABLE_IMPLEMENTATIONS, define a build-<impl> alias, and add
# the matching file-target rules.
ECL  ?= ecl
HAVE_SBCL := $(shell command -v "$(SBCL)" >/dev/null 2>&1 && echo yes)
HAVE_CCL  := $(shell command -v "$(CCL)"  >/dev/null 2>&1 && echo yes)
HAVE_ECL  := $(shell command -v "$(ECL)"  >/dev/null 2>&1 && echo yes)
AVAILABLE_IMPLEMENTATIONS :=
ifeq ($(HAVE_SBCL),yes)
  AVAILABLE_IMPLEMENTATIONS += sbcl
endif
ifeq ($(HAVE_CCL),yes)
  AVAILABLE_IMPLEMENTATIONS += ccl
endif
# ECL is a TEST target (the phase-1 ECL port / release-3.0 CAD epic), not yet a
# release/build target -- there is no build-ecl image lane, so ECL is kept OUT
# of AVAILABLE_IMPLEMENTATIONS (which drives build/install) and exposed only via
# the test-ecl lane below.

# Qt6 GUI availability.  Checked at parse time so `make all' skips
# the subprocess build when the toolchain is not installed.
HAVE_CMAKE := $(shell command -v cmake >/dev/null 2>&1 && echo yes)
HAVE_QT6   := $(shell pkg-config --exists Qt6Core Qt6Widgets 2>/dev/null && echo yes)
HAVE_QT6_GUI := $(if $(filter yes,$(HAVE_CMAKE)),$(if $(filter yes,$(HAVE_QT6)),yes))

# DEFAULT_LISP picks the implementation the bare `clautolisp' /
# `read-autolisp' symlinks in $(PREFIX)/bin point at after install.
# Defaults to the first implementation found on the host (SBCL
# wins over CCL because of the order we append above). Override on
# the command line to pin a different one, e.g.
#
#   make install DEFAULT_LISP=ccl
#
# When AVAILABLE_IMPLEMENTATIONS is empty (no CL on PATH) DEFAULT_LISP
# is empty too — install's probe-check (via build) errors out before
# we ever reach the symlink step, so the empty-string case is safe.
DEFAULT_LISP ?= $(firstword $(AVAILABLE_IMPLEMENTATIONS))

# Host OS detection — used by the per-platform run-file-compat
# targets below. Wrong-platform recipes call require-os-* which
# prints a [skip] line and exits 0 per the policy in
# issues/closed/test-targets.issue.
HOST_OS := $(shell uname -s)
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

# Executable suffix, applied AT BUILD TIME (pjb, 2026-08-16: "On
# MS-Windows, we should generate all the executables with .exe
# extension"). Empty on POSIX.
#
# It used to be applied only when INSTALLING, so `make build-*' left
# extensionless files in tools/*/bin/ on Windows. The MSYS2 shell runs
# those happily, which is why it went unnoticed -- but PowerShell does
# not, and the CI jobs run under PowerShell. Anything using a built
# binary in place (a CI step, a test target, the release packaging) had
# to know the name might lack its extension.
#
# Defined here rather than beside the install rules because the build
# variables below need it.
EXE := $(if $(filter MINGW% MSYS% CYGWIN%,$(HOST_OS)),.exe,)

TEST_SYSTEM ?= clautolisp
EXECUTABLE ?= bin/clautolisp
READ_AUTOLISP_TOOL_DIR := autolisp-reader/tools/read-autolisp
READ_AUTOLISP_BIN_DIR := $(READ_AUTOLISP_TOOL_DIR)/bin
READ_AUTOLISP_SBCL := $(READ_AUTOLISP_BIN_DIR)/read-autolisp-sbcl$(EXE)
READ_AUTOLISP_CCL := $(READ_AUTOLISP_BIN_DIR)/read-autolisp-ccl$(EXE)
CLAUTOLISP_TOOL_DIR := tools/clautolisp
CLAUTOLISP_BIN_DIR := $(CLAUTOLISP_TOOL_DIR)/bin
CLAUTOLISP_SBCL := $(CLAUTOLISP_BIN_DIR)/clautolisp-sbcl$(EXE)
CLAUTOLISP_CCL := $(CLAUTOLISP_BIN_DIR)/clautolisp-ccl$(EXE)
RUN_FILE_COMPAT := autolisp-file-compat/tools/run-file-compat/run-file-compat
FILE_COMPAT_SCENARIOS ?= autolisp-file-compat/scenarios
FILE_COMPAT_ARGS ?=
FILE_COMPAT_OUTPUT ?=
FILE_COMPAT_PRODUCT_SCENARIOS ?= autolisp-file-compat/scenarios/mutations autolisp-file-compat/scenarios/streams autolisp-file-compat/scenarios/printers

DOCUMENTATION_ORG := $(wildcard documentation/*.org)
# Nested-subproject org files (specifications + user-manual per
# library subsystem, generated by the documentation-synchronisation
# task). Collect them all so make documentation builds the full
# tree.
NESTED_DOC_ORG := $(wildcard autolisp-*/documentation/*.org) \
                  $(wildcard tools/*/documentation/*.org)
ALL_ORG_FILES := $(DOCUMENTATION_ORG) $(NESTED_DOC_ORG)
# Generated documentation is written under build/, mirroring the source
# sub-hierarchy (build/documentation/foo.pdf, build/<lib>/documentation/foo.pdf,
# …) so the source tree stays free of build artefacts and nothing PDF/Info-
# shaped is tracked in git. install-documentation / release collect from here.
BUILD_DIR := build
PDF_FILES := $(patsubst %.org,$(BUILD_DIR)/%.pdf,$(ALL_ORG_FILES))
INFO_FILES := $(patsubst %.org,$(BUILD_DIR)/%.info,$(ALL_ORG_FILES))
MAN_FILES := $(wildcard documentation/man/*.1) \
             $(wildcard autolisp-*/documentation/man/*.1) \
             $(wildcard tools/*/documentation/man/*.1)

.PHONY: text-metrics
.PHONY: autocad-symbol-names
.PHONY: all test test-checkout-registry test-installed-libraries test-gui-qt test-sbcl test-ccl test-ecl test-compiler-equivalence \
        test-debug-compiled test-shipped-compiler test-shipped-compiler-ccl \
        test-shipped-interrupt test-shipped-interrupt-ccl \
        test-shipped-parent-exit test-shipped-parent-exit-ccl \
        check-docstrings spec-symbols operator-availability check-operator-availability \
        build build-sbcl build-ccl probe-check \
        submodules build-libredwg test-libredwg-compiler-path test-libredwg-relocated-build \
        build-read-autolisp-sbcl build-read-autolisp-ccl \
        build-clautolisp-sbcl build-clautolisp-ccl \
        run-file-compat run-file-compat-sbcl run-file-compat-ccl \
        run-file-compat-autocad run-file-compat-bricscad \
        audit-file-compat-autocad audit-file-compat-bricscad \
        documentation user-manual tutorial clean-pdf specifications builtins-coverage \
        run-file-compat-bricscad-macos run-file-compat-bricscad-windows \
        run-file-compat-autocad-windows gui-qt-if-possible
ifneq ($(HAVE_QT6_GUI),yes)
GUI_TARGET :=
else
GUI_TARGET := clautolisp/tools/clautolisp-gui-qt/build/clautolisp-gui-qt
endif

all: documentation build $(GUI_TARGET)

# ---------------------------------------------------------------------
# build / build-<impl> — the user-facing build entry points.
#
#   make build       builds every implementation found on the host
#                    (errors if zero are found).
#   make build-sbcl  builds the SBCL images strictly (errors if sbcl
#                    is missing).
#   make build-ccl   builds the CCL images strictly (errors if ccl
#                    is missing).
#
# Why this shape: install/all depend on `build`, not on a single
# implementation. A host with both sbcl and ccl gets both pairs of
# binaries; a host with only one still installs cleanly; a host with
# neither fails loudly at probe-check (we don't quietly skip the
# build step when there's no Lisp at all).
#
# The strict variants are for the test-matrix and for users who
# explicitly want a single image: `make build-sbcl` on a host
# without sbcl is an error, not a no-op, because the caller asked
# for that specific implementation.

BUILD_TARGETS := $(foreach impl,$(AVAILABLE_IMPLEMENTATIONS),build-$(impl))

build: probe-check $(BUILD_TARGETS) documentation  ## Build executables + docs (everything `install` ships) for every available CL implementation.

probe-check:
	@if [ -z "$(strip $(AVAILABLE_IMPLEMENTATIONS))" ]; then \
	  echo "Error: no Common Lisp implementation found on PATH"; \
	  echo "  Tried: sbcl ($(SBCL)), ccl ($(CCL))"; \
	  echo "  Override via 'make build SBCL=/path/to/sbcl' or 'CCL=/path/to/ccl'."; \
	  exit 2; \
	fi
	@echo "Building with: $(AVAILABLE_IMPLEMENTATIONS)"

build-sbcl:  ## Strictly build the SBCL clautolisp + read-autolisp images (errors if sbcl is missing).
	@if [ "$(HAVE_SBCL)" != "yes" ]; then \
	  echo "Error: sbcl not found in PATH (looked for '$(SBCL)')"; \
	  exit 2; \
	fi
	"$(MAKE)" build-read-autolisp-sbcl
	"$(MAKE)" build-clautolisp-sbcl

build-ccl:  ## Strictly build the CCL clautolisp + read-autolisp images (errors if ccl is missing).
	@if [ "$(HAVE_CCL)" != "yes" ]; then \
	  echo "Error: ccl not found in PATH (looked for '$(CCL)')"; \
	  exit 2; \
	fi
	"$(MAKE)" build-read-autolisp-ccl
	"$(MAKE)" build-clautolisp-ccl

submodules:  ## Check out the git submodules (the vendored libredwg) if they are not already present. Run automatically by build-libredwg so `make build-libraries` works straight after a clone. No-op when already checked out or when building from a source tarball (no .git).
	@if [ -z "$$(ls -A third-party/libredwg 2>/dev/null)" ]; then \
	  top=$$(git rev-parse --show-toplevel 2>/dev/null) || true; \
	  if [ -n "$$top" ]; then \
	    echo "==> git submodule update --init --recursive (vendored libredwg)"; \
	    ( cd "$$top" && git submodule update --init --recursive ); \
	  else \
	    echo "error: third-party/libredwg is empty and this is not a git checkout;" >&2; \
	    echo "       cannot fetch the libredwg submodule for the DWG codec." >&2; \
	    exit 1; \
	  fi; \
	fi

build-libredwg: submodules  ## Build the vendored libredwg submodule + the CFFI shim for the optional DWG codec (Phase 17e). Requires cmake + a C compiler. Checks out the submodule first if needed.
	drawing-dwg/build-libredwg.sh

test-libredwg-compiler-path:
	drawing-dwg/tests/compiler-runtime-path-test.sh

test-libredwg-relocated-build:  ## A libredwg build directory configured in another checkout location is discarded, not refused by cmake.
	drawing-dwg/tests/relocated-build-test.sh

test: test-checkout-registry test-sbcl test-installed-libraries test-gui-qt

test-gui-qt:  ## Replay scripted OpenDCL forms through the Qt renderer, without a display. Skipped when it is not built.
	tools/clautolisp-gui-qt/tests/replay-test.sh

# make-test-loads-installed-clautolisp: every image below loads
# tools/checkout-source-registry.lisp right after (require :asdf), so the
# systems of THIS tree win over an installed copy the inherited ASDF
# source-registry may also see (XDG_DATA_DIRS=/opt/local/share, ...).
# Without it ASDF:FIND-SYSTEM reloads clautolisp.asd from the registry and
# the suite silently tests the INSTALLED sources. test-checkout-registry
# proves it against a decoy install the inherited registry sees.
CHECKOUT_REGISTRY_LOAD := --load tools/checkout-source-registry.lisp
# The decoy is planted by the test file at CLAUTOLISP_CHECKOUT_REGISTRY_DECOY,
# and CL_SOURCE_REGISTRY (which outranks a user conf file) points the
# inherited configuration at it. Both are set here, not from Lisp: (setf
# uiop:getenv) fails on Windows SBCL. The path is native (cygpath -m) because
# the Lisp reads it.
CHECKOUT_REGISTRY_DECOY := $(ROOT_DIR)/.cache/checkout-registry-decoy/share
ifneq ($(filter MINGW% MSYS% CYGWIN%,$(shell uname -s)),)
CHECKOUT_REGISTRY_DECOY_NATIVE := $(shell cygpath -m "$(CHECKOUT_REGISTRY_DECOY)")
else
CHECKOUT_REGISTRY_DECOY_NATIVE := $(CHECKOUT_REGISTRY_DECOY)
endif
test-checkout-registry:  ## Assert the test images load THIS checkout's systems, not an installed copy the inherited ASDF registry sees.
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	    CLAUTOLISP_CHECKOUT_REGISTRY_DECOY="$(CHECKOUT_REGISTRY_DECOY_NATIVE)/" \
	    CL_SOURCE_REGISTRY='(:source-registry (:directory "$(CHECKOUT_REGISTRY_DECOY_NATIVE)/common-lisp/systems/") :inherit-configuration)' \
	"$(SBCL)" --noinform --no-userinit --non-interactive \
		--eval '(require :asdf)' \
		--load tools/checkout-source-registry-test.lisp

# install-libraries-omits-runtime-data-files: install the ASDF systems into a
# scratch DESTDIR with the very file list `install-libraries' and the
# release-libraries artefact use, then load clautolisp from that tree ALONE
# (tools/installed-libraries-test.lisp) and check the data its sources read:
# the getcname tables, cadtui's locales, the NEW-drawing template. The path
# handed to the Lisp is native (cygpath -m on Windows).
INSTALLED_LIBRARIES_SCRATCH := $(ROOT_DIR)/.cache/installed-libraries-test
ifneq ($(filter MINGW% MSYS% CYGWIN%,$(shell uname -s)),)
INSTALLED_LIBRARIES_SCRATCH_NATIVE = $(shell cygpath -m "$(INSTALLED_LIBRARIES_SCRATCH)")
else
INSTALLED_LIBRARIES_SCRATCH_NATIVE = $(INSTALLED_LIBRARIES_SCRATCH)
endif
test-installed-libraries:  ## Install the ASDF systems into a scratch prefix and load clautolisp from there alone: getcname tables, cadtui locales and the drawing template must be installed.
	rm -rf "$(INSTALLED_LIBRARIES_SCRATCH)"
	"$(MAKE)" --no-print-directory install-lisp-systems PREFIX=/prefix DESTDIR="$(INSTALLED_LIBRARIES_SCRATCH)" >/dev/null
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	    CLAUTOLISP_INSTALLED_SOURCE="$(INSTALLED_LIBRARIES_SCRATCH_NATIVE)/prefix/share/common-lisp/source/clautolisp/" \
	"$(SBCL)" --noinform --no-userinit --non-interactive \
		--eval '(let ((ql (merge-pathnames #P"quicklisp/setup.lisp" (user-homedir-pathname)))) (when (probe-file ql) (load ql)))' \
		--eval '(require :asdf)' \
		--load tools/installed-libraries-test.lisp

test-sbcl:
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	"$(SBCL)" --noinform --no-userinit --non-interactive \
		--eval '(let ((ql (merge-pathnames #P"quicklisp/setup.lisp" (user-homedir-pathname)))) (when (probe-file ql) (load ql)))' \
		--eval '(when (find-package :ql) (ql:quickload "fiveam" :silent t))' \
		--eval '(require :asdf)' \
		$(CHECKOUT_REGISTRY_LOAD) \
		--eval '(asdf:load-asd (merge-pathnames "clautolisp.asd" (uiop:getcwd)))' \
		--eval '(asdf:test-system "$(TEST_SYSTEM)" :verbose t)'

test-compiler-equivalence:  ## Run the whole test corpus with every AutoLISP function body compiled.
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	"$(SBCL)" --noinform --no-userinit --non-interactive \
		--load autolisp-compiler/tests/whole-suite-compiled.lisp

test-lexical-locals:  ## Run the whole test corpus with LEXICAL forks forced on every DEFUN ((speed 3) (debug 0)).
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	"$(SBCL)" --noinform --no-userinit --non-interactive \
		--load autolisp-compiler/tests/whole-suite-lexical.lisp

test-debug-compiled:  ## Run the whole test corpus with every INSTRUMENTED body compiled.
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	"$(SBCL)" --noinform --no-userinit --non-interactive \
		--load autolisp-compiler/tests/debug-suite-compiled.lisp

check-docstrings:  ## Fail if any definition body holds dead forms — the signature of a docstring closed early by an unescaped quote (2.0.9 broke CCL, 2.0.13 shipped).
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	"$(SBCL)" --noinform --no-userinit --non-interactive \
		--load tools/check-docstrings.lisp

test-shipped-compiler: build-clautolisp-sbcl  ## Assert the BUILT executable has a compiler in it: .lap round-trip + -O. Nothing else in the corpus runs the program that ships.
	tools/clautolisp/tests/shipped-compiler-test.sh
	"$(MAKE)" test-shipped-debug-flag
	"$(MAKE)" test-shipped-interrupt
	"$(MAKE)" test-shipped-parent-exit

test-shipped-compiler-ccl: build-clautolisp-ccl  ## Same, against the CCL executable. A .lap is a native host FASL, so each host ships its own compiler and each has to be asked.
	tools/clautolisp/tests/shipped-compiler-test.sh tools/clautolisp/bin/clautolisp-ccl
	"$(MAKE)" test-shipped-debug-flag-ccl
	"$(MAKE)" test-shipped-interrupt-ccl
	"$(MAKE)" test-shipped-parent-exit-ccl

test-shipped-debug-flag: build-clautolisp-sbcl  ## Assert the BUILT executable receives -d/--debug.
	tools/clautolisp/tests/shipped-debug-flag-test.sh tools/clautolisp/bin/clautolisp-sbcl -x '(/ 1 0)'

test-shipped-debug-flag-ccl: build-clautolisp-ccl  ## Same for CCL, whose kernel removes -d/--debug from argv (alfe-ccl-executable-drops-log-output).
	tools/clautolisp/tests/shipped-debug-flag-test.sh tools/clautolisp/bin/clautolisp-ccl -x '(/ 1 0)'

test-shipped-interrupt: build-clautolisp-sbcl  ## Assert the BUILT executable applies --on-interrupt quit/ignore/debug to a real SIGINT (no host break loop).
	tools/clautolisp/tests/shipped-interrupt-test.sh tools/clautolisp/bin/clautolisp-sbcl

test-shipped-interrupt-ccl: build-clautolisp-ccl  ## Same for CCL, which had no SIGINT handler before 2.2.218 (Control-C fell into CCL's break loop).
	tools/clautolisp/tests/shipped-interrupt-test.sh tools/clautolisp/bin/clautolisp-ccl

test-shipped-parent-exit: build-clautolisp-sbcl  ## Assert the BUILT executable, under --exit-with-parent, ends with a killed parent.
	tools/clautolisp/tests/shipped-parent-exit-test.sh tools/clautolisp/bin/clautolisp-sbcl

test-shipped-parent-exit-ccl: build-clautolisp-ccl  ## Same for CCL.
	tools/clautolisp/tests/shipped-parent-exit-test.sh tools/clautolisp/bin/clautolisp-ccl

# CCL EXIT STATUS (issues/open/ccl-test-lanes-cannot-fail.issue).
# Without --batch, CCL does not exit on an unhandled error in an --eval:
# it carries on, and a trailing (ccl:quit) then exits 0 -- so a failing
# test, a failing load, or a failing build all looked GREEN. Measured:
# that invocation exits 0 on an error; with --batch it exits 255.
#   - every CCL invocation below takes --batch, so an error ANYWHERE
#     fails the step;
#   - the test lanes also quit with an explicit status (pjb), which
#     turns a signalled test failure into exit 1 rather than relying on
#     the error path alone.
test-ccl:
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	ccl --no-init --quiet --batch \
		--eval '(let ((ql (merge-pathnames #P"quicklisp/setup.lisp" (user-homedir-pathname)))) (when (probe-file ql) (load ql)))' \
		--eval '(when (find-package :ql) (ql:quickload "fiveam" :silent t))' \
		--eval '(require :asdf)' \
		$(CHECKOUT_REGISTRY_LOAD) \
		--eval '(asdf:load-asd (merge-pathnames "clautolisp.asd" (uiop:getcwd)))' \
		--eval '(ccl:quit (handler-case (progn (asdf:test-system "$(TEST_SYSTEM)" :verbose t) 0) (error (e) (format *error-output* "~&~A~%" e) 1)))'

# ECL test lane -- the phase-1 ECL port / release-3.0 CAD epic oracle
# (issues/open/qt6-drawing-canvas-first-increment.issue). ECL-specific points:
#   - CLEAN ECL asdf fasl cache: on a POPULATED cache ECL's in-image ASDF
#     self-upgrade (quicklisp's) recurses past the C-stack during planning
#     (ASDF/PLAN::STAMP overflow, unbounded -- raising the stack does not help);
#     a from-scratch compile avoids it. ECL does NOT honour XDG_CACHE_HOME for
#     this, so clear the `ecl-*' subdir under both the XDG cache and ~/.cache,
#     leaving the sbcl-*/ccl-* caches (the other lanes) untouched.
#   - A large FINITE stack (ulimit): `ulimit -s unlimited' makes ECL fall back
#     to a tiny 1 MB C-stack, so set a finite 256/128/64 MB instead.
#   - Lisp stacks raised before anything is loaded, for the from-scratch compile.
#   - *debugger-hook* forces a non-zero exit, and the run QUITS with an explicit
#     status -- ECL, like CCL, does not exit non-zero on an --eval error by
#     itself, so a signalled test failure would otherwise look green.
# ECL is a TEST target only here; there is no build-ecl image lane yet (that is
# part of the phase-2 ECL embedding).
test-ecl:
	{ ulimit -s 262144 2>/dev/null || ulimit -s 131072 2>/dev/null || ulimit -s 65536 2>/dev/null || true; }; \
	rm -rf "$${XDG_CACHE_HOME:-$$HOME/.cache}/common-lisp/ecl-"* "$$HOME/.cache/common-lisp/ecl-"* 2>/dev/null || true; \
	"$(ECL)" --norc -q \
		--eval '(progn (ext:set-limit (quote ext:binding-stack) (* 1024 1024 64)) (ext:set-limit (quote ext:frame-stack) (* 1024 1024)) (ext:set-limit (quote ext:lisp-stack) (* 1024 1024 64)) (setf *debugger-hook* (lambda (c h) (declare (ignore h)) (format *error-output* "~&~A~%" c) (ext:quit 1))))' \
		--eval '(let ((ql (merge-pathnames #P"quicklisp/setup.lisp" (user-homedir-pathname)))) (when (probe-file ql) (load ql)))' \
		--eval '(when (find-package :ql) (ql:quickload "fiveam" :silent t))' \
		--eval '(require :asdf)' \
		$(CHECKOUT_REGISTRY_LOAD) \
		--eval '(asdf:load-asd (merge-pathnames "clautolisp.asd" (uiop:getcwd)))' \
		--eval '(ext:quit (handler-case (progn (asdf:test-system "$(TEST_SYSTEM)" :verbose t) 0) (error (e) (format *error-output* "~&~A~%" e) 1)))'

build-read-autolisp-sbcl:
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	"$(SBCL)" --noinform --no-userinit --non-interactive \
		--eval '(let ((ql (merge-pathnames #P"quicklisp/setup.lisp" (user-homedir-pathname)))) (when (probe-file ql) (load ql)))' \
		--eval '(require :asdf)' \
		--load "$(READ_AUTOLISP_TOOL_DIR)/generate-read-autolisp.lisp" \
		--eval '(sb-ext:quit)'

build-read-autolisp-ccl:
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	ccl --no-init --quiet --batch \
		--eval '(let ((ql (merge-pathnames #P"quicklisp/setup.lisp" (user-homedir-pathname)))) (when (probe-file ql) (load ql)))' \
		--eval '(require :asdf)' \
		--load "$(READ_AUTOLISP_TOOL_DIR)/generate-read-autolisp.lisp" \
		--eval '(ccl:quit)'

build-clautolisp-sbcl:
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	"$(SBCL)" --noinform --no-userinit --non-interactive \
		--eval '(let ((ql (merge-pathnames #P"quicklisp/setup.lisp" (user-homedir-pathname)))) (when (probe-file ql) (load ql)))' \
		--eval '(require :asdf)' \
		--load "$(CLAUTOLISP_TOOL_DIR)/generate-clautolisp.lisp" \
		--eval '(sb-ext:quit)'

build-clautolisp-ccl:
	env XDG_CACHE_HOME="$(XDG_CACHE_HOME)" \
	ccl --no-init --quiet --batch \
		--eval '(let ((ql (merge-pathnames #P"quicklisp/setup.lisp" (user-homedir-pathname)))) (when (probe-file ql) (load ql)))' \
		--eval '(require :asdf)' \
		--load "$(CLAUTOLISP_TOOL_DIR)/generate-clautolisp.lisp" \
		--eval '(ccl:quit)'

# File-target rules — installing the binaries needs the file to
# exist, not just to have run a .PHONY build step. These delegate
# back to the strict per-impl entry points so probe-check fires
# when the implementation is missing.
$(CLAUTOLISP_SBCL):
	"$(MAKE)" build-clautolisp-sbcl

$(CLAUTOLISP_CCL):
	"$(MAKE)" build-clautolisp-ccl

$(READ_AUTOLISP_SBCL):
	"$(MAKE)" build-read-autolisp-sbcl

$(READ_AUTOLISP_CCL):
	"$(MAKE)" build-read-autolisp-ccl

run-file-compat: run-file-compat-sbcl

run-file-compat-sbcl:
	"$(RUN_FILE_COMPAT)" --sbcl $(FILE_COMPAT_ARGS) $(FILE_COMPAT_SCENARIOS)

run-file-compat-ccl:
	"$(RUN_FILE_COMPAT)" --ccl $(FILE_COMPAT_ARGS) $(FILE_COMPAT_SCENARIOS)

run-file-compat-autocad:
	"$(RUN_FILE_COMPAT)" --autocad $(FILE_COMPAT_ARGS) $(FILE_COMPAT_SCENARIOS)

run-file-compat-bricscad:
	"$(RUN_FILE_COMPAT)" --bricscad $(FILE_COMPAT_ARGS) $(FILE_COMPAT_SCENARIOS)

audit-file-compat-autocad:
	"$(RUN_FILE_COMPAT)" --autocad --report-format json $(FILE_COMPAT_ARGS) $(FILE_COMPAT_PRODUCT_SCENARIOS)

audit-file-compat-bricscad:
	"$(RUN_FILE_COMPAT)" --bricscad --report-format json $(FILE_COMPAT_ARGS) $(FILE_COMPAT_PRODUCT_SCENARIOS)

# ---------------------------------------------------------------------
# Per-platform run-file-compat targets.
#
# The platform-agnostic `run-file-compat-bricscad` / `-autocad`
# targets above stay for back-compat (some CI scripts already
# reference them). The new -macos / -windows variants add the
# host-OS gate the test-targets issue called for: trying to run
# the macOS-only target on Linux/Windows prints a [skip] line and
# exits 0, never errors.

run-file-compat-bricscad-macos:
	@$(call require-os-darwin,$@); \
	 "$(RUN_FILE_COMPAT)" --bricscad $(FILE_COMPAT_ARGS) $(FILE_COMPAT_SCENARIOS)

run-file-compat-bricscad-windows:
	@$(call require-os-windows,$@); \
	 "$(RUN_FILE_COMPAT)" --bricscad $(FILE_COMPAT_ARGS) $(FILE_COMPAT_SCENARIOS)

run-file-compat-autocad-windows:
	@$(call require-os-windows,$@); \
	 "$(RUN_FILE_COMPAT)" --autocad $(FILE_COMPAT_ARGS) $(FILE_COMPAT_SCENARIOS)


documentation: $(PDF_FILES) $(INFO_FILES) $(BUILD_DIR)/documentation/RELEASE_NOTES.pdf

user-manual: $(BUILD_DIR)/documentation/clautolisp-user-manual.pdf $(BUILD_DIR)/documentation/clautolisp-user-manual.info
specifications: $(BUILD_DIR)/documentation/clautolisp-specifications.pdf $(BUILD_DIR)/documentation/clautolisp-specifications.info
tutorial: $(BUILD_DIR)/documentation/tutorial.pdf $(BUILD_DIR)/documentation/tutorial-fr.pdf

# The dialect-warnings annex is GENERATED from the register in
# autolisp-runtime/source/portability.lisp, so a warning's wording,
# its per-dialect detail and its references exist in exactly one place
# (pjb's 2026-08-14 ruling on clautolisp-dialect-portability-warnings).
# The generated .org is tracked, because it ships in the manual and is
# built to PDF/Info like every other doc.
DIALECT_WARNINGS_ANNEX := documentation/clautolisp-dialect-warnings.org

# The vendor-only operator table (deferred-clautolisp-out-of-dialect-warnings)
# is GENERATED from the spec's Availability sections, via the flags the paged
# spec build writes into symbols.txt. Needs emacs (the spec build).
SPEC_SYMBOLS := ../autolisp-spec/build/pages/symbols.txt
OPERATOR_AVAILABILITY := autolisp-runtime/source/operator-availability.lisp

spec-symbols:
	$(MAKE) -C ../autolisp-spec pages

operator-availability: spec-symbols  ## Regenerate the vendor-only operator table from the spec.
	python3 tools/generate-operator-availability.py "$(SPEC_SYMBOLS)" "$(OPERATOR_AVAILABILITY)"

check-operator-availability: spec-symbols  ## Fail if the vendor-only operator table is stale w.r.t. the spec.
	python3 tools/generate-operator-availability.py --check "$(SPEC_SYMBOLS)" "$(OPERATOR_AVAILABILITY)"

PROBE_RESULTS := ../probes/sunset/results
.PHONY: activex-constants
activex-constants:  ## Regenerate the constants of the type libraries (acRed, vlax-vbString ...) from the probe results.
	python3 tools/generate-activex-constants.py $(PROBE_RESULTS)/constants-autocad-2022.txt \
	    $(PROBE_RESULTS)/constants-bricscad-v27-en.txt autolisp-builtins-core/source/activex-constants-table.lisp

TEXT_METRICS_BRICSCAD ?= ../probe-results/bricscad/macos/20261003T130100Z/results.sexp
TEXT_METRICS_AUTOCAD  ?= ../probe-results/autocad/ms-windows/20261003T130228Z/results.sexp
autocad-symbol-names:  ## Regenerate the names AutoCAD shows for its predefined symbols (vla-get-Name, acTopLeft ...) from tools/data.
	python3 tools/generate-autocad-symbol-names.py tools/data/autocad-2022-shown-symbol-names.txt autolisp-runtime/source/autocad-symbol-names.lisp

text-metrics:  ## Regenerate the Standard-font glyph metrics (TEXTBOX, TEXT bounding box) from the vendors' text-metrics probe runs.
	python3 tools/generate-text-metrics.py "$(TEXT_METRICS_BRICSCAD)" "$(TEXT_METRICS_AUTOCAD)" autolisp-runtime/source/text-metrics.lisp

dialect-warnings-annex:  ## Regenerate the manual's dialect-warnings annex from the register.
	"$(SBCL)" --non-interactive --disable-debugger \
	        --load tools/generate-dialect-warnings-annex.lisp

check-dialect-warnings-annex:  ## Fail if the tracked annex is stale w.r.t. the register.
	@tmp=$$(mktemp -t dialect-warnings-XXXXXX.org); \
	 "$(SBCL)" --non-interactive --disable-debugger \
	         --load tools/generate-dialect-warnings-annex.lisp "$$tmp" >/dev/null; \
	 if diff -u "$(DIALECT_WARNINGS_ANNEX)" "$$tmp"; then \
	   rm -f "$$tmp"; \
	   echo "dialect-warnings annex is up to date"; \
	 else \
	   rm -f "$$tmp"; \
	   echo "ERROR: $(DIALECT_WARNINGS_ANNEX) is stale."; \
	   echo "       Run: make -C clautolisp dialect-warnings-annex"; \
	   exit 1; \
	 fi

# The annex of OpenDCL functions is GENERATED from the list of names that
# autolisp-opendcl/tests/coverage-tests.lisp compares with what is defined.
opendcl-annex:  ## Regenerate the manual's annex of OpenDCL functions.
	python3 tools/generate-opendcl-annex.py

check-opendcl-annex:  ## Fail if the annex of OpenDCL functions is stale.
	python3 tools/generate-opendcl-annex.py --check

# RELEASE_NOTES.org lives at the repo root (single source of truth)
# but ships to $PREFIX/share/doc/clautolisp/ alongside the other
# user-facing org docs. Mirror the file into documentation/ at build
# time so the existing %.pdf rule and the install-time wildcard pick
# it up without special-casing. The mirrored copy is regenerated from
# the root file every time the root file changes; .gitignore keeps
# both the mirrored .org and the resulting .pdf out of the repo.
documentation/RELEASE_NOTES.org: ../RELEASE_NOTES.org
	@mkdir -p documentation
	cp "$<" "$@"

# Large org documents (notably the ~4600-page visual-lisp spec in autolisp-spec)
# exceed TeX's default main_memory and abort with "TeX capacity exceeded". We
# ship a repo-local web2c/texmf.cnf that raises the memory parameters and build
# a private xelatex format with them into a cache dir (TEXMFVAR), so the build
# needs no machine-wide texmf.cnf edit or root access. The trailing empty
# component on TEXMFCNF appends the system search path, so all other settings
# (and base files) still come from the system installation.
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

# The clautolisp-doc-preamble.sty package gives xelatex the fonts for the
# Unicode glyphs Latin Modern lacks (arrows, math, media controls, circled
# numbers, dingbats, box drawing, CJK brackets) — see documentation/
# clautolisp-doc-preamble.sty. It is injected into every export via
# org-latex-packages-alist, and TEXINPUTS points at documentation/ so the
# .sty is found regardless of the .tex's own directory (e.g. specifications/).
# org export writes its outputs next to the .org; we then move the result
# under build/ (mirroring the source path) and delete the intermediate .tex so
# the source tree stays clean. $(@D) is build/<dir>; $(patsubst …) recovers the
# in-place output org-export produced from the source.
$(BUILD_DIR)/%.pdf: %.org | $(TEX_FMT_DEP)
	@mkdir -p "$(@D)"
	TEXINPUTS="$(TEX_DOCUMENTATION_SEARCH)$(TEX_PATH_SEPARATOR)$$TEXINPUTS" sh ../scripts/run-emacs.sh "$(EMACS)" --batch \
		--eval '(progn (require (quote ox-latex)) (setq org-latex-compiler "$(LATEX_COMPILER)") (setq org-export-with-broken-links t) (add-to-list (quote org-latex-packages-alist) (quote ("" "clautolisp-doc-preamble" t ("xelatex" "lualatex"))) t) (setq org-latex-pdf-process (list (concat "$(LATEX_COMPILER)" " -interaction nonstopmode -output-directory %o %f") (concat "$(LATEX_COMPILER)" " -interaction nonstopmode -output-directory %o %f"))))' \
		--visit "$<" \
		--funcall org-latex-export-to-pdf
	@mv -f "$(<:.org=.pdf)" "$@"
	@rm -f "$(<:.org=.tex)"

# .info build: org -> .texi -> .info. Two stages because Emacs's
# org-texinfo-export-to-info would invoke makeinfo on the .texi,
# but going through an explicit intermediate keeps the .texi around
# for debugging and lets makeinfo report errors cleanly. The org
# file should carry the conventional #+TEXINFO_FILENAME / #+TEXINFO_DIR_*
# directives; the stub generator (documentation-synchronisation.issue)
# emits them in the standard place at the top.
$(BUILD_DIR)/%.texi: %.org
	@mkdir -p "$(@D)"
	sh ../scripts/run-emacs.sh "$(EMACS)" --batch \
		--eval '(progn (require (quote ox-texinfo)) (setq org-export-with-broken-links t))' \
		--visit "$<" \
		--funcall org-texinfo-export-to-texinfo
	@mv -f "$(<:.org=.texi)" "$@"

$(BUILD_DIR)/%.info: $(BUILD_DIR)/%.texi
	"$(MAKEINFO)" --no-split -o "$@" "$<"

clean-pdf:
	rm -rf "$(BUILD_DIR)"
	rm -f documentation/RELEASE_NOTES.org

builtins-coverage:
	@tools/builtins-coverage/coverage.sh > documentation/builtins-coverage.md
	@echo "wrote documentation/builtins-coverage.md"

# The program that shows DCL and OpenDCL forms, for the tests that drive it. An image
# without Qt 6 is no error: those tests are then skipped.
gui-qt-if-possible:
	@if command -v cmake >/dev/null && command -v c++ >/dev/null \
	    && { command -v qmake6 || ls -d /usr/lib/*/cmake/Qt6; } >/dev/null 2>&1; then \
	  cmake -S tools/clautolisp-gui-qt -B tools/clautolisp-gui-qt/build -DCMAKE_BUILD_TYPE=Release \
	  && cmake --build tools/clautolisp-gui-qt/build --parallel 4; \
	else \
	  echo "gui-qt-if-possible: no Qt 6 here; the tests that drive clautolisp-gui-qt are skipped"; \
	fi

clautolisp/tools/clautolisp-gui-qt/build/clautolisp-gui-qt:
	cd tools/clautolisp-gui-qt/ && cmake -B build && cmake --build build

# ---------------------------------------------------------------------
# Install / uninstall.
#
# Layout follows the repo-wide convention (see the root Makefile):
#
#   $(PREFIX)/bin/                                  user-facing executables
#                                                   clautolisp-{sbcl,ccl}
#                                                   read-autolisp-{sbcl,ccl}
#                                                   clautolisp-gui-qt (when built)
#   $(PREFIX)/libexec/clautolisp/                   support executables
#                                                   run-file-compat (shell driver)
#   $(PREFIX)/share/doc/clautolisp/                 .org + .pdf documentation
#   $(PREFIX)/share/common-lisp/source/clautolisp/  the ASDF systems: every
#                                                   tracked .lisp + .asd, and
#                                                   the data the sources read
#                                                   (*/data/**, */template/*),
#                                                   in the source tree's layout
#   $(PREFIX)/share/common-lisp/systems/            clautolisp.asd symlink so
#                                                   ASDF's default source-registry
#                                                   finds the systems
#   $(PREFIX)/etc/common-lisp/source-registry.conf.d/50-clautolisp.conf
#                                                   ASDF fragment registering
#                                                   the source tree above, for
#                                                   prefixes ASDF does not
#                                                   search by default
#   $(PREFIX)/lib/clautolisp/<os>/<arch>/           native DWG codec libraries
#   $(PREFIX)/include/clautolisp/                   libredwg public header
#                                                   (dwg.h)
#   $(PREFIX)/share/emacs/site-lisp/clautolisp/     the aldb.el Emacs client
#                                                   (install-emacs)
#
# The libraries phase (install-libraries) installs exactly what the
# release-libraries artefact packages — same files, same paths — so
# `make install-libraries' and unpacking the tarball are interchangeable.
#
# install depends on `build`, which builds for every CL
# implementation found on the host (probe-check errors out if none
# are available, so a clean install can never fail silently with
# zero binaries shipped). Documentation is also a dependency so
# `make install` from a fresh clone produces a complete tree.
#
# INSTALL_BINARIES is computed from AVAILABLE_IMPLEMENTATIONS so a
# host without ccl doesn't try to install a ccl image; an
# SBCL-only host installs exactly the SBCL pair, never sees a
# [skip] for ccl. The GUI binary is shipped only when it's been
# built (cmake build is a separate concern, not gated on a Lisp).

BIN_INSTALL_DIR     := $(DESTDIR)$(PREFIX)/bin
LIBEXEC_INSTALL_DIR := $(DESTDIR)$(PREFIX)/libexec/$(SUBPROJECT_NAME)
# EXE (the .exe suffix on Windows) is defined near the build variables
# above, since those need it too: the extension is applied when the
# binary is BUILT, not only when it is installed. The install rules below
# still guard with `case "$dest" in *.exe) ;;' so a name that already
# carries it is not given a second one.
DOC_INSTALL_DIR     := $(DESTDIR)$(PREFIX)/share/doc/$(SUBPROJECT_NAME)
INFO_INSTALL_DIR    := $(DESTDIR)$(PREFIX)/share/info
MAN_INSTALL_DIR     := $(DESTDIR)$(PREFIX)/share/man/man1
# Native DWG codec libraries install under lib/<subproject>/<os>/<arch>/,
# the layout the drawing-dwg CFFI loader probes (see %arch / the lib
# directory resolver in drawing-dwg/source/bindings.lisp). os/arch are
# detected the same way as the root Makefile's REL_OS / REL_ARCH.
REL_OS   := $(shell uname | tr 'A-Z' 'a-z' | sed -e 's/^mingw.*/windows/' -e 's/^msys.*/windows/' -e 's/^cygwin.*/windows/')
REL_ARCH := $(shell uname -m | tr 'A-Z' 'a-z' | sed -e 's/^x86_64$$/x86-64/' -e 's/^amd64$$/x86-64/' -e 's/^aarch64$$/arm64/')
LIB_INSTALL_DIR     := $(DESTDIR)$(PREFIX)/lib/$(SUBPROJECT_NAME)/$(REL_OS)/$(REL_ARCH)

# The Lisp side of the libraries phase: the ASDF systems themselves.
# Nothing but the binaries was installed before, so `(asdf:load-system
# "clautolisp")' outside a git checkout could not work, and the
# drawing-dwg shim resolver — which derives PREFIX from the marker
# <PREFIX>/share/common-lisp/source/ in its own system-source-directory
# (see drawing-dwg/source/bindings.lisp) — had no installed source dir
# to derive it from. Same layout the release-libraries artefact stages.
CL_SOURCE_INSTALL_DIR  := $(DESTDIR)$(PREFIX)/share/common-lisp/source/$(SUBPROJECT_NAME)
CL_SYSTEMS_INSTALL_DIR := $(DESTDIR)$(PREFIX)/share/common-lisp/systems
# Every component of every system is a plain `:file' (i.e. .lisp), so
# .lisp + .asd is the complete set of ASDF components. `find' rather than
# `git ls-files' so installing from an unpacked source tarball (no .git)
# works; the two agree exactly on a clean checkout. build/ and .cache/ hold
# generated artefacts, third-party/ is vendored C.
LISP_SOURCE_FILES = $(shell find . \( -name '*.lisp' -o -name '*.asd' \) \
                      -not -path './third-party/*' \
                      -not -path './build/*' \
                      -not -path '*/.cache/*' | sed -e 's|^\./||' | sort)
# ...but not the complete set of FILES the systems need: some sources read
# data next to them, which no .asd declares (install-libraries-omits-
# runtime-data-files). cador/source/getcname.lisp embeds
# cador/data/getcname/*.sexp and cadtui/source/locale.lisp embeds
# cadtui/data/locale/*/*.sexp at COMPILE time, and drawing-template-path
# opens drawing/template/empty-drawing.dxf at run time. An install without
# them loaded, silently, with empty getcname / locale tables and no NEW
# template. Convention: such data lives in a <subsystem>/data/ or
# <subsystem>/template/ directory, which is installed whole.
# test-installed-libraries checks the installed tree.
LISP_DATA_FILES = $(shell find . -type f \( -path './*/data/*' -o -path './*/template/*' \) \
                      -not -path './third-party/*' \
                      -not -path './build/*' \
                      -not -path '*/tests/*' \
                      -not -path '*/.cache/*' | sed -e 's|^\./||' | sort)

# The rest of the libraries phase: the codec's public header and the
# two documents that travel with it. Kept byte-for-byte in step with
# the release-libraries artefact (root Makefile) — `make install-libraries'
# and unpacking clautolisp-<ver>-libraries.tar.bz2 must yield the same tree.
INCLUDE_INSTALL_DIR := $(DESTDIR)$(PREFIX)/include/$(SUBPROJECT_NAME)
LIBREDWG_HEADER     := third-party/libredwg/include/dwg.h
LIBREDWG_COPYING    := third-party/libredwg/COPYING
DRAWING_SPEC_ORG    := drawing/documentation/drawing-specifications.org

# ASDF source-registry fragment pointing at the systems we install, so
# (asdf:load-system "clautolisp") needs no per-user configuration. The
# file itself is $PREFIX-free — it locates the source tree relative to
# its own directory — which keeps the staged tree relocatable and
# independent of the PREFIX it will be installed under.
CL_CONFD_INSTALL_DIR := $(DESTDIR)$(PREFIX)/etc/common-lisp/source-registry.conf.d
CL_CONFD_FILE        := tools/packaging/source-registry.conf
CL_CONFD_NAME        := 50-$(SUBPROJECT_NAME).conf

# The Emacs client (aldb.el) installs under the standard site-lisp tree so
# Emacs finds it on its load-path and the connect prompt can cite its path
# (aldb-el-path derives the same location). Its own subdirectory keeps it
# ours to uninstall cleanly.
EMACS_INSTALL_DIR := $(DESTDIR)$(PREFIX)/share/emacs/site-lisp/$(SUBPROJECT_NAME)
ALDB_EL           := autolisp-debug-ui-emacs/emacs/aldb.el

CLAUTOLISP_GUI_QT_BIN := tools/clautolisp-gui-qt/build/clautolisp-gui-qt
RUN_FILE_COMPAT_BIN   := $(RUN_FILE_COMPAT)

INSTALL_BINARIES_sbcl := $(CLAUTOLISP_SBCL) $(READ_AUTOLISP_SBCL)
INSTALL_BINARIES_ccl  := $(CLAUTOLISP_CCL)  $(READ_AUTOLISP_CCL)
# INSTALL_LISPS narrows that to the Lisps actually BUILT: the root
# stage-programs builds only $(RELEASE_LISPS) and passes it here, so a
# stale image of a Lisp it did not build (an old *-ccl left in bin/) is
# not shipped -- nor used to compile the plug-ins against current source.
INSTALL_LISPS ?= $(AVAILABLE_IMPLEMENTATIONS)
INSTALL_BINARIES := $(foreach impl,$(INSTALL_LISPS),$(INSTALL_BINARIES_$(impl)))

.PHONY: install install-programs install-documentation install-libraries \
        install-lisp-systems install-emacs uninstall

# Whether a missing native DWG codec (LibreDWG) is fatal to
# `install-libraries'. Default 0: a plain `make install' from a checkout
# without the libredwg submodule still installs the Lisp sources, the
# ASDF systems and the programs, warning about the codec it skipped --
# only the `clautolisp/drawing-dwg' system needs it, and nothing else
# in the tree depends on that system. Set to 1 where an incomplete tree
# would be a defect rather than a degraded install: the release
# packaging does exactly that (see release-libraries in the root
# Makefile), so a published libraries tarball can never silently ship
# without its codec.
REQUIRE_NATIVE_LIBRARIES ?= 0

install: build  ## Install built executables + docs + Lisp sources/systems (+ native libraries when built) into $$PREFIX; build first, sudo-friendly.
	"$(MAKE)" install-programs
	"$(MAKE)" install-libraries
	"$(MAKE)" install-documentation

install-emacs:  ## Install the aldb.el Emacs client into $$PREFIX/share/emacs/site-lisp/clautolisp/.
	install -d "$(EMACS_INSTALL_DIR)"
	install -m 0644 "$(ALDB_EL)" "$(EMACS_INSTALL_DIR)/aldb.el"
	@echo "installed: $(ALDB_EL) -> $(EMACS_INSTALL_DIR)/aldb.el"

install-programs:  ## Install just the clautolisp/read-autolisp/gui/run-file-compat executables (no docs) -- the CI-friendly fast path.
	install -d "$(BIN_INSTALL_DIR)"
	install -d "$(LIBEXEC_INSTALL_DIR)"
	@for exe in $(INSTALL_BINARIES); do \
	  if [ -x "$$exe" ]; then \
	    dest="$$(basename "$$exe")" ; case "$$dest" in *.exe) ;; *) dest="$$dest$(EXE)" ;; esac ; \
	    install -m 0755 "$$exe" "$(BIN_INSTALL_DIR)/$$dest" ; \
	    echo "installed: $$exe -> $(BIN_INSTALL_DIR)/$$dest" ; \
	  else \
	    echo "[skip]     $$exe (not built — run build-programs first)" ; \
	  fi ; \
	done
	@if [ -x "$(CLAUTOLISP_GUI_QT_BIN)" ]; then \
	  dest="$$(basename "$(CLAUTOLISP_GUI_QT_BIN)")" ; case "$$dest" in *.exe) ;; *) dest="$$dest$(EXE)" ;; esac ; \
	  install -m 0755 "$(CLAUTOLISP_GUI_QT_BIN)" "$(BIN_INSTALL_DIR)/$$dest" ; \
	  echo "installed: $(CLAUTOLISP_GUI_QT_BIN) -> $(BIN_INSTALL_DIR)/$$dest" ; \
	else \
	  echo "[skip] $(CLAUTOLISP_GUI_QT_BIN) not built (run 'cmake -B tools/clautolisp-gui-qt/build && cmake --build tools/clautolisp-gui-qt/build' first)" ; \
	fi
	@if [ -x "$(RUN_FILE_COMPAT_BIN)" ]; then \
	  dest="$$(basename "$(RUN_FILE_COMPAT_BIN)")" ; case "$$dest" in *.exe) ;; *) dest="$$dest$(EXE)" ;; esac ; \
	  install -m 0755 "$(RUN_FILE_COMPAT_BIN)" "$(LIBEXEC_INSTALL_DIR)/$$dest" ; \
	  echo "installed: $(RUN_FILE_COMPAT_BIN) -> $(LIBEXEC_INSTALL_DIR)/$$dest" ; \
	fi
	@# Bare-name symlinks pointing at the user's preferred CL impl.
	@# Relative targets so the install tree stays relocatable
	@# (the user can rsync $(PREFIX)/bin/ to another machine and
	@# the link keeps pointing at the sibling binary).
	@if [ -n "$(DEFAULT_LISP)" ]; then \
	  for stem in clautolisp read-autolisp; do \
	    target="$$stem-$(DEFAULT_LISP)$(EXE)" ; \
	    if [ -x "$(BIN_INSTALL_DIR)/$$target" ]; then \
	      if [ -n "$(EXE)" ]; then \
	        cp -f "$(BIN_INSTALL_DIR)/$$target" "$(BIN_INSTALL_DIR)/$$stem$(EXE)" ; \
	        echo "copied:    $(BIN_INSTALL_DIR)/$$stem$(EXE) <- $$target (Windows: PowerShell can't exec an MSYS symlink)" ; \
	      else \
	        ln -sf "$$target" "$(BIN_INSTALL_DIR)/$$stem" ; \
	        echo "linked:    $(BIN_INSTALL_DIR)/$$stem -> $$target" ; \
	      fi ; \
	    else \
	      echo "[skip]     $(BIN_INSTALL_DIR)/$$stem$(EXE) (target $$target not installed)" ; \
	    fi ; \
	  done ; \
	else \
	  echo "[skip]     bare symlinks (DEFAULT_LISP is empty)" ; \
	fi
	@# the aldb Emacs client is a program-support file, so it ships with the
	@# programs — `make install-programs' alone installs a usable aldb.
	"$(MAKE)" install-emacs
	@echo "programs installed: PREFIX=$(PREFIX) DESTDIR=$(DESTDIR)"

install-documentation:  ## Install just the clautolisp documentation (org/pdf/info/man). PDFs/Info come from build/.
	install -d "$(DOC_INSTALL_DIR)"
	@for f in documentation/*.org $(BUILD_DIR)/documentation/*.pdf; do \
	  if [ -f "$$f" ]; then install -m 0644 "$$f" "$(DOC_INSTALL_DIR)/" ; fi ; \
	done
	@# .info files install under share/info per the FHS convention.
	@# install-info wires each into the top-level dir node so
	@# `info <doc>` finds them. The directory itself is created
	@# lazily — distros routinely pre-create it.
	install -d "$(INFO_INSTALL_DIR)"
	@for f in $(BUILD_DIR)/documentation/*.info; do \
	  if [ -f "$$f" ]; then \
	    install -m 0644 "$$f" "$(INFO_INSTALL_DIR)/" ; \
	    echo "installed: $$f -> $(INFO_INSTALL_DIR)/" ; \
	    installed="$(INFO_INSTALL_DIR)/$$(basename "$$f")" ; \
	    "$(INSTALL_INFO)" --info-dir="$(INFO_INSTALL_DIR)" "$$installed" 2>/dev/null \
	      || echo "[skip] install-info dir update for $$installed" ; \
	  fi ; \
	done
	@# Man pages under share/man/man1.
	install -d "$(MAN_INSTALL_DIR)"
	@for f in documentation/man/*.1; do \
	  if [ -f "$$f" ]; then \
	    install -m 0644 "$$f" "$(MAN_INSTALL_DIR)/" ; \
	    echo "installed: $$f -> $(MAN_INSTALL_DIR)/" ; \
	  fi ; \
	done
	@echo "documentation installed: PREFIX=$(PREFIX) DESTDIR=$(DESTDIR)"

install-libraries: install-lisp-systems  ## Install everything the release-libraries artefact ships: the ASDF systems (share/common-lisp), the native DWG codec libraries (lib/), the libredwg header (include/), and the drawing spec + libredwg licence (share/doc).
	install -d "$(LIB_INSTALL_DIR)"
	@runtime_manifest=third-party/libredwg/build/clautolisp-runtime-library; \
	runtime=; \
	if [ -s "$$runtime_manifest" ]; then runtime=$$(cat "$$runtime_manifest"); fi; \
	if [ -n "$$runtime" ] && [ -f "$$runtime" ]; then \
	  install -m 0755 "$$runtime" "$(LIB_INSTALL_DIR)/"; \
	  echo "installed: $$runtime -> $(LIB_INSTALL_DIR)/"; \
	elif [ "$(REQUIRE_NATIVE_LIBRARIES)" = "1" ]; then \
	  if [ -z "$$runtime" ]; then \
	    echo "error: missing LibreDWG runtime manifest; run make build-libredwg" >&2; \
	  else \
	    echo "error: recorded LibreDWG runtime does not exist: $$runtime" >&2; \
	  fi; \
	  exit 1; \
	else \
	  echo "[skip]     LibreDWG runtime not built -- installing without the native DWG codec." >&2; \
	  echo "           Only the clautolisp/drawing-dwg system needs it; every other" >&2; \
	  echo "           ASDF system, and the Lisp sources, are installed regardless." >&2; \
	  echo "           To add it later:  git submodule update --init clautolisp/third-party/libredwg" >&2; \
	  echo "                             make -C clautolisp build-libredwg install-libraries" >&2; \
	  echo "           It would be installed into $(LIB_INSTALL_DIR)/." >&2; \
	fi; \
	for f in drawing-dwg/source/clal_dwg.so \
	          drawing-dwg/source/clal_dwg.dylib \
	          drawing-dwg/source/clal_dwg.dll; do \
	  if [ -f "$$f" ]; then \
	    install -m 0755 "$$f" "$(LIB_INSTALL_DIR)/" ; \
	    echo "installed: $$f -> $(LIB_INSTALL_DIR)/" ; \
	  fi ; \
	done
	@# The libredwg public header, for consumers that link the codec
	@# directly rather than through the Lisp shim.
	install -d "$(INCLUDE_INSTALL_DIR)"
	@if [ -f "$(LIBREDWG_HEADER)" ]; then \
	  install -m 0644 "$(LIBREDWG_HEADER)" "$(INCLUDE_INSTALL_DIR)/" ; \
	  echo "installed: $(LIBREDWG_HEADER) -> $(INCLUDE_INSTALL_DIR)/" ; \
	else \
	  echo "[skip]     $(LIBREDWG_HEADER) (libredwg not checked out)" ; \
	fi
	@# The two documents that belong to this phase rather than to
	@# install-documentation: the drawing-subsystem specification (it
	@# lives outside the documentation/ trees that phase globs) and
	@# libredwg's licence, which ships with the binaries linking it.
	install -d "$(DOC_INSTALL_DIR)"
	@if [ -f "$(DRAWING_SPEC_ORG)" ]; then \
	  install -m 0644 "$(DRAWING_SPEC_ORG)" "$(DOC_INSTALL_DIR)/" ; \
	  echo "installed: $(DRAWING_SPEC_ORG) -> $(DOC_INSTALL_DIR)/" ; \
	fi
	@if [ -f "$(LIBREDWG_COPYING)" ]; then \
	  install -m 0644 "$(LIBREDWG_COPYING)" "$(DOC_INSTALL_DIR)/libredwg-COPYING" ; \
	  echo "installed: $(LIBREDWG_COPYING) -> $(DOC_INSTALL_DIR)/libredwg-COPYING" ; \
	fi
	@echo "libraries installed: $(LIB_INSTALL_DIR)"

install-lisp-systems:  ## Install just the ASDF systems (every .lisp + .asd, plus the */data/ and */template/ files the sources read, in tree layout) under $$PREFIX/share/common-lisp/{source,systems}.
	$(eval lisp_files := $(LISP_SOURCE_FILES) $(LISP_DATA_FILES))
	$(eval lisp_directories := $(sort $(dir $(lisp_files))))
	install -d "$(CL_SYSTEMS_INSTALL_DIR)"
	@# Copied with install(1) (not `tar -T -') so the mode is normalised
	@# to 0644 whatever the checkout's umask; `install -D' is GNU-only,
	@# hence the directories first. ONE install per directory, not per
	@# file: starting a process is slow on MS-Windows, where the phase
	@# that copies these 800 files took from 9 to 35 minutes in CI
	@# (verify:packaged-dwg:windows).
	@install -d $(foreach d,$(lisp_directories),"$(CL_SOURCE_INSTALL_DIR)/$(d)")
	@set -e ; $(foreach d,$(lisp_directories),install -m 0644 $(foreach f,$(lisp_files),$(if $(filter $(d),$(dir $(f))),$(f))) "$(CL_SOURCE_INSTALL_DIR)/$(d)" ; )
	@echo "installed: $(words $(lisp_files)) Lisp source/system/data files -> $(CL_SOURCE_INSTALL_DIR)/"
	@# Relative link so the tree stays relocatable. ASDF's default
	@# source-registry scans share/common-lisp/systems/ for .asd files,
	@# which is what makes (asdf:load-system "clautolisp") work with no
	@# per-user configuration.
	ln -sf "../source/$(SUBPROJECT_NAME)/$(SUBPROJECT_NAME).asd" \
	       "$(CL_SYSTEMS_INSTALL_DIR)/$(SUBPROJECT_NAME).asd"
	@echo "linked:    $(CL_SYSTEMS_INSTALL_DIR)/$(SUBPROJECT_NAME).asd"
	@# The conf.d fragment reaches Lisp images whose source-registry
	@# does not already cover $(PREFIX) — see the file's own header for
	@# the XDG_CONFIG_DIRS it needs, and for the user configurations
	@# that (deliberately) shadow it.
	install -d "$(CL_CONFD_INSTALL_DIR)"
	install -m 0644 "$(CL_CONFD_FILE)" "$(CL_CONFD_INSTALL_DIR)/$(CL_CONFD_NAME)"
	@echo "installed: $(CL_CONFD_FILE) -> $(CL_CONFD_INSTALL_DIR)/$(CL_CONFD_NAME)"

uninstall:  ## Remove the clautolisp install from $$PREFIX.
	rm -rf "$(CL_SOURCE_INSTALL_DIR)"
	rm -f "$(CL_SYSTEMS_INSTALL_DIR)/$(SUBPROJECT_NAME).asd"
	rm -f "$(CL_CONFD_INSTALL_DIR)/$(CL_CONFD_NAME)"
	rm -f "$(BIN_INSTALL_DIR)/clautolisp" "$(BIN_INSTALL_DIR)/read-autolisp" \
	      "$(BIN_INSTALL_DIR)/clautolisp-sbcl" "$(BIN_INSTALL_DIR)/clautolisp-ccl" \
	      "$(BIN_INSTALL_DIR)/read-autolisp-sbcl" "$(BIN_INSTALL_DIR)/read-autolisp-ccl" \
	      "$(BIN_INSTALL_DIR)/clautolisp-gui-qt"
	@# Remove .info entries from the dir node before deleting the files.
	@# Derived from the source .org list (the generated .info live under build/).
	@for f in $(INFO_FILES); do \
	  base="$$(basename "$$f")" ; \
	  "$(INSTALL_INFO)" --remove --info-dir="$(INFO_INSTALL_DIR)" "$$base" 2>/dev/null \
	    || true ; \
	  rm -f "$(INFO_INSTALL_DIR)/$$base" ; \
	done
	@for f in documentation/man/*.1; do \
	  if [ -f "$$f" ]; then rm -f "$(MAN_INSTALL_DIR)/$$(basename "$$f")" ; fi ; \
	done
	@# The rest of install-libraries: the native codec libs and the
	@# header both live in directories that are ours alone. (The two
	@# documents it installs go with $(DOC_INSTALL_DIR) below.)
	rm -rf "$(LIB_INSTALL_DIR)" "$(INCLUDE_INSTALL_DIR)"
	rm -rf "$(LIBEXEC_INSTALL_DIR)" "$(DOC_INSTALL_DIR)"
	rm -rf "$(EMACS_INSTALL_DIR)"
