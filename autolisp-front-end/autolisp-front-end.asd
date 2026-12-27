;;;; autolisp-front-end/autolisp-front-end.asd
;;;;
;;;; ASDF wrapper for the `alfe` (AutoLISP Front-End) subproject:
;;;; a Common Lisp rewrite of the historical bash `autolisp-script`
;;;; on top of the clautolisp/autolisp-* modules. See
;;;; documentation/alfe--specifications.org for the canonical spec
;;;; and ../issues/open/alfe.plan for the implementation plan.
;;;;
;;;; The system decomposition mirrors the alfe-skeleton.issue ticket:
;;;;
;;;;   autolisp-front-end                  aggregate, depends on every
;;;;                                       subsystem below
;;;;   autolisp-front-end/core             error / logging / workdir /
;;;;                                       backend interface / cli
;;;;   autolisp-front-end/backend-clautolisp  Phase 1, stub for now
;;;;   autolisp-front-end/file-protocol    Phase 2, stub for now
;;;;   autolisp-front-end/backend-bricscad Phase 3, stub for now
;;;;   autolisp-front-end/backend-autocad  Phase 3, stub for now
;;;;   autolisp-front-end/alfe-tool        the alfe executable build
;;;;   autolisp-front-end/tests            FiveAM tests (smoke + future)
;;;;
;;;; The Phase 2-3 stubs exist so the aggregate system loads cleanly
;;;; on a fresh checkout; later tickets fill them in.

(asdf:defsystem "autolisp-front-end"
  :description "alfe — single CLI front-end driving clautolisp (in-process or subprocess) and CAD-resident AutoLISP REPLs via a file-IPC protocol."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("autolisp-front-end/core"
               "autolisp-front-end/backend-clautolisp"
               "autolisp-front-end/file-protocol"
               "autolisp-front-end/backend-cad-common"
               "autolisp-front-end/backend-bricscad"
               "autolisp-front-end/backend-autocad")
  ;; Test-op on the aggregate delegates to the /tests system, which
  ;; carries the perform method that actually invokes run-all-tests.
  ;; Keep this side clean (no second :perform) so the suite isn't
  ;; double-executed.
  :in-order-to ((asdf:test-op
                 (asdf:test-op "autolisp-front-end/tests"))))

(asdf:defsystem "autolisp-front-end/core"
  :description "alfe core: error hierarchy, logging, workdir helpers, abstract backend protocol, CLI dispatch."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("clautolisp/autolisp-reader"
               "clautolisp/autolisp-runtime"
               "clautolisp/autolisp-builtins-core"
               "clautolisp/autolisp-cli"
               "clautolisp/autolisp-host"
               "clautolisp/cador"
               "clautolisp/autolisp-init-files"
               "cffi"
               "bordeaux-threads"       ; the run watchdog (backend.lisp)
               "uiop")
  :serial t
  :components
  ((:file "source/error")
   (:file "source/logging")
   ;; The dribble recorder is a leaf: it writes a file and knows nothing of
   ;; backends or the CLI, so it loads before both (alfe-dribble.issue).
   (:file "source/dribble")
   (:file "source/workdir")
   (:file "source/template")
   (:file "source/plugin")
   (:file "source/backend")
   (:file "source/backend-echo")
   (:file "source/cli")))

(asdf:defsystem "autolisp-front-end/backend-clautolisp"
  :description "alfe backend driving clautolisp in-process or as a subprocess."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("autolisp-front-end/core"
               ;; INSTALLATION-PREFIXES, *EXECUTABLE-PATHNAME-FUNCTION* and
               ;; HOST-OS: the installed clautolisp-sbcl is found from the
               ;; running alfe executable (alfe-installed-subprocess-binary-
               ;; not-discovered), with the same prefix logic as the assets.
               "autolisp-front-end/backend-cad-common"
               ;; Semantic parity with the standalone clautolisp program
               ;; (alfe-clautolisp-backend-semantic-parity.issue): the
               ;; in-process engine must carry every subsystem the
               ;; clautolisp-tool assembles that changes what a program
               ;; observes. Nothing below these two depends on them, so the
               ;; program that embeds the engine has to name them, exactly as
               ;; clautolisp/clautolisp-tool does:
               ;;  - the AutoLISP-to-CL compiler: without it every hook stays
               ;;    NIL and the default SPEED 2 silently interprets;
               ;;  - the DWG codec: without it --dwg FILE.dwg failed with
               ;;    "no reader codec registered for format :DWG" in the
               ;;    default --backend direct while --backend subprocess
               ;;    opened the drawing. The NATIVE library stays lazily
               ;;    loaded (ensure-shim-loaded runs at the first DWG
               ;;    conversion), so an alfe without libredwg still starts.
               "clautolisp/autolisp-compiler"
               "clautolisp/drawing-dwg"
               "clautolisp/autolisp-opendcl"
               ;;  - the clautolisp program itself, for its debugger run
               ;;    machinery: alfe shares the debugger options
               ;;    (--on-error, --on-interrupt, --on-quit, --debugger-ui,
               ;;    --aldb-listen, --aldb-stdio; debugger-public-interface-
               ;;    and-on-error.issue, pjb 2026-10-06) and the in-process
               ;;    engine starts the aldo session, its UIs and the aldb
               ;;    listener exactly as the program does. It brings usocket
               ;;    (the aldb TCP listener): a quicklisp dependency, loaded
               ;;    explicitly by the Makefile and check-spec-coverage.
               "clautolisp/clautolisp-tool"
               "trivial-gray-streams")
  :serial t
  :components
  ((:file "source/backend-clautolisp")
   (:file "source/clautolisp-option-contract")))

