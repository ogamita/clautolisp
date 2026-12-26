(in-package #:clautolisp.autolisp-cli)

;;;; Translate a parsed CLI-OPTIONS into a list of *AUTOLISP-…*
;;;; variable bindings, then install them into a runtime context
;;;; before the first user action runs. See
;;;; issues/closed/transmit-options.issue for the variable contract.
;;;;
;;;; The bindings list shape is ((NAME-STRING VALUE) …). Each tool
;;;; builds it via CLI-OPTIONS->TRANSMIT-BINDINGS (passing its
;;;; backend identity + the rendered --help text) and feeds the
;;;; result to INSTALL-TRANSMIT-VARIABLES.

(defun autolisp-bool (truth-value)
  "Return the AutoLISP T symbol when TRUTH-VALUE is true, nil otherwise."
  (and truth-value (intern-autolisp-symbol "T")))

(defun autolisp-string-or-nil (string-value)
  "Wrap STRING-VALUE in an autolisp-string when non-empty; nil otherwise."
  (and string-value (stringp string-value) (plusp (length string-value))
       (make-autolisp-string string-value)))

(defun dialect-name-symbol-keyword (dialect-keyword)
  "Render the dialect keyword as the AutoLISP symbol shown in
*AUTOLISP-DIALECT*: STRICT, AUTOCAD-2026, BRICSCAD-V26, CLAUTOLISP."
  (and dialect-keyword
       (intern-autolisp-symbol (symbol-name dialect-keyword))))

(defun host-name-symbol-keyword (host-keyword)
  "Render the host keyword as the AutoLISP symbol shown in
*AUTOLISP-HOST*: CADOR, CADTUI, NIHIL, or nil."
  (and host-keyword
       (intern-autolisp-symbol (symbol-name host-keyword))))

(defun actions-to-autolisp-list (actions)
  "Render the queued ACTIONS — each a (:KIND . PAYLOAD) cons — as
the AutoLISP list shown in *AUTOLISP-ACTIONS*:
  (:FILE . PATH)        → (load \"PATH\")
  (:EXPRESSION . TEXT)  → (eval \"TEXT\")
  (:INTERACTIVE . T)    → (interactive T)
  (:MAIN . FN)          → (main \"FN\")
  (:QUIT . T)           → (quit T)
The symbols and strings are AutoLISP-runtime values; the list is a
plain CL cons chain."
  (loop for action in actions
        for kind = (car action)
        for payload = (cdr action)
        collect (ecase kind
                  (:file
                   (list (intern-autolisp-symbol "LOAD")
                         (make-autolisp-string (string payload))))
                  (:expression
                   (list (intern-autolisp-symbol "EVAL")
                         (make-autolisp-string payload)))
                  (:interactive
                   (list (intern-autolisp-symbol "INTERACTIVE")
                         (intern-autolisp-symbol "T")))
                  (:main
                   (list (intern-autolisp-symbol "MAIN")
                         (make-autolisp-string (string payload))))
                  (:quit
                   (list (intern-autolisp-symbol "QUIT")
                         (intern-autolisp-symbol "T"))))))

(defun cli-options->transmit-bindings (options
                                       &key (backend "CLAUTOLISP")
                                            (frontend "CLAUTOLISP")
                                            usage-text version-text)
  "Return the ((NAME-STRING VALUE) …) list of *AUTOLISP-…* bindings
implied by OPTIONS.

BACKEND is the *engine* identity published as *AUTOLISP-BACKEND* —
the AutoLISP runtime actually doing the work. One of \"CLAUTOLISP\",
\"BRICSCAD\", \"AUTOCAD\". When the clautolisp tool runs directly,
backend = \"CLAUTOLISP\"; when alfe drives an engine, backend is the
selected backend (clautolisp / bricscad / autocad).

FRONTEND is the *tool* identity published as *AUTOLISP-FRONTEND* —
the user-facing executable. \"CLAUTOLISP\" when clautolisp is the
entry point, \"ALFE\" when alfe is. User code branches on this to
detect which CLI surface it runs under, independently of which
engine answers.

USAGE-TEXT is the --help string published as *AUTOLISP-HELP*; pass
nil to publish nil. VERSION-TEXT becomes *AUTOLISP-VERSION* —
required.

*AUTOLISP-VERSION* is the FIRST entry per transmit-options.issue's
remote table convention, so a downstream emit-as-setq-list run-
common.lsp consumer can show the version before any other CLI-
derived value."
  (declare (type cli-options options))
  (list
   ;; *AUTOLISP-VERSION* must come first — transmit-options.issue's
   ;; remote-forwarding table.
   (list "*AUTOLISP-VERSION*"
         (make-autolisp-string (or version-text "0.0.0")))
   ;; A caller may pass an explicit NIL (e.g. alfe's wrapper leaves
   ;; :backend unset when the builder is exercised in isolation), which
   ;; would make INTERN-AUTOLISP-SYMBOL choke on a NIL name. Fall back to
   ;; the documented "CLAUTOLISP" default so the builder is safely
   ;; callable outside the full run path.
   (list "*AUTOLISP-FRONTEND*"           (intern-autolisp-symbol (or frontend "CLAUTOLISP")))
   (list "*AUTOLISP-BACKEND*"            (intern-autolisp-symbol (or backend "CLAUTOLISP")))
   (list "*AUTOLISP-DIALECT*"
         (dialect-name-symbol-keyword (cli-options-dialect options)))
   (list "*AUTOLISP-HOST*"
         (host-name-symbol-keyword (cli-options-host options)))
   (list "*AUTOLISP-MODE*"
         (and (cli-options-mode options)
              (intern-autolisp-symbol (symbol-name (cli-options-mode options)))))
   (list "*AUTOLISP-PROCESS*"
         (and (cli-options-backend-variant options)
              (intern-autolisp-symbol
               (symbol-name (cli-options-backend-variant options)))))
   (list "*AUTOLISP-MOCK-INPUT*"
         (autolisp-string-or-nil (cli-options-mock-input options)))
   (list "*AUTOLISP-GUI-COMMAND*"
         (autolisp-string-or-nil (cli-options-gui options)))
   (list "*AUTOLISP-TRACE*"
         (autolisp-bool (cli-options-trace-p options)))
   ;; *AUTOLISP-FILE-ENCODING* and *AUTOLISP-TERMINAL-ENCODING*
   ;; are never NIL — encoding.issue rule. The two-tier resolve
   ;; consults explicit -e/-E then the host locale. The launch-
   ;; chain spec answer ("US-ASCII when nothing resolves") applies
   ;; to *SYSCODEPAGE* — not to *AUTOLISP-FILE-ENCODING*. Pinning
   ;; *AUTOLISP-FILE-ENCODING* to "US-ASCII" in the no-locale case
   ;; would break LOAD of init files with non-ASCII bytes (e.g.
   ;; UTF-8 content under a runner with LC_ALL unset). The empty-
   ;; string degenerate value lets LOOKUP-AUTOLISP-FILE-ENCODING
   ;; fall through to the dialect default — the 1.0.72 precedence
   ;; chain's documented intent.
   (list "*AUTOLISP-FILE-ENCODING*"
         (make-autolisp-string
          (or (and (cli-options-load-encoding options)
                   (canonical-encoding-name (cli-options-load-encoding options)))
              (resolve-locale-encoding-name)
              "")))
   ;; The EXPLICITLY-requested source encoding (-Esource / -e) only — empty
   ;; when the user did not ask. Distinct from *AUTOLISP-FILE-ENCODING* above,
   ;; which also folds in the host locale. The CAD-side native (load) shim
   ;; (G3) consults THIS, so an un-configured load keeps the CAD's own default
   ;; decode; only an explicit -Esource makes the CAD `open' honour it.
   (list "*AUTOLISP-CAD-LOAD-ENCODING*"
         (make-autolisp-string
          (if (cli-options-load-encoding options)
              (canonical-encoding-name (cli-options-load-encoding options))
              "")))
   ;; The `file' situation (-Efile[-read|-write]): what OPEN uses when the
   ;; program names no encoding -- empty when not given (then OPEN keeps
   ;; *AUTOLISP-FILE-ENCODING* / the dialect default).
   (list "*AUTOLISP-FILE-READ-ENCODING*"
         (make-autolisp-string (or (cli-situation-encoding options "file" "read") "")))
   (list "*AUTOLISP-FILE-WRITE-ENCODING*"
         (make-autolisp-string (or (cli-situation-encoding options "file" "write") "")))
   ;; The encoding replacement (-Ereplacement-out, -Efile-write-replacement,
   ;; -Eterminal-out-replacement): what a write puts in place of a character
   ;; the encoding cannot hold -- nil when not given (then the dialect's
   ;; default; encoding-replacement-character-option).
   (list "*AUTOLISP-ENCODING-REPLACEMENT-OUT*"
         (autolisp-string-or-nil (cli-encoding-replacement-explicit options "all")))
   (list "*AUTOLISP-FILE-WRITE-ENCODING-REPLACEMENT*"
         (autolisp-string-or-nil (cli-encoding-replacement-explicit options "file/write")))
   (list "*AUTOLISP-TERMINAL-ENCODING-REPLACEMENT*"
         (autolisp-string-or-nil (cli-encoding-replacement-explicit options "terminal/out")))
   ;; -Ereplacement-in: what a read makes of bytes its encoding cannot
   ;; decode -- nil when not given (then CLAUTOLISPENCODINGREPLACEMENTIN, then
   ;; error; encoding-replacement-in-option).
   (list "*AUTOLISP-ENCODING-REPLACEMENT-IN*"
         (autolisp-string-or-nil (cli-encoding-replacement-explicit options "in")))
   ;; --portability-warning-mode warn|error: overrides the dialect's default
   ;; portability-warning mode -- nil when not given (then the dialect's own:
   ;; strict => error, every other dialect => warn; section-7 rework slice 2b).
   ;; The engine reads the string via %parse-portability-warning-mode.
   (list "*AUTOLISP-PORTABILITY-WARNING-MODE*"
         (autolisp-string-or-nil
          (let ((mode (cli-options-portability-warning-mode options)))
            (and mode (string-downcase (symbol-name mode))))))
   ;; The `log' situation (-Elog): the encoding of the command-history log
   ;; file (cador command-log.lisp) -- empty when not given (then the
   ;; product's: windows-1252 for AutoCAD, UTF-8 otherwise).
   (list "*AUTOLISP-LOG-ENCODING*"
         (make-autolisp-string (or (cli-situation-encoding options "log" nil) "")))
   (list "*AUTOLISP-TERMINAL-ENCODING*"
         (make-autolisp-string
          (resolve-effective-encoding (cli-options-io-encoding options))))
   (list "*AUTOLISP-NO-INIT*"
         (autolisp-bool (cli-options-no-init-p options)))
   (list "*AUTOLISP-NO-COLOR*"
         (autolisp-bool (cli-options-no-color-p options)))
   (list "*AUTOLISP-VERBOSE*"
         (autolisp-bool (eq :verbose (cli-options-verbosity options))))
   (list "*AUTOLISP-DEBUG*"
         (autolisp-bool (eq :debug (cli-options-verbosity options))))
   (list "*AUTOLISP-QUIET*"
         (autolisp-bool (eq :warn (cli-options-verbosity options))))
   (list "*AUTOLISP-WILL-QUIT*"
         (autolisp-bool (cli-options-quit-p options)))
   (list "*AUTOLISP-MAIN*"
         (and (cli-options-main options)
              (intern-autolisp-symbol (string-upcase (cli-options-main options)))))
   (list "*AUTOLISP-DRAWING*"
         (autolisp-string-or-nil (cli-options-dwg options)))
   ;; One symbol per ACTIVE plug-in, in activation order: (EPURE) for
   ;; --epure. The plug-ins themselves are alfe's (alfe.plugin); this
   ;; library only carries their names.
   (list "*AUTOLISP-PLUGIN-OPTIONS*"
         (mapcar (lambda (name)
                   (intern-autolisp-symbol (string-upcase name)))
                 (cli-options-plugins-active options)))
   (list "*AUTOLISP-WORKDIR*"
         (autolisp-string-or-nil (cli-options-workdir options)))
   (list "*AUTOLISP-KEEP-WORKDIR*"
         (autolisp-bool (cli-options-keep-workdir-p options)))
   (list "*AUTOLISP-TIMEOUT*"
         (cli-options-timeout options))   ; integer or nil
   (list "*AUTOLISP-DRY-RUN*"
         (autolisp-bool (cli-options-dry-run-p options)))
   (list "*AUTOLISP-ACTIONS*"
         (actions-to-autolisp-list (cli-options-actions options)))
   (list "*AUTOLISP-INTERACTIVE*" nil) ; dynamically T during REPL
   (list "*AUTOLISP-LOAD-PATHNAME*" nil) ; dynamically set during -l
   (list "*AUTOLISP-EXPRESSION*" nil)    ; dynamically set during -x
   (list "*AUTOLISP-HELP*"
         (autolisp-string-or-nil (or usage-text "")))))

(defun %autolisp-string->plain (value)
  "If VALUE is an autolisp-string, return its underlying CL string;
otherwise nil. Helper used during install-transmit-variables to
mirror selected bindings into host-side sysvars."
  (when (and value
             (typep value 'clautolisp.autolisp-runtime:autolisp-string))
    (clautolisp.autolisp-runtime:autolisp-string-value value)))

(defun apply-launch-codepage-to-sysvars (context encoding-string)
  "Push the launch-resolved file encoding into the host's SYSCODEPAGE
and DWGCODEPAGE system variables. Both are documented as read-only,
so this goes through HOST-SET-DERIVED-SYSVAR which bypasses the
cell's read-only flag for the launch-time init step.

Without this, SYSCODEPAGE / DWGCODEPAGE return the catalogue's \"\"
placeholder — the bug spelled out at the top of
issues/closed/encoding-dispatch.issue.

ENCODING-STRING is the value bound to *AUTOLISP-FILE-ENCODING*. An
empty value (the degenerate launch-chain fallback when -e is
absent and the locale env vars are all unset) maps to the spec's
US-ASCII placeholder for SYSCODEPAGE/DWGCODEPAGE — the global
itself stays empty so LOAD's precedence chain can fall through to
the dialect default rather than pinning every source-file LOAD to
strict ASCII.

DWGCODEPAGE defaults to SYSCODEPAGE; when a drawing is later loaded
that carries its own codepage, the host backend overrides
DWGCODEPAGE via HOST-SET-DERIVED-SYSVAR again."
  (when context
    (let* ((effective (if (and encoding-string (plusp (length encoding-string)))
                          encoding-string
                          "US-ASCII"))
           (host
            (clautolisp.autolisp-runtime:current-evaluation-host context)))
      (when host
        (clautolisp.autolisp-host:host-set-derived-sysvar
         host "SYSCODEPAGE" effective)
        (clautolisp.autolisp-host:host-set-derived-sysvar
         host "DWGCODEPAGE" effective)))))

;;; --- TEMPPREFIX: the folder for temporary files -------------------
;;;
;;; On a real CAD, TEMPPREFIX is a registry-backed preference (the
;;; "Temporary Drawing File Location"). clautolisp's mock host inherits
;;; the AutoCAD-generated sysvar catalogue, where TEMPPREFIX is a
;;; host-derived stand-in ("") — so `(getvar "TEMPPREFIX")` came back
;;; EMPTY, which breaks portable code that builds temp paths from it.
;;;
;;; Resolution order at launch (mirrors a real host's preference load):
;;;   1. the value already stored in the vl-registry, else
;;;   2. the TMPDIR environment variable (TEMP / TMP on Windows), else
;;;   3. the platform default ("/tmp/" on Unix, "C:/Temp/" on Windows).
;;; A value resolved from the environment or the default is written back
;;; to the registry, so it persists like a real preference. Only the
;;; clautolisp engine reaches this path (real CAD backends never call
;;; INSTALL-TRANSMIT-VARIABLES), so a genuine CAD's TEMPPREFIX is untouched.

(defparameter +tempprefix-registry-key+
  "HKEY_CURRENT_USER\\Software\\clautolisp\\Preferences"
  "vl-registry key under which the resolved TEMPPREFIX preference is
stored / retrieved by the clautolisp engine at launch.")

(defparameter +tempprefix-registry-value+ "TempPrefix"
  "The value-name of the TEMPPREFIX preference within
+TEMPPREFIX-REGISTRY-KEY+.")

(defun %platform-temp-default ()
  "The factory TEMPPREFIX when neither the registry nor the environment
supplies one."
  #+(or win32 windows mswindows os-windows) "C:/Temp/"
  #-(or win32 windows mswindows os-windows) "/tmp/")

(defun %environment-temp-dir ()
  "The temp directory named by the environment, or NIL: TMPDIR on Unix,
TEMP then TMP on Windows (all three are checked so a mixed shell still
resolves)."
  (loop for var in '("TMPDIR" "TEMP" "TMP")
        for val = (ignore-errors (uiop:getenv var))
        when (and val (plusp (length val))) return val))

(defun %normalize-temp-prefix (path)
  "Canonicalise PATH to a forward-slash directory ending in a slash, so
concatenating a bare file name yields a valid path on every platform."
  (let ((p (substitute #\/ #\\ path)))
    (if (and (plusp (length p)) (char= #\/ (char p (1- (length p)))))
        p
        (concatenate 'string p "/"))))

(defun apply-tempprefix-default (context)
  "Populate the host's TEMPPREFIX sysvar at launch from the registry, the
environment, or the platform default (in that order), persisting a
freshly-resolved value to the registry. See the commentary above."
  (when context
    (let ((host (clautolisp.autolisp-runtime:current-evaluation-host context)))
      (when host
        (let* ((stored (ignore-errors
                        (clautolisp.autolisp-host:host-registry-read
                         host +tempprefix-registry-key+
                         +tempprefix-registry-value+)))
               (have-stored (and stored (plusp (length stored))))
               (value (%normalize-temp-prefix
                       (cond (have-stored stored)
                             ((%environment-temp-dir))
                             (t (%platform-temp-default))))))
          (unless have-stored
            (ignore-errors
             (clautolisp.autolisp-host:host-registry-write
              host +tempprefix-registry-key+
              +tempprefix-registry-value+ value)))
          (clautolisp.autolisp-host:host-set-derived-sysvar
           host "TEMPPREFIX" value))))))

(defun launch-program-name (frontend-name)
  "Return the value to publish as the PROGRAM sysvar (the AutoLISP/
AutoCAD `(getvar \"PROGRAM\")` slot = the running application).

FRONTEND-NAME is the *AUTOLISP-FRONTEND* identity (\"CLAUTOLISP\" /
\"ALFE\"), the user-facing executable — that is precisely what PROGRAM
should report, and unlike argv[0] it survives image dumping. Downcased
to \"clautolisp\" / \"alfe\". Falls back to argv0's basename, then to
\"clautolisp\", if no frontend identity was transmitted."
  (or (and frontend-name (stringp frontend-name) (plusp (length frontend-name))
           (string-downcase frontend-name))
      (let ((argv0 (ignore-errors (uiop:argv0))))
        (and argv0 (stringp argv0) (plusp (length argv0))
             (let ((p (ignore-errors (pathname argv0))))
               (and p (pathname-name p)))))
      "clautolisp"))

(defun apply-clautolisp-host-identity (context version-string frontend-name)
  "Stamp the clautolisp engine's identity onto the host sysvars that
report which CAD program is running, so user code (e.g. a portability
layer) can tell it is running on clautolisp rather than BricsCAD.

The mock host's sysvar catalogue is generated from BricsCAD data, so
PROGRAM / VENDORNAME / PLATFORM / ACADVER would otherwise masquerade
as Bricsys (\"reports BRICSCAD from clautolisp\"). Set once at launch
through HOST-SET-DERIVED-SYSVAR, which bypasses the read-only flag and
silently no-ops on hosts (or sysvar subsets) that lack the cell.

Reached only by the clautolisp engine: alfe's bricscad/autocad
backends drive a real CAD and never call INSTALL-TRANSMIT-VARIABLES on
a local context, so this never clobbers a genuine CAD's identity.
See issues/closed/clautolisp-mock-host-getvar.issue."
  (when context
    (let ((host (clautolisp.autolisp-runtime:current-evaluation-host context)))
      (when host
        (clautolisp.autolisp-host:host-set-derived-sysvar
         host "PROGRAM" (launch-program-name frontend-name))
        (clautolisp.autolisp-host:host-set-derived-sysvar
         host "PRODUCT" "clautolisp")
        (clautolisp.autolisp-host:host-set-derived-sysvar
         host "VENDORNAME" "clautolisp")
        (clautolisp.autolisp-host:host-set-derived-sysvar
         host "PLATFORM" "clautolisp")
        (when (and version-string (plusp (length version-string)))
          (clautolisp.autolisp-host:host-set-derived-sysvar
           host "ACADVER" version-string))))))

;;; --- vendor identity under a CAD dialect ----------------------------
;;;
;;; pjb DECISION 2026-12-09 (host-identity-sysvars-under-cad-dialects):
;;; under --dialect autocad-* / bricscad-*, PLATFORM, ACADVER, PROGRAM,
;;; PRODUCT, VENDORNAME, SYSCODEPAGE and DWGCODEPAGE take the selected
;;; product's values -- vendor code (AutoCAD's 3d.lsp, 3darray.lsp,
;;; mvsetup.lsp) checks them and (exit)s on an unknown program. Code that
;;; must know it runs on clautolisp tests the *AUTOLISP-...* variables
;;; instead. strict / clautolisp / lax keep the clautolisp identity
;;; (APPLY-CLAUTOLISP-HOST-IDENTITY).
;;;
;;; Measured 2026-12-09 (alfe probes):
;;;   BricsCAD V26 macOS (26.2.7, thalassa): PLATFORM "Mac OS X Version 26.5
;;;     (x86_64)", ACADVER "26.0 BricsCAD", PROGRAM "BRICSCAD", PRODUCT
;;;     "BricsCAD", SYSCODEPAGE "MAC_ROMAN", DWGCODEPAGE "ANSI_1252".
;;;   BricsCAD V25 Windows (25.2.05, pfenny): PLATFORM "Microsoft Windows NT
;;;     Version 10.0 (x64)", ACADVER "25.0 BricsCAD", both codepages
;;;     "ANSI_1252".
;;;   AutoCAD 2022 Windows (24.1, pfenny): the same PLATFORM, ACADVER
;;;     "24.1s (LMS Tech)" (acad.exe; AcCoreConsole: "24.1"), PROGRAM
;;;     "acad", PRODUCT "AutoCAD", both codepages "ANSI_1252".
;;; NOT measured, by analogy: AutoCAD for Mac (the BricsCAD macOS PLATFORM
;;; form, ACADVER the bare release number as its About box gives it --
;;; 2026 = 25.1, 2027 = 26.0 -- PROGRAM "acad"), BricsCAD Linux (PLATFORM
;;; "Linux (x86_64)", ANSI_1252), and every other AutoCAD year (the
;;; ACADVER release numbers Autodesk documents per year).

(defparameter *autocad-release-numbers*
  '((2013 . "19.0") (2014 . "19.1") (2015 . "20.0") (2016 . "20.1")
    (2017 . "21.0") (2018 . "22.0") (2019 . "23.0") (2020 . "23.1")
    (2021 . "24.0") (2022 . "24.1") (2023 . "24.2") (2024 . "24.3")
    (2025 . "25.0") (2026 . "25.1") (2027 . "26.0"))
  "AutoCAD year -> the release number ACADVER starts with.")

(defun %platform-sysvar-value (platform)
  (ecase platform
    (:windows "Microsoft Windows NT Version 10.0 (x64)")
    (:macos "Mac OS X Version 26.5 (x86_64)")
    (:linux "Linux (x86_64)")))

(defun dialect-host-identity (dialect-keyword)
  "The vendor identity sysvars (an alist NAME -> VALUE) DIALECT-KEYWORD's
product reports, or NIL for a dialect without a product (strict,
clautolisp, lax), which keeps the clautolisp identity."
  (let* ((dialect (ignore-errors
                   (clautolisp.autolisp-reader:find-autolisp-dialect dialect-keyword)))
         (product (and dialect (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))
         (platform (and dialect (or (clautolisp.autolisp-reader:autolisp-dialect-platform dialect)
                                    :windows)))
         (version (and dialect (clautolisp.autolisp-reader:autolisp-dialect-version dialect))))
    (case product
      (:bricscad
       (list (cons "PLATFORM" (%platform-sysvar-value platform))
             (cons "ACADVER" (format nil "~D.0 BricsCAD" (or version 26)))
             (cons "PROGRAM" "BRICSCAD")
             (cons "PRODUCT" "BricsCAD")
             (cons "VENDORNAME" "Bricsys")
             (cons "SYSCODEPAGE" (if (eq platform :macos) "MAC_ROMAN" "ANSI_1252"))
             (cons "DWGCODEPAGE" "ANSI_1252")))
      (:autocad
       (let ((release (or (cdr (assoc version *autocad-release-numbers*)) "25.1")))
         (list (cons "PLATFORM" (%platform-sysvar-value platform))
               (cons "ACADVER" (if (eq platform :macos)
                                   release
                                   (format nil "~As (LMS Tech)" release)))
               (cons "PROGRAM" "acad")
               (cons "PRODUCT" "AutoCAD")
               (cons "VENDORNAME" "Autodesk")
               (cons "SYSCODEPAGE" (if (eq platform :macos) "MAC_ROMAN" "ANSI_1252"))
               (cons "DWGCODEPAGE" "ANSI_1252"))))
      (t nil))))

(defun apply-dialect-host-identity (host dialect-keyword)
  "Stamp DIALECT-KEYWORD's vendor identity (DIALECT-HOST-IDENTITY) on HOST,
when it has one."
  (when host
    (loop for (name . value) in (dialect-host-identity dialect-keyword)
          do (clautolisp.autolisp-host:host-set-derived-sysvar host name value))))

(defun install-transmit-variables (context bindings)
  "Intern each binding's name as an AutoLISP symbol and set it to
the binding's value in CONTEXT. Called once, before the first user
action runs (init files included), so init files can branch on
the values.

Side effects:
- when the *AUTOLISP-FILE-ENCODING* binding is seen, the same value
  is also pushed into the host's SYSCODEPAGE and DWGCODEPAGE sysvars
  via APPLY-LAUNCH-CODEPAGE-TO-SYSVARS, fixing the historical empty-
  string default for those sysvars;
- the clautolisp engine identity (PROGRAM / VENDORNAME / PLATFORM /
  ACADVER) is stamped onto the host via APPLY-CLAUTOLISP-HOST-IDENTITY
  so a clautolisp host stops reporting itself as BricsCAD;
- the TEMPPREFIX sysvar is resolved (registry -> TMPDIR/TEMP -> platform
  default) and stamped via APPLY-TEMPPREFIX-DEFAULT, replacing the
  generated catalogue's empty host-derived stand-in;
- the dialect-dependent SECURELOAD / TRUSTEDPATHS defaults (and the
  clautolisp-only trust sysvars) are stamped via
  APPLY-DIALECT-TRUST-DEFAULTS so each dialect launches with its own
  secure-load posture (spec clautolisp-secureload-trust-model)."
  (dolist (binding bindings)
    (let ((name (first binding))
          (value (second binding)))
      ;; *AUTOLISP-PORTABILITY-WARNING-MODE* must stay UNBOUND when the
      ;; option/env was not given: section-7 slice 3b makes a BOUND nil mean
      ;; :disable (the single off-switch replacing *AUTOLISP-WARN-OUT-OF-DIALECT*),
      ;; so binding it to nil here would silence every portability diagnostic
      ;; on a plain launch. The override consults boundp; leaving it unset lets
      ;; the dialect's own default stand (strict => error, else warn). An
      ;; explicit --portability-warning-mode disable transmits the string
      ;; "disable", not nil, and is set normally.
      (unless (and (string= name "*AUTOLISP-PORTABILITY-WARNING-MODE*")
                   (null value))
        (set-variable (intern-autolisp-symbol name) value context))
      (when (string= name "*AUTOLISP-FILE-ENCODING*")
        (apply-launch-codepage-to-sysvars
         context (%autolisp-string->plain value)))))
  (let ((version (let ((entry (assoc "*AUTOLISP-VERSION*" bindings
                                     :test #'string=)))
                   (and entry (%autolisp-string->plain (second entry)))))
        (frontend (let ((entry (assoc "*AUTOLISP-FRONTEND*" bindings
                                      :test #'string=)))
                    (when (and entry (second entry))
                      (clautolisp.autolisp-runtime:autolisp-symbol-name
                       (second entry))))))
    (apply-clautolisp-host-identity context version frontend)
    (apply-tempprefix-default context)
    ;; The base snapshot must be taken BEFORE the two overlays below,
    ;; because it is the dialect-INDEPENDENT table they are applied on
    ;; top of, and the one a later dialect switch rebuilds from. A
    ;; dialect overlay removes cells; nothing can un-remove them except
    ;; starting again from a table that still had them
    ;; (sysvar-table-ignores-runtime-dialect-change.issue).
    (install-runtime-dialect-sysvar-tracking
     context (transmit-dialect-keyword bindings))
    (apply-dialect-trust-defaults context (transmit-dialect-keyword bindings))
    (apply-dialect-sysvar-defaults context (transmit-dialect-keyword bindings))
    (apply-persisted-lispsys context bindings)
    (apply-command-log-preferences context)))

(defun apply-command-log-preferences (context)
  "The saved LOGFILEMODE / LOGFILEPATH of the active product, or the defaults
(0, $XDG_STATE_HOME/clautolisp/logs/), on a cador host."
  (when context
    (let ((host (clautolisp.autolisp-runtime:current-evaluation-host context)))
      (when (typep host 'clautolisp.cador:cador)
        (clautolisp.cador:apply-command-log-preferences host)))))

;;; --- LISPSYS: persisted, read at launch, the AutoCAD source default -------
;;; Spec, "LISPSYS governs the AutoCAD source default (2021 and later)" and
;;; "clautolisp: LISPSYS, persisted and read at launch" (pjb 2026-10-04: "a
;;; new autocad installation will have LISPSYS=1; the users typically set it
;;; [to 0] when they have windows-1252 code bases ... we must read back the
;;; LISPSYS setting from persistent memory (the registry)").

(defun %lispsys-launch-value (host dialect)
  "The LISPSYS saved for DIALECT's product, as 0 / 1 / 2, or NIL."
  (let* ((stored (ignore-errors
                  (clautolisp.autolisp-host:host-registry-read
                   host (clautolisp.autolisp-builtins-core::lispsys-registry-key dialect) "LISPSYS")))
         (n (and (stringp stored) (ignore-errors (parse-integer stored)))))
    (and (member n '(0 1 2)) n)))

(defun %autocad-default-file-encoding (version lispsys)
  "The AutoCAD source / file-READ default: before 2021 the ANSI code page;
from 2021 the one LISPSYS selects (0: ANSI, 1 / 2: UTF-8). OPEN's default
WRITE is windows-1252 at every level (measured on AutoCAD 2022, E1 job
16980926802); OPEN-DEFAULT-EXTERNAL-FORMAT applies that, not this."
  (if (or (not (integerp version)) (< version 2021) (eql lispsys 0))
      "WINDOWS-1252"
      "UTF-8"))

(defun apply-persisted-lispsys-value (host dialect)
  "Lay the LISPSYS saved for DIALECT's product onto HOST's sysvar table.
Returns the value, or NIL when none is saved."
  (let ((saved (and host (%lispsys-launch-value host dialect))))
    (when saved
      (clautolisp.autolisp-host:host-set-derived-sysvar host "LISPSYS" saved))
    saved))

(defun apply-persisted-lispsys (context bindings)
  "Install the persisted LISPSYS (when one is saved for this product) and,
under the AutoCAD dialects with no explicit -Esource / -e, make the
encoding it selects the session's default for LOAD and OPEN's reads -- ahead
of the POSIX locale, which AutoCAD does not consult. (OPEN's default write
stays windows-1252 whatever LISPSYS says: OPEN-DEFAULT-EXTERNAL-FORMAT.)"
  (when context
    (let ((host (clautolisp.autolisp-runtime:current-evaluation-host context))
          (dialect (ignore-errors (clautolisp.autolisp-reader:find-autolisp-dialect
                                   (transmit-dialect-keyword bindings)))))
      (when host
        (let ((saved (apply-persisted-lispsys-value host dialect)))
          (let ((explicit (let ((entry (assoc "*AUTOLISP-CAD-LOAD-ENCODING*" bindings
                                              :test #'string=)))
                            (and entry (plusp (length (%autolisp-string->plain (second entry)))))))
                (product (and dialect (ignore-errors
                                       (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))))
            (when (and (eq product :autocad) (not explicit))
              (let* ((version (ignore-errors
                               (clautolisp.autolisp-reader:autolisp-dialect-version dialect)))
                     (lispsys (or saved
                                  (let ((v (ignore-errors
                                            (clautolisp.autolisp-host:host-getvar host "LISPSYS"))))
                                    (and (integerp v) v))
                                  1))
                     (encoding (%autocad-default-file-encoding version lispsys)))
                ;; The source / file default only: SYSCODEPAGE is the
                ;; operating system's code page, which LISPSYS does not change.
                (set-variable (intern-autolisp-symbol "*AUTOLISP-FILE-ENCODING*")
                              (make-autolisp-string encoding) context)))))))))

(defun install-runtime-dialect-sysvar-tracking (context dialect-keyword)
  "Make the host's sysvar table follow `(setq *AUTOLISP-DIALECT* …)'.

This layer is the only one that can see BOTH dialect-dependent sysvar
overlays — the trust overlay in autolisp-builtins-core and the bricscad
existence overlay in cador — so it is the one that hands the runtime a
closure re-applying both. Everything else about the mechanism lives with
the controller in autolisp-builtins-core/source/secureload.lisp."
  (when context
    (let ((host (clautolisp.autolisp-runtime:current-evaluation-host context)))
      (when host
        (clautolisp.autolisp-builtins-core:install-sysvar-dialect-controller
         host dialect-keyword
         (lambda (host dialect-keyword)
           (clautolisp.autolisp-builtins-core:apply-dialect-trust-sysvar-defaults
            host dialect-keyword)
           (when (eq (clautolisp.autolisp-reader:autolisp-dialect-template-name
                      dialect-keyword)
                     :bricscad-v26)
             (clautolisp.cador:apply-bricscad-dialect-sysvars host))
           ;; The replay starts from a snapshot taken before the overlays:
           ;; the persisted LISPSYS has to be laid on again, for the new
           ;; dialect's product.
           (apply-persisted-lispsys-value
            host (ignore-errors (clautolisp.autolisp-reader:find-autolisp-dialect
                                 dialect-keyword)))
           ;; ... and the product's log preferences.
           (when (typep host 'clautolisp.cador:cador)
             (clautolisp.cador:apply-command-log-preferences host))
           ;; ... and the product's identity (the base snapshot has the
           ;; clautolisp one) -- for the dialect itself, not its template:
           ;; bricscad-mac and bricscad-v26 share a template, not a PLATFORM.
           (apply-dialect-host-identity
            host (or clautolisp.autolisp-builtins-core:*sysvar-dialect-identity*
                     dialect-keyword))))))))

(defun transmit-dialect-keyword (bindings)
  "Recover the dialect keyword (:strict / :autocad-2026 / :bricscad-v26
/ :lax / :clautolisp) from the *AUTOLISP-DIALECT* binding, whose value
is an AutoLISP symbol named after the dialect. Returns :strict when the
binding is absent."
  (let ((entry (assoc "*AUTOLISP-DIALECT*" bindings :test #'string=)))
    (if (and entry (second entry))
        (intern (string-upcase
                 (clautolisp.autolisp-runtime:autolisp-symbol-name
                  (second entry)))
                :keyword)
        :strict)))

(defun apply-dialect-trust-defaults (context dialect-keyword)
  "Apply the dialect-dependent SECURELOAD / TRUSTEDPATHS defaults and
register the clautolisp-only trust sysvars on CONTEXT's host. Delegates
to the trust-model overlay in autolisp-builtins-core. Reached only by
the clautolisp engine (alfe's CAD backends never install transmit
variables on a local context), so this never touches a real CAD's
sysvars."
  (when context
    (let ((host (clautolisp.autolisp-runtime:current-evaluation-host context)))
      (when host
        (clautolisp.autolisp-builtins-core:apply-dialect-trust-sysvar-defaults
         host dialect-keyword)))))

(defun apply-dialect-sysvar-defaults (context dialect-keyword)
  "Apply the dialect-dependent sysvar overlay on CONTEXT's host. For the
bricscad dialect this drops the catalogue sysvars BricsCAD does not
define (the catalogue is AutoCAD-2026-derived), so `clautolisp --bricscad`
reports BricsCAD's sysvar *set* rather than AutoCAD's. Other dialects are
left on the AutoCAD-derived catalogue. Reached only by the clautolisp
engine (alfe's CAD backends never install transmit variables on a local
context), so this never touches a real CAD's sysvars.
See issues/closed/bricscad-dialect-sysvar-parity.issue."
  (when context
    (let ((host (clautolisp.autolisp-runtime:current-evaluation-host context)))
      ;; Any spelling of the product -- bricscad-mac, bricscad-linux,
      ;; bricscad-v25 -- not only the template keyword (2026-10-03).
      (when (and host
                 (eq :bricscad-v26 (clautolisp.autolisp-reader:autolisp-dialect-template-name
                                    dialect-keyword)))
        (clautolisp.cador:apply-bricscad-dialect-sysvars host))
      (apply-dialect-host-identity host dialect-keyword))))

(defun call-with-dynamic-transmit-binding (context name value thunk)
  "Set the *AUTOLISP-…* variable NAME to VALUE for the duration of
THUNK, then reset to nil. Used to scope *AUTOLISP-LOAD-PATHNAME*
around each -l action, *AUTOLISP-EXPRESSION* around each -x, and
*AUTOLISP-INTERACTIVE* around the REPL. Reset runs even on
non-local exit so a later reference cannot see stale state from
a failed action."
  (let ((sym (intern-autolisp-symbol name)))
    (unwind-protect
         (progn
           (set-variable sym value context)
           (funcall thunk))
      (set-variable sym nil context))))