(asdf:defsystem "autolisp-front-end/file-protocol"
  :description "alfe file-IPC protocol driver shared by the CAD backends."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("autolisp-front-end/core"
               "bordeaux-threads")
  :serial t
  :components
  ((:file "source/file-protocol")))

(asdf:defsystem "autolisp-front-end/backend-cad-common"
  :description "Shared helpers for the CAD-driven alfe backends (OS detection, binary discovery, VBS/AppleScript escaping, the protocol-driven eval-plan loop)."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("autolisp-front-end/core"
               "autolisp-front-end/file-protocol"
               "babel")                 ; codepage->UTF-8 transcode of -Esource -l sources
  :serial t
  :components
  ((:file "source/empty-drawing")
   (:file "source/backend-cad-common")
   ;; The CAD-side runtime + bootstrap helpers are data files consumed
   ;; at run time (the backend stages them into the workdir). Declaring
   ;; them static-file keeps `make install` / `asdf:require-system`
   ;; aware of them for packaging and survives executable image dumps.
   (:static-file "source/runtime/autolisp-bootstrap.lsp")
   (:static-file "source/runtime/autolisp-remote-io.lsp")
   ;; empty.dwg is read AT COMPILE TIME into the image by
   ;; source/empty-drawing.lisp, so unlike the two above it is not needed
   ;; at run time -- but it IS needed to build, and declaring it keeps it
   ;; in the source distribution and makes the dependency visible.
   (:static-file "source/empty.dwg")))

(asdf:defsystem "autolisp-front-end/backend-bricscad"
  :description "alfe backend driving BricsCAD via the file-IPC protocol."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("autolisp-front-end/core"
               "autolisp-front-end/file-protocol"
               "autolisp-front-end/backend-cad-common")
  :serial t
  :components
  ((:file "source/backend-bricscad")))

(asdf:defsystem "autolisp-front-end/backend-autocad"
  :description "alfe backend driving AutoCAD via the file-IPC protocol."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("autolisp-front-end/core"
               "autolisp-front-end/file-protocol"
               "autolisp-front-end/backend-cad-common")
  :serial t
  :components
  ((:file "source/backend-autocad")
   (:file "source/backend-autocad-trustedpaths")))

(asdf:defsystem "autolisp-front-end/conformance"
  :description "alfe scenario corpus runner — drives declarative .sexp scenarios through alfe.cli:run and compares captured streams against expectations."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("autolisp-front-end")
  :serial t
  :components
  ((:file "source/conformance")))

(asdf:defsystem "autolisp-front-end/tool-run-alfe-conformance"
  :description "Standalone CLI wrapper around alfe.conformance; what `make -C autolisp-front-end conformance` invokes."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("autolisp-front-end/conformance")
  :serial t
  :components
  ((:file "tools/run-alfe-conformance/source/main")
   (:file "tools/run-alfe-conformance/source/version")))

(asdf:defsystem "autolisp-front-end/alfe-tool"
  :description "Standalone alfe executable built on top of the front-end core."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("autolisp-front-end")
  :serial t
  :components
  ((:file "tools/alfe/source/package")
   (:file "tools/alfe/source/version")
   (:file "tools/alfe/source/main")))

(asdf:defsystem "autolisp-front-end/tests"
  :description "FiveAM tests for the alfe front-end (smoke + per-ticket suites)."
  :author "Pascal J. Bourguignon"
  :license "AGPL-3.0"
  :depends-on ("autolisp-front-end"
               "autolisp-front-end/conformance"
               "fiveam" "bordeaux-threads")
  :serial t
  :components
  ((:file "tests/package")
   (:file "tests/test-harness")
   (:file "tests/smoke-tests")
   (:file "tests/backend-tests")
   (:file "tests/cli-tests")
   (:file "tests/backend-clautolisp-tests")
   (:file "tests/dribble-tests")
   (:file "tests/file-protocol-tests")
   (:file "tests/backend-cad-tests")
   (:file "tests/detached-tests")
   (:file "tests/console-flood-tests")
   (:file "tests/trustedpaths-tests")
   (:file "tests/empty-drawing-tests")
   (:file "tests/conformance-tests")
   (:file "tests/plugin-tests")
   (:file "tests/plugin-shipped-tests")
   (:file "tests/run"))
  :perform (asdf:test-op (op system)
                         (declare (ignore op system))
                         (uiop:symbol-call :autolisp-front-end.tests
                                           :run-all-tests)))
