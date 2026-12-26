;;;; autolisp-front-end/source/cli.lisp
;;;;
;;;; alfe CLI — argument parsing, action sequencing, exit codes.
;;;;
;;;; Specified by ../issues/closed/alfe-cli.issue and
;;;; documentation/alfe--specifications.org (sections "Sélection du
;;;; moteur et matrice backend × système", "Variables d'environnement",
;;;; "Phases de bootstrap", "Invariants testés").
;;;;
;;;; The module is split into three logical parts:
;;;;
;;;;   1. PARSE-ARGUMENTS — pure (argv-list → cli-options) parser. No
;;;;      I/O, no side effects, so the FiveAM tests can exercise every
;;;;      branch without subprocess gymnastics.
;;;;
;;;;   2. RESOLVE-BACKEND — applies the spec's defaulting algorithm to
;;;;      a parsed cli-options record. Returns the registered backend
;;;;      instance to drive, or signals ALFE.ERROR:BACKEND-NOT-AVAILABLE
;;;;      / CLI-USAGE-ERROR.
;;;;
;;;;   3. RUN — the entry point bound to the alfe executable. Parses
;;;;      argv, builds the action plan, instantiates the backend, runs
;;;;      EVAL-PLAN, and returns an exit code. Handles --help /
;;;;      --version short-circuits and --dry-run.
;;;;
;;;; This file lands the *full* option grammar from the spec, but the
;;;; backend it drives by default in Phase 0 is the echo backend (no
;;;; real evaluator yet). Phase 1 swaps in the clautolisp backend; the
;;;; CLI itself does not change.

(defpackage #:alfe.cli
  (:use #:cl)
  (:import-from #:alfe.backend
                #:find-backend
                #:list-backends
                #:detect
                #:prepare-workdir
                #:start-engine
                #:eval-plan
                #:eval-plan-with-action-hooks
                #:shutdown
                #:cleanup-workdir
                #:make-action
                #:action-kind
                #:action-payload
                #:action-load
                #:action-eval
                #:action-main
                #:action-interactive
                #:action-quit
                #:action-detach
                #:action-script-line
                #:make-eval-result
                #:eval-result-status
                #:eval-result-value
                #:eval-result-output
                #:eval-result-error-output
                #:eval-result-condition
                #:eval-result-exit-code)
  (:import-from #:alfe.error
                #:backend-error
                #:backend-not-available
                #:backend-eval-error
                #:cli-usage-error
                #:exit-code-for-condition)
  (:import-from #:alfe.logging
                #:set-level
                #:log-debug
                #:log-verbose
                #:log-info
                #:log-warn
                #:log-error)
  ;; The plug-in system. alfe.cli drives it (loading, option parsing,
  ;; hook call sites); alfe.plugin never depends on alfe.cli.
  (:import-from #:alfe.plugin
                #:run-hook
                #:hook-active-p
                #:with-run-context
                #:plugin-option-specs
                #:resolve-plugin-options
                #:activate-plugin-by-name
                #:plugin-usage-text
                #:load-plugins
                #:prescan-plugin-arguments
                #:print-plugins
                #:compile-plugin)
  (:import-from #:clautolisp.autolisp-init-files
                #:*default-alfe-stems*
                #:find-init-files
                #:no-init-requested-p)
  ;; CLI parsing + cli-options struct + value parsers are owned by
  ;; clautolisp.autolisp-cli (single source of truth shared with the
  ;; clautolisp CLI). alfe re-exports the struct and its accessors
  ;; under their original names so the existing FiveAM tests keep
  ;; importing them from alfe.cli unchanged. alfe layers its own
  ;; option-specs (--mode/--backend/--dwg/--epure/--workdir/…) onto
  ;; *common-option-specs* and post-translates the parsed action
  ;; conses into alfe.backend action objects.
  (:import-from #:clautolisp.autolisp-cli
                #:cli-options
                #:make-cli-options
                #:copy-cli-options
                #:cli-options-backend
                #:cli-options-mode
                #:cli-options-backend-variant
                #:cli-options-cad
                #:cli-options-attach-pid
                #:cli-options-actions
                #:cli-options-interactive-p
                #:cli-options-quit-p
                #:cli-options-host
                #:cli-options-dialect
                #:cli-options-load-encoding
                #:cli-options-io-encoding
                #:cli-options-situation-encodings
                #:cli-situation-encoding
                #:cli-situation-encoding-explicit
                #:encoding-keyword
                #:cli-options-dwg
                #:cli-options-template
                #:cli-options-plugin-options
                #:cli-options-plugins-active
                #:cli-options-list-plugins-p
                #:cli-options-compile-plugin
                #:cli-options-bootstrap-phase
                #:cli-options-verbosity
                #:cli-options-workdir
                #:cli-options-timeout
                #:cli-options-help-p
                #:cli-options-version-p
                #:cli-options-list-encodings-p
                #:cli-options-list-dialects-p
                #:cli-options-list-hosts-p
                #:cli-options-list-situations-p
                #:cli-options-list-cad-programs-p
                #:cli-options-probe-gui-p
                #:cli-options-dry-run-p
                #:cli-options-print-command-p
                #:cli-options-no-init-p
                #:cli-options-no-color-p
                #:cli-options-keep-workdir-p
                #:cli-options-write-workdir-path
                #:cli-options-cad-log
                #:cli-options-ready-timeout
                #:cli-options-cad-exit
                #:cli-options-detached-p
                #:cli-options-detached-then
                #:cli-options-detached-timeout
                #:cli-options-at-resume
                #:cli-options-session-dir
                #:cli-options-post-p
                #:cli-options-result-request
                #:cli-options-result-wait
                #:cli-options-result-files
                #:cli-options-cleanup-report
                #:cli-options-main
                #:cli-options-positional
                #:cli-options-script-lines
                #:make-option-spec
                #:option-spec-longs
                #:*common-option-specs*
                #:parse-arguments-with-spec
                #:parse-mode
                #:parse-backend-symbol
                #:parse-backend-variant
                #:parse-host
                #:parse-dialect
                #:parse-bootstrap-phase
                #:parse-timeout)
  (:export ;; public entry point
           #:run
           ;; option record + parser (re-exported from clautolisp.autolisp-cli)
           #:cli-options
           #:make-cli-options
           #:parse-arguments
           #:cli-options-backend
           #:cli-options-mode
           #:cli-options-backend-variant
           #:cli-options-cad
           #:cli-options-attach-pid
           #:cli-options-actions
           #:cli-options-interactive-p
           #:cli-options-quit-p
           #:cli-options-host
           #:cli-options-dialect
           #:cli-options-load-encoding
           #:cli-options-io-encoding
           #:cli-options-situation-encodings
           #:cli-situation-encoding
           #:terminal-encoding-plan
           #:apply-terminal-encoding
           #:resolved-console-encoding
           #:situation-engine-keywords
           #:console-is-terminal-p
           #:cli-options-dwg
           #:cli-options-template
           #:cli-options-plugin-options
           #:cli-options-plugins-active
           #:cli-options-list-plugins-p
           #:cli-options-compile-plugin
           #:cli-options-bootstrap-phase
           #:cli-options-verbosity
           #:cli-options-workdir
           #:cli-options-timeout
           #:cli-options-ready-timeout
           #:cli-options-cad-exit
           #:cli-options-detached-p
           #:cli-options-detached-then
           #:cli-options-detached-timeout
           #:cli-options-at-resume
           #:cli-options-session-dir
           #:cli-options-post-p
           #:cli-options-result-request
           #:cli-options-result-wait
           #:cli-options-help-p
           #:cli-options-version-p
           #:cli-options-list-encodings-p
           #:cli-options-list-dialects-p
           #:cli-options-list-hosts-p
           #:cli-options-list-situations-p
           #:cli-options-list-cad-programs-p
           #:cli-options-probe-gui-p
           #:cli-options-dry-run-p
           #:cli-options-print-command-p
           #:cli-options-no-init-p
           #:cli-options-no-color-p
           #:cli-options-keep-workdir-p
           #:cli-options-write-workdir-path
           #:cli-options-main
           #:cli-options-positional
           ;; usage + version (so the executable's main can re-use)
           #:print-usage
           #:usage-string
           #:print-version
           ;; env-var resolution helpers, exported for tests
           #:env-default
           ;; --print-command: staged-argv rendering (exported for tests)
           #:print-command-plan
           #:format-launch-command
           #:quote-command-argument
           #:shell-quote-argument
           #:windows-quote-argument
           ;; resolution
           #:resolve-backend
           #:clautolisp-program-requirement
           #:plan-from-options
           ;; transmit-options bridge
           #:cli-options-transmit-bindings-for-alfe))

(in-package #:alfe.cli)

;; The plug-ins are loaded, and their options parsed, before anything else
;; knows the CLI's own option set, so alfe.plugin needs to be told what the
;; core options are to refuse a plug-in option that collides with one. Set
;; below, once *ALFE-OPTION-SPECS* exists.

(defvar *on-error* :quit
  "The --on-error policy in force for the current RUN, as it governs alfe
ITSELF. --on-error is the clautolisp program's option (shared spec): under
--clautolisp the engine applies it to the user's AutoLISP errors (debug stops
in aldo), in both variants. Independently, and under every backend, it says
how an unexpected Lisp condition escaping alfe itself is reported: :QUIT --
also when the option is absent -- prints the one-line `alfe: <condition>' and
exits; :DEBUG and :IGNORE additionally dump the CL backtrace at the point of
the error -- the intact stack, captured with HANDLER-BIND before the outer
HANDLER-CASE unwinds -- so a crash inside alfe itself can be diagnosed without
a rebuild. Bound per RUN; set by RUN from the parsed option.")

;;; --- options record --------------------------------------------------
;;;
;;; The CLI-OPTIONS struct lives in clautolisp.autolisp-cli (the
;;; single source of truth shared with the clautolisp CLI). alfe
;;; consumes its accessors via the import-from clause above and
;;; re-exports them under their original names for backwards
;;; compatibility with the existing FiveAM tests.

;;; --- environment-variable resolution --------------------------------
;;;
;;; The spec lists an extensive env-var surface. We keep the mapping
;;; in a single alist so the test suite can iterate over it and assert
;;; that every documented var resolves to a default.

(defparameter +env-defaults+
  '((:workdir          . "AUTOLISP_WORKDIR")
    (:timeout          . "AUTOLISP_WAIT_SECS")
    (:ready-timeout    . "AUTOLISP_READY_WAIT_SECS")
    (:mode             . "AUTOLISP_MODE")
    (:backend          . "AUTOLISP_BACKEND")
    (:bootstrap-phase  . "AUTOLISP_BOOTSTRAP_PHASE")
    (:template         . "AUTOLISP_TEMPLATE")
    (:keep-workdir     . "AUTOLISP_KEEP_WORKDIR")
    (:write-workdir-path . "AUTOLISP_WRITE_WORKDIR_PATH")
    (:override         . "ALFE_BACKEND_OVERRIDE"))
  "Mapping from logical option key to the environment variable name of
alfe's own options. APPLY-ENV-DEFAULTS consults this table before consuming
argv so that any option not set on the command line falls back to its env
default. Every entry is READ by alfe: AUTOLISP_OS, AUTOLISP_REMOTE_IO_MODE,
AUTOCAD_INSTALL, AUTOCAD_VERSION, BRICSCAD_INSTALL and BRICSCAD_VERSION were
listed here for years and read by nothing (cli-option-environment-defaults).
The options shared with clautolisp -- and AUTOLISP_DWG with them -- take
their defaults from the shared table instead
(CLAUTOLISP.AUTOLISP-CLI:*OPTION-ENVIRONMENT-GROUPS*, APPLY-ENVIRONMENT-
DEFAULTS in PARSE-ARGUMENTS), with an ALFE_<X> override of AUTOLISP_<X>.")

(defun env-default (key)
  "Return the current process-environment value for the env var bound
to KEY (a keyword in +env-defaults+), or NIL if unset / empty. Signals
when KEY is not in the mapping table — typoed lookups are bugs."
  (let ((entry (assoc key +env-defaults+)))
    (unless entry
      (error "Unknown env-default key ~S; expected one of ~S"
             key (mapcar #'car +env-defaults+)))
    (let ((value (uiop:getenv (cdr entry))))
      (and value (plusp (length value)) value))))

;;; --- usage banner ---------------------------------------------------

(defparameter *usage-banner*
  "Usage: alfe [options] [FILE.lsp]

Backend selection (mutually exclusive):
  --clautolisp           Default. Drive clautolisp (in-process or subprocess).
  --bricscad             Drive BricsCAD via the file-IPC protocol.
  --autocad              Drive AutoCAD via the file-IPC protocol.

Mode and variant:
  --mode {auto,automation,batch}    How to launch the engine (default: auto).
  --backend {launch,attach}         --autocad/--bricscad: launch a NEW CAD instance
                                    (default), or attach to the running one
                                    (implies --mode automation: COM on Windows,
                                    AppleScript on macOS).
  --attach-pid PID                  Attach to the running CAD whose process id is
                                    PID (implies --backend attach).
  --backend {direct,subprocess}     --clautolisp: run the engine inside alfe (default)
                                    or as the clautolisp executable. Same meaning for
                                    every option either way. A run needing the
                                    clautolisp program itself (a REPL: -i or no
                                    action; --dribble; --dcl gui|ncurses; --host
                                    cadtui) runs as the executable by default and
                                    is a usage error with --backend direct.

Actions (processed in order):
  -l, --load FILE        Load FILE (relative to alfe's invocation directory).
  -x, --eval EXPR        Evaluate EXPR.
  --main FN              Call FN as the script entry point after loading.
  -i, --interactive      Drop into a REPL after the action queue.
  --quit                 Force the engine to shut down after the queue.
  --script-line LINE     After the actions, run LINE at the engine's TOP LEVEL, as
                         a line of a CAD command script: (EXPR), a C:NAME command
                         or a command line; an error in it calls *error*.
                         Repeatable, in order. On a CAD: --mode batch only; the
                         lines run from its script after alfe's session.

Dialect, host, encoding:
  --dialect NAME         clautolisp (default), strict, autocad[-mac][-YEAR],
                         autocad-2022, autocad-2026, bricscad[-mac|-linux][-vNN],
                         bricscad-v25, -v26, -v27, lax. Unversioned vendor => last
                         known version; unqualified platform => windows.
                         Honoured under --clautolisp; ignored under --autocad/--bricscad.
  --portability-warning-mode warn|error
                         --clautolisp: what is not portable to the dialect is
                         reported, and the program goes on (warn) or gets an error
                         (error). Default: error under strict, warn elsewhere.
                         Ignored, with a warning, under --autocad/--bricscad.
  --list-dialects        Print every --dialect name (strict first, lax last) and exit.
  --list-hosts           Print the --host backends with a one-line summary and exit.
  --list-situations      Print the encoding situations (source/file/console/…) and exit.
  --list-cad-programs    Scan the host and print each installed CAD with its
                         canonical denotation (acad-2026, bricscad-v26, …), then exit.
  --probe-gui            Report whether an interactive desktop is available for
                         COM/GUI automation (Windows: connected & unlocked), then
                         exit. --mode automation needs it; --mode batch does not.
  --cad DENOTATION       Select a specific installed CAD by denotation
                         (acad-2026, accoreconsole-2022, bricscad-v25-fr_FR,
                         or a bare/partial acad / bricscad / autocad → latest;
                         autocad honours --mode: batch→accoreconsole, else acad).
  --host NAME            Host backend of --clautolisp: cador (default: the headless
                         CAD core), cadtui (the textual UI-tree host) or nihil (no
                         host). cadtui runs in the clautolisp executable, so alfe
                         starts it as --backend subprocess. Ignored under
                         --autocad/--bricscad, where the CAD is the host.
  -E ENC                 Encoding for every situation (shorthand).
  -Esource ENC           Encoding of .lsp files loaded (-l and (load ...)).
  -Efile[-read|-write] ENC   Encoding of files the program opens.
  -Econsole[-in|-out] ENC    Encoding of the CAD's GUI console device.
  -Ecadstdio[-in|-out] ENC   Encoding of the CAD subprocess stdio pipes.
  -Elog ENC              Encoding of the CAD log file.
  -Eterminal[-in|-out] ENC   Encoding of this tool's own terminal I/O.
                         (long forms: --SITUATION-encoding /
                          --SITUATION-{input,output,read,write}-encoding;
                          ENC accepts a -mac/-dos/-unix/-lf/-cr/-crlf suffix.)
  -Ereplacement-out R    What a clautolisp write puts in place of a character its
                         encoding cannot hold: one character, or error, low-byte,
                         best-fit, escape (\\U+XXXX); default: the dialect's.
                         Long form --encoding-replacement-out. Per situation:
                         -Efile-write-replacement / -Eterminal-out-replacement
                         (--file-write-encoding-replacement,
                          --terminal-output-encoding-replacement).
                         Passed to the clautolisp engine; ignored, with a warning,
                         under --autocad/--bricscad (each CAD has its own way).
  -Ereplacement-in R     What a clautolisp LOAD or OPEN read makes of bytes its
                         encoding cannot decode: one character, error (the
                         default) or low-byte (each byte read as U+00XX). Long
                         form --encoding-replacement-in. Passed to the clautolisp
                         engine; ignored, with a warning, under --autocad/--bricscad.

CAD-specific options:
  --dwg FILE             Drawing to open before running the script.
  --template NAME|PATH   Start from a copy of one of the CAD's own templates
                         (acad.dwt, Default-m.dwt ...; looked up in the CAD's
                         template folders) instead of alfe's empty drawing.
                         Wins over --dwg. Env: AUTOLISP_TEMPLATE.

Detached mode (COM automation only; see the user manual, Detached mode):
  --detached             After the start-up actions (-l, -x, --main), leave
                         the server loop without closing the CAD, so that a
                         GUI driver can use it; the CAD's ALFE-SERVE command
                         evaluates requests waiting in protocol/stdin.txt,
                         ALFE-RESUME gives the session back to alfe, which
                         then runs the --at-resume forms and closes as usual.
                         alfe writes WORKDIR/detached.txt for the driver.
  --then COMMAND         Start COMMAND (a shell command line, in the workdir)
                         once detached; when it exits without ALFE-RESUME,
                         alfe resumes the session itself.
  --detached-timeout SECS  Bound the detached phase.
  --at-resume FORM       Evaluate FORM once resumed, before closing
                         (repeatable).
  --session WORKDIR --post -x FORM
                         Post FORM to a detached session's protocol and print
                         its request number N, without waiting.
  --session WORKDIR --result N [--wait SECS]
                         Print request N's output once it is done (waiting up
                         to SECS); exit 0 when it succeeded, 1 when it failed.

Plug-ins:
  --plugin NAME          Activate the installed plug-in NAME (repeatable).
                         Mirrors $ALFE_PLUGINS.
  --plugin-path DIR      Add DIR to the plug-in search path (repeatable).
                         Mirrors $ALFE_PLUGIN_PATH.
  --no-plugins           Load no plug-in. Mirrors $ALFE_NO_PLUGINS.
  --list-plugins         Print the installed plug-ins and the search path, then exit.
  --compile-plugin FILE  Compile the plug-in source FILE for this alfe, then exit.

Bootstrap and runtime:
  --bootstrap-phase {marker,core,log,full}   Truncate the bootstrap.
  --workdir DIR          Override $AUTOLISP_WORKDIR.
  --timeout SECS         How long a request may go unanswered: a CAD must
                         acknowledge it (RUNNING) within SECS; with no
                         --timeout a request that is RUNNING may take as long
                         as it needs while the CAD lives, an explicit one is a
                         hard cap. A larger --timeout also lengthens the start.
                         Under --clautolisp: each batch action's bound.
  --ready-timeout SECS   How long a CAD may take to start (READY). Defaults:
                         60 s in batch mode, 300 s in automation, 420 s under
                         --epure; never less than --timeout.
                         Mirrors $AUTOLISP_READY_WAIT_SECS.
  --cad-exit {quit,kill} How a CAD alfe started ends after the run. quit (the
                         default): it is asked to stop and quits by itself.
                         kill: once the results are recorded it is killed
                         at once, without quitting -- for a CAD whose exit
                         crashes. A CAD alfe attached to is only released.
  --no-init, -norc       Skip the user init files, loaded in this order (all
                         that exist): ~/.autolisp, ~/.config/autolisp/init.lsp,
                         ~/.alfe, ~/.config/alfe/init.lsp.
                         Mirrors $AUTOLISP_NO_INIT and $ALFE_NO_INIT.
  --no-color             Disable ANSI colour in AutoLISP value output. Honoured
                         equivalently via $NO_COLOR (https://no-color.org).
                         Without it, the runtime probes the terminal background
                         and picks a contrasting accent (yellow on dark,
                         blue on light).
  --keep-workdir         Keep the engine workdir at end of run (do not delete).
                         Mirrors $AUTOLISP_KEEP_WORKDIR.
  --write-workdir-path FILE
                         After the workdir is prepared, write its absolute path
                         to FILE (one line). Lets a caller (e.g. a CI script)
                         locate a --keep-workdir workdir without scraping stdout.
                         Mirrors $AUTOLISP_WRITE_WORKDIR_PATH.
  --cad-log FILE         --autocad / --bricscad: after the run, copy the CAD's own
                         command-history log (LOGFILEMODE, which alfe directs
                         into its workdir) to FILE in UTF-8, decoded per -Elog,
                         else as measured (a BOM's encoding; windows-1252 on
                         MS-Windows; auto-detected elsewhere).
  --result-file FILE     A file the run must have written (a JUnit report...);
                         repeatable. Checked after the run, before the CAD is
                         closed: missing, empty, still growing, or an XML file
                         whose root element is not closed, it fails a run that
                         would otherwise succeed (exit 66).
  --cleanup-report FILE  Write the cleanup report of the run's CAD to FILE
                         (KEY=VALUE lines): the frontier recorded before the
                         close, then how the CAD this run created ended --
                         normally or forced, its raw exit code. owned=none when
                         alfe created no CAD to close.
  --dribble              Record the session (forms sent, output `;; O:', error
                         output `;; E:', conditions `;; C:') into
                         $XDG_STATE_HOME/alfe/dribbles/BACKEND/TIMESTAMP.log.
                         The header names both versions (alfe and the CAD).
  --dribble=FILE         Record into FILE (appended when it exists).
  --dribble-interactors=IS  Which interactors are recorded: t for all, or a
                         comma-separated list. Forwarded to --clautolisp, where
                         interactors exist; the CAD backends have none and
                         record the whole session. Under --clautolisp the
                         recording is the ENGINE's own REPL transcript.
  --dcl MODE             --clautolisp: the DCL renderer, as clautolisp's --dcl:
                         tui (line form), ncurses, gui ($CLAUTOLISP_GUI driver)
                         or auto (default).
  --dry-run              Print the resolved action plan and exit 0.
  --print-command        Stage the workdir exactly as a real run would, print
                         the CAD command line alfe would launch (one shell-ready
                         line on stdout), then exit 0 WITHOUT launching it.
                         Requires --autocad or --bricscad (the clautolisp
                         backend runs in-process and has no command line).
                         The workdir is deleted on the way out unless
                         --keep-workdir is given; running the printed command
                         by hand starts the CAD against the staged workdir, but
                         nothing drives alfe's side of the file-IPC protocol, so
                         the engine will boot and then wait.

Diagnostics:
  -v, --verbose          Verbose progress.
  -q, --quiet            Suppress non-error output.
  -d, --debug            Debug traces (implies --verbose).
                         The three flags compose additively and are
                         commutative: among --quiet/--verbose/--debug,
                         the most verbose request wins regardless of
                         CLI argument order.

Debugger (aldo; the clautolisp program's options, same spelling and meaning):
      --on-error POLICY  An uncaught AutoLISP error under --clautolisp: quit
                         (report it and exit 1; the default of a batch run),
                         debug (stop in the aldo debugger at the error; the
                         default of an interactive REPL) or ignore (no
                         debugger: the AutoLISP *error* handler runs, the
                         error is reported and the next -l / -x runs; the
                         run still exits 1). Under
                         every backend, debug and ignore also make alfe dump
                         the CL backtrace of an unexpected condition in alfe
                         itself.
      --on-interrupt POLICY  Control-C under --clautolisp: debug (break into
                         aldo; the default), ignore, or quit (exit 130).
      --on-quit POLICY   (quit) / (exit) under --clautolisp: quit (default) or
                         debug (enter aldo before unwinding).
      --debugger-ui UI   The aldo front-end: dumb (alias terminal, tui),
                         ncurses, or aldb (alias emacs).
      --aldb-listen [HOST:]PORT  The aldb (Emacs) listener address; implies
                         --debugger-ui aldb.
      --aldb-stdio       aldb over stdin/stdout; implies --debugger-ui aldb;
                         excludes --interactive and --aldb-listen.
                         All six apply to both --backend variants. The CAD
                         backends have no aldo: they refuse every one of them
                         except --on-error (EX_USAGE 64).

Informational:
  -h, --help             Show this help and exit.
  -V, --version          Print version and exit.
  --list-encodings       Print every encoding name accepted by -e / -E and exit.
                         Encoding names are case-insensitive on the CLI.
")

(defun print-usage (&optional (stream *standard-output*))
  (write-string *usage-banner* stream)
  ;; The options of the installed plug-ins, generated from what they
  ;; registered (empty when none is installed or --no-plugins was given).
  (let ((plugins (plugin-usage-text)))
    (when plugins (write-string plugins stream)))
  (finish-output stream))

(defun usage-string ()
  "Return the --help banner as a string. Used to populate the
*AUTOLISP-HELP* AutoLISP global via the transmit-options pipeline,
so user code can call (princ *AUTOLISP-HELP*) to redisplay the
front-end's --help text."
  (with-output-to-string (s)
    (print-usage s)))

(defun print-version (version-string &optional (stream *standard-output*))
  (format stream "~&alfe ~A~%" version-string)
  (finish-output stream))

;;; --- env-default seeding -------------------------------------------

(defun apply-env-defaults (options)
  "Pre-populate OPTIONS from environment variables. Called *before*
argument parsing so explicit CLI options always win."
  (let ((env-workdir (env-default :workdir))
        (env-timeout (env-default :timeout))
        (env-ready-timeout (env-default :ready-timeout))
        (env-mode    (env-default :mode))
        (env-bootstrap (env-default :bootstrap-phase))
        (env-template (env-default :template))
        (env-keep-workdir (env-default :keep-workdir))
        (env-write-workdir-path (env-default :write-workdir-path)))
    (when env-workdir
      (setf (cli-options-workdir options) env-workdir))
    (when env-timeout
      (setf (cli-options-timeout options)
            (or (parse-integer env-timeout :junk-allowed t)
                (error 'cli-usage-error
                       :option "AUTOLISP_WAIT_SECS"
                       :message
                       (format nil "AUTOLISP_WAIT_SECS=~A is not an integer"
                               env-timeout)))))
    (when env-ready-timeout
      (setf (cli-options-ready-timeout options)
            (or (parse-integer env-ready-timeout :junk-allowed t)
                (error 'cli-usage-error
                       :option "AUTOLISP_READY_WAIT_SECS"
                       :message
                       (format nil "AUTOLISP_READY_WAIT_SECS=~A is not an integer"
                               env-ready-timeout)))))
    (when env-mode
      (setf (cli-options-mode options) (parse-mode env-mode "AUTOLISP_MODE")))
    (when env-bootstrap
      (setf (cli-options-bootstrap-phase options)
            (parse-bootstrap-phase env-bootstrap "AUTOLISP_BOOTSTRAP_PHASE")))
    (when env-template
      (setf (cli-options-template options) env-template))
    (when env-keep-workdir
      (setf (cli-options-keep-workdir-p options) t))
    (when env-write-workdir-path
      (setf (cli-options-write-workdir-path options) env-write-workdir-path)))
  options)

(defun apply-autolisp-backend-default (options)
  "Fill the backend slot of OPTIONS from $AUTOLISP_BACKEND, AFTER argv was
parsed, when nothing else chose a backend: no --clautolisp / --autocad /
--bricscad, no --cad (nor the ALFE_CAD that stands for it), and no
$ALFE_BACKEND_OVERRIDE, which RESOLVE-BACKEND consults first.

It used to be copied in by APPLY-ENV-DEFAULTS, BEFORE argv: the selectors
then found the slot set and reported \"Conflicting backend selectors\"
instead of overriding it, and the variable outranked
$ALFE_BACKEND_OVERRIDE (deferred-alfe-autolisp-backend-yields-to-selector).
It still lands in the slot rather than being read by RESOLVE-BACKEND alone,
because the rest of alfe (the dialect a CAD imposes, the CAD instance policy,
the terminal) reads the slot before the backend is resolved."
  (unless (or (cli-options-backend options)
              (cli-options-cad options)
              (env-default :override))
    (let ((value (env-default :backend)))
      (when value
        (setf (cli-options-backend options)
              (parse-backend-symbol value "AUTOLISP_BACKEND"))
        (push (cons :backend "AUTOLISP_BACKEND")
              (clautolisp.autolisp-cli:cli-options-environment-sources options)))))
  options)

;; PARSE-MODE, PARSE-BACKEND-SYMBOL, PARSE-BACKEND-VARIANT,
;; PARSE-HOST, PARSE-DIALECT, PARSE-BOOTSTRAP-PHASE, PARSE-TIMEOUT
;; live in clautolisp.autolisp-cli and are imported above. They are
;; pure value-string → keyword mappers and don't depend on any alfe
;; type — moved out so the clautolisp CLI shares the same vocabulary
;; verbatim.

;;; --- alfe-specific option specs + parse-arguments -------------------

(defun %set-backend-checked (opts kind option-name)
  "Set the cli-options backend slot to KIND, signalling cli-usage-error
if a different backend was already requested. Matches the legacy
parser's mutual-exclusion semantics for --bricscad/--autocad/
--clautolisp combinations."
  (when (and (cli-options-backend opts)
             (not (eql (cli-options-backend opts) kind)))
    (error 'cli-usage-error
           :option option-name
           :message (format nil "Conflicting backend selectors (~S vs ~S)"
                            (cli-options-backend opts) kind)))
  (setf (cli-options-backend opts) kind))

(defparameter +alfe-hosts+
  '(("cador" . :cador) ("cadtui" . :cadtui) ("nihil" . :nihil))
  "The --host names alfe accepts, with the keyword each stands for. The
keyword is what the rest of alfe, and *AUTOLISP-HOST*, see.")

(defun %parse-alfe-host (value option)
  (or (cdr (assoc value +alfe-hosts+ :test #'string-equal))
      (error 'cli-usage-error
             :option option
             :message (format nil "Unknown --host ~S (expected ~{~A~^, ~})"
                              value (mapcar #'car +alfe-hosts+)))))

(defun %make-alfe-option-specs ()
  "Build the alfe-only option-spec list: --mode/--backend/--dwg/
--workdir/--keep-workdir/--write-workdir-path/--timeout/
--bootstrap-phase/--dry-run/--main/--quit/--plugin*/--list-plugins/
--compile-plugin. Also wraps the common dialect-shorthand
specs (--autocad/--bricscad/--clautolisp) with conflict-checking
handlers so a `--bricscad --autocad` invocation signals cli-usage-
error rather than silently last-winning."
  (list
   ;; Backend selectors — override the common versions with
   ;; conflict-checking wrappers. They go first so the parser's
   ;; first-match-wins lookup picks them up.
   ;; Backend selectors set ONLY the backend; the dialect is resolved
   ;; later by EFFECTIVE-DIALECT (alfe-clautolisp-dialect.issue point 1):
   ;; --clautolisp runs the clautolisp dialect by default and honours an
   ;; explicit --dialect (in any order); --autocad / --bricscad impose
   ;; the CAD's own dialect and ignore --dialect.
   (make-option-spec
    :longs '("--clautolisp") :takes-arg-p nil
    :environment :cad
    :handler (lambda (opts value name)
               (declare (ignore value))
               (%set-backend-checked opts :clautolisp name)))
   (make-option-spec
    :longs '("--autocad") :takes-arg-p nil
    :environment :cad
    :handler (lambda (opts value name)
               (declare (ignore value))
               (%set-backend-checked opts :autocad name)))
   (make-option-spec
    :longs '("--bricscad") :takes-arg-p nil
    :environment :cad
    :handler (lambda (opts value name)
               (declare (ignore value))
               (%set-backend-checked opts :bricscad name)))
   (make-option-spec
    :longs '("--mode") :takes-arg-p t
    :handler (lambda (opts value name)
               (setf (cli-options-mode opts) (parse-mode value name))))
   (make-option-spec
    :longs '("--backend") :takes-arg-p t
    :environment :backend-variant
    :handler (lambda (opts value name)
               (setf (cli-options-backend-variant opts)
                     (parse-backend-variant value name))))
   ;; --list-cad-programs scans the host for installed CADs and prints each
   ;; with its canonical denotation, then exits — same short-circuit shape as
   ;; --list-encodings / --list-dialects (alfe-backend-selection).
   (make-option-spec
    :longs '("--list-cad-programs") :takes-arg-p nil
    :handler (lambda (opts value name)
               (declare (ignore value name))
               (setf (cli-options-list-cad-programs-p opts) t)))
   ;; --probe-gui reports whether an interactive desktop is available for
   ;; COM/GUI automation, then exits — a diagnostic for the disconnected-
   ;; session case where `--mode automation' (COM) fails while `--mode batch'
   ;; (headless) works. Same short-circuit shape as --list-cad-programs.
   ;; See autocad-com-fails-in-disconnected-windows-session.
   (make-option-spec
    :longs '("--probe-gui") :takes-arg-p nil
    :handler (lambda (opts value name)
               (declare (ignore value name))
               (setf (cli-options-probe-gui-p opts) t)))
   ;; --cad DENOTATION picks a specific installed CAD by its canonical name
   ;; (acad-2026, bricscad-v25-fr_FR, autocad-2022, …; --list-cad-programs
   ;; enumerates them). The denotation is stored raw and resolved in RUN,
   ;; once --mode is known (autocad → acad/accoreconsole depends on it).
   (make-option-spec
    :longs '("--cad") :takes-arg-p t
    :environment :cad
    :handler (lambda (opts value name)
               (declare (ignore name))
               (setf (cli-options-cad opts) value)))
   ;; --attach-pid PID: attach to THAT running CAD instead of launching a new
   ;; one (alfe-cad-launch-new-by-default). Implies --backend attach; the
   ;; check against --backend launch and --mode batch is APPLY-CAD-INSTANCE-
   ;; POLICY's, once every option is parsed, so the order does not matter.
   (make-option-spec
    :longs '("--attach-pid") :takes-arg-p t
    :environment :backend-variant
    :handler (lambda (opts value name)
               (let ((pid (ignore-errors (parse-integer value))))
                 (unless (and pid (plusp pid))
                   (error 'cli-usage-error
                          :option name
                          :message (format nil "~A expects a process id (a positive integer), not ~S"
                                           name value)))
                 (setf (cli-options-attach-pid opts) pid))))
   (make-option-spec
    :longs '("--main") :takes-arg-p t
    :handler (lambda (opts value name)
               (declare (ignore name))
               (setf (cli-options-main opts) value
                     (cli-options-actions opts)
                     (append (cli-options-actions opts)
                             (list (cons :main value))))))
   (make-option-spec
    :longs '("--quit") :takes-arg-p nil
    :handler (lambda (opts value name)
               (declare (ignore value name))
               (setf (cli-options-quit-p opts) t
                     (cli-options-actions opts)
                     (append (cli-options-actions opts)
                             (list (cons :quit t))))))
   ;; --host: alfe knows three hosts, cador (the default), cadtui and nihil,
   ;; and passes the choice on to clautolisp as is. This spec comes before
   ;; the shared one, which still tolerates the retired spellings of the
   ;; same hosts for the clautolisp executable's sake; alfe does not.
   (make-option-spec
    :longs '("--host") :takes-arg-p t
    :environment :host
    :handler (lambda (opts value name)
               (setf (cli-options-host opts) (%parse-alfe-host value name))))
   (make-option-spec
    :longs '("--dwg") :takes-arg-p t
    :environment :dwg
    :handler (lambda (opts value name)
               (declare (ignore name))
               (setf (cli-options-dwg opts) value)))
   ;; --template NAME|PATH: a per-run copy of one of the CAD's own templates
   ;; as the session's drawing (alfe-template-option; %SESSION-DWG)
   (make-option-spec
    :longs '("--template") :takes-arg-p t
    :handler (lambda (opts value name)
               (declare (ignore name))
               (setf (cli-options-template opts) value)))
   ;; --plugin NAME activates an installed plug-in that has no flag of its
   ;; own (or that the caller prefers to name). --plugin-path and
   ;; --no-plugins are consumed by PRESCAN-PLUGIN-ARGUMENTS in RUN, before
   ;; the parser exists: what they say decides what is loaded, and the
   ;; loaded plug-ins are what tell the parser which options are legal. The
   ;; parser accepts them so that they are not "unknown".
   (make-option-spec
    :longs '("--plugin") :takes-arg-p t
    :handler (lambda (opts value name)
               (declare (ignore name))
               (activate-plugin-by-name opts value)))
   (make-option-spec
    :longs '("--plugin-path") :takes-arg-p t
    :handler (lambda (opts value name)
               (declare (ignore opts value name))))
   (make-option-spec
    :longs '("--no-plugins") :takes-arg-p nil
    :handler (lambda (opts value name)
               (declare (ignore opts value name))))
   (make-option-spec
    :longs '("--list-plugins") :takes-arg-p nil
    :handler (lambda (opts value name)
               (declare (ignore value name))
               (setf (cli-options-list-plugins-p opts) t)))
   (make-option-spec
    :longs '("--compile-plugin") :takes-arg-p t
    :handler (lambda (opts value name)
               (declare (ignore name))
               (setf (cli-options-compile-plugin opts) value)))
   (make-option-spec
    :longs '("--bootstrap-phase") :takes-arg-p t
    :handler (lambda (opts value name)
               (setf (cli-options-bootstrap-phase opts)
                     (parse-bootstrap-phase value name))))
   (make-option-spec
    :longs '("--workdir") :takes-arg-p t
    :handler (lambda (opts value name)
               (declare (ignore name))
               (setf (cli-options-workdir opts) value)))
   (make-option-spec
    :longs '("--timeout") :takes-arg-p t
    :handler (lambda (opts value name)
               (setf (cli-options-timeout opts)
                     (parse-timeout value name))))
   ;; alfe-detached-mode: free the CAD's GUI for a driver after the start-up
   ;; actions, and a driver's client of such a session.
   (make-option-spec
    :longs '("--detached")
    :handler (lambda (opts value name)
               (declare (ignore value name))
               (setf (cli-options-detached-p opts) t)))
   (make-option-spec
    :longs '("--then") :takes-arg-p t
    :handler (lambda (opts value name)
               (declare (ignore name))
               (setf (cli-options-detached-then opts) value)))
   (make-option-spec
    :longs '("--detached-timeout") :takes-arg-p t
    :handler (lambda (opts value name)
               (setf (cli-options-detached-timeout opts)
                     (parse-timeout value name))))
   (make-option-spec
    :longs '("--at-resume") :takes-arg-p t
    :handler (lambda (opts value name)
               (declare (ignore name))
               (setf (cli-options-at-resume opts)
                     (append (cli-options-at-resume opts) (list value)))))
   (make-option-spec
    :longs '("--session") :takes-arg-p t
    :handler (lambda (opts value name)
               (declare (ignore name))
               (setf (cli-options-session-dir opts) value)))
   (make-option-spec
    :longs '("--post")
    :handler (lambda (opts value name)
               (declare (ignore value name))
               (setf (cli-options-post-p opts) t)))
   (make-option-spec
    :longs '("--result") :takes-arg-p t
    :handler (lambda (opts value name)
               (setf (cli-options-result-request opts)
                     (parse-timeout value name))))
   (make-option-spec
    :longs '("--wait") :takes-arg-p t
    :handler (lambda (opts value name)
               (setf (cli-options-result-wait opts)
                     (parse-timeout value name))))
   ;; --ready-timeout SECS: how long a CAD may take to start (READY), apart
   ;; from --timeout, a request's (alfe-cad-lifecycle-rules, timeouts).
   (make-option-spec
    :longs '("--ready-timeout") :takes-arg-p t
    :handler (lambda (opts value name)
               (setf (cli-options-ready-timeout opts)
                     (parse-timeout value name))))
   ;; --cad-exit {quit,kill}: how a CAD alfe started ends after the run
   ;; (ALFE.BACKEND:*CAD-EXIT-MODE*).
   (make-option-spec
    :longs '("--cad-exit") :takes-arg-p t
    :handler (lambda (opts value name)
               (setf (cli-options-cad-exit opts)
                     (cond ((string-equal value "quit") :quit)
                           ((string-equal value "kill") :kill)
                           (t (error 'cli-usage-error
                                     :option name
                                     :message (format nil "~A expects quit or kill, not ~S"
                                                      name value)))))))
   (make-option-spec
    :longs '("--dry-run") :takes-arg-p nil
    :handler (lambda (opts value name)
               (declare (ignore value name))
               (setf (cli-options-dry-run-p opts) t)))
   (make-option-spec
    :longs '("--print-command") :takes-arg-p nil
    :handler (lambda (opts value name)
               (declare (ignore value name))
               (setf (cli-options-print-command-p opts) t)))
   ;; --on-error, --on-interrupt, --on-quit, --debugger-ui, --aldb-listen
   ;; and --aldb-stdio are the SHARED specs of *COMMON-OPTION-SPECS*: the
   ;; clautolisp program's, spelled, parsed and meant the same way
   ;; (debugger-public-interface-and-on-error.issue, pjb 2026-10-06). RUN
   ;; sets *ON-ERROR* from the parsed --on-error, and refuses the ones a CAD
   ;; backend cannot honour (CHECK-DEBUGGER-OPTIONS-FOR-BACKEND).
   (make-option-spec
    :longs '("--keep-workdir") :takes-arg-p nil
    :handler (lambda (opts value name)
               (declare (ignore value name))
               (setf (cli-options-keep-workdir-p opts) t)))
   (make-option-spec
    :longs '("--write-workdir-path") :takes-arg-p t
    :handler (lambda (opts value name)
               (declare (ignore name))
               (setf (cli-options-write-workdir-path opts) value)))
   ;; --cad-log FILE: the `log' encoding situation read back
   ;; (encoding-situations-cli-options). WRITE-CAD-LOG-IF-ASKED.
   (make-option-spec
    :longs '("--cad-log") :takes-arg-p t
    :handler (lambda (opts value name)
               (declare (ignore name))
               (setf (cli-options-cad-log opts) value)))
   ;; --result-file FILE (repeatable) / --cleanup-report FILE: the recorded
   ;; results and the owned-CAD cleanup report
   ;; (alfe-owned-cad-termination-after-recorded-results). CHECK-RESULT-FILES,
   ;; WRITE-CLEANUP-REPORT-IF-ASKED.
   (make-option-spec
    :longs '("--result-file") :takes-arg-p t
    :handler (lambda (opts value name)
               (declare (ignore name))
               (setf (cli-options-result-files opts)
                     (append (cli-options-result-files opts) (list value)))))
   (make-option-spec
    :longs '("--cleanup-report") :takes-arg-p t
    :handler (lambda (opts value name)
               (declare (ignore name))
               (setf (cli-options-cleanup-report opts) value)))
   ;; --- dribble (alfe-dribble.issue) -------------------------------
   ;; The slots live in the SHARED cli-options struct, which already
   ;; carried them ("clautolisp today, alfe planned"); only the specs
   ;; are per-program, because clautolisp's --dribble and alfe's differ
   ;; in what they record. Spelled exactly as clautolisp spells them --
   ;; a user who knows one knows the other.
   ;;
   ;; --dribble takes an OPTIONAL value: bare records into the default
   ;; timestamped file, --dribble=FILE into FILE (appended).
   (make-option-spec
    :longs '("--dribble") :shorts nil :takes-arg-p t :optional-arg-p t
    :environment :dribble
    :handler (lambda (opts value name)
               (declare (ignore name))
               (setf (clautolisp.autolisp-cli:cli-options-dribble opts)
                     (or value t))))
   (make-option-spec
    :longs '("--dribble-interactors") :shorts nil :takes-arg-p t
    :environment :dribble-interactors
    :handler (lambda (opts value name)
               (setf (clautolisp.autolisp-cli:cli-options-dribble-interactors opts)
                     (clautolisp.autolisp-cli:parse-dribble-interactors
                      value name))))))

(defparameter *alfe-option-specs* (%make-alfe-option-specs))

(setf alfe.plugin:*core-option-names-function*
      (lambda ()
        (loop for spec in (append *alfe-option-specs* *common-option-specs*)
              append (option-spec-longs spec))))

(defun %translate-action-cons (cons load-encoding)
  "Convert one (:KIND . PAYLOAD) cons produced by the shared parser
into the alfe.backend action object the rest of alfe consumes."
  (ecase (car cons)
    (:file        (action-load (cdr cons) :encoding load-encoding))
    (:expression  (action-eval (cdr cons)))
    (:interactive (action-interactive))
    (:main        (action-main (cdr cons)))
    (:quit        (action-quit))))

(defun parse-arguments (argv)
  "Parse ARGV (a list of strings, *without* the program name) into a
CLI-OPTIONS record. Pure: no I/O, no calls into the registry. The
caller can inspect the result, validate it (RESOLVE-BACKEND), or
build the action plan (PLAN-FROM-OPTIONS).

Internally delegates to clautolisp.autolisp-cli's spec-driven
parser with the union of *common-option-specs* + *alfe-option-specs* + the
options of the registered plug-ins (which the caller has loaded: see
LOAD-PLUGINS).
Post-translation steps fold env-var defaults in and rewrite the
action conses produced by the shared parser into alfe.backend
action objects so the rest of alfe (PLAN-FROM-OPTIONS, EVAL-PLAN,
etc.) sees the legacy shape. The transmit-options installer reads
through CLI-OPTIONS->TRANSMIT-BINDINGS-FOR-ALFE which translates
the action objects back to conses on the fly."
  (let* ((options (make-cli-options :host :cador))
         (specs (append *alfe-option-specs* (plugin-option-specs) *common-option-specs*)))
    (apply-env-defaults options)
    (parse-arguments-with-spec specs argv :initial-options options)
    ;; The options shared with clautolisp, and ALFE_CAD /
    ;; ALFE_BACKEND_VARIANT: ALFE_<X>, then AUTOLISP_<X>, for every option
    ;; group the command line left alone (cli-option-environment-defaults).
    (clautolisp.autolisp-cli:apply-environment-defaults options specs :alfe)
    ;; $AUTOLISP_BACKEND last: below every selector, ALFE_CAD included.
    (apply-autolisp-backend-default options)
    (setf (cli-options-actions options)
          (mapcar (lambda (a)
                    (%translate-action-cons
                     a (cli-options-load-encoding options)))
                  (cli-options-actions options)))
    ;; Command line, then environment, then default; the options of a
    ;; plug-in that is not active are refused here, as a usage error.
    (resolve-plugin-options options)
    ;; The aldb channel rules, as the clautolisp program applies them:
    ;; --aldb-stdio excludes --interactive and --aldb-listen.
    (clautolisp.autolisp-cli:validate-debugger-options options)
    options))

(defun %action-object-to-cons (action)
  "Inverse of %TRANSLATE-ACTION-CONS. Used by
CLI-OPTIONS->TRANSMIT-BINDINGS-FOR-ALFE to render the actions
slot in the shared parser's cons format so the runtime installer
(which doesn't know about alfe.backend) can render it as the
*AUTOLISP-ACTIONS* AutoLISP value."
  (ecase (action-kind action)
    (:load        (cons :file (getf (action-payload action) :path)))
    (:eval        (cons :expression (action-payload action)))
    (:interactive (cons :interactive t))
    (:main        (cons :main (action-payload action)))
    (:quit        (cons :quit t))))

(defun cli-options-transmit-bindings-for-alfe (options
                                               &key backend
                                                    (frontend "ALFE")
                                                    usage-text
                                                    version-text)
  "Wrap CLI-OPTIONS->TRANSMIT-BINDINGS so alfe's action-object
actions slot is rendered as the cons format the shared installer
expects. Returns the ((NAME-STRING VALUE) …) bindings list.

BACKEND is the engine identity (\"CLAUTOLISP\" / \"BRICSCAD\" /
\"AUTOCAD\") — what *AUTOLISP-BACKEND* will hold on the remote side.
FRONTEND is the tool identity (\"ALFE\") — what *AUTOLISP-FRONTEND*
will hold; alfe is the front-end driving the engine, so we default
it here. USAGE-TEXT becomes *AUTOLISP-HELP*."
  (let ((normalised (copy-cli-options options)))
    (setf (cli-options-actions normalised)
          (mapcar #'%action-object-to-cons (cli-options-actions options)))
    (clautolisp.autolisp-cli:cli-options->transmit-bindings
     normalised
     :backend backend
     :frontend frontend
     :usage-text usage-text
     :version-text version-text)))

;; STARTS-WITH-DOUBLE-DASH-P, SPLIT-LONG-OPTION, POP-REQUIRED,
;; OPTION-VALUE, CONSUME-LONG-OPTION moved into the shared parser
;; (clautolisp.autolisp-cli, source/parser.lisp). The shared parser
;; handles the long-option = sugar and short-option dispatch
;; uniformly across both tools.

;;; --- backend resolution ---------------------------------------------

(defun clautolisp-program-requirement (options)
  "Why the run OPTIONS describe needs the clautolisp PROGRAM -- not only the
engine alfe embeds -- as (VALUES OPTION REASON), or NIL when it does not.

The embedded engine is the clautolisp runtime; some of what `clautolisp'
offers is the program's own machinery, built around that runtime, and is not
in alfe's image (alfe-clautolisp-backend-semantic-parity.issue):

  --host cadtui         the UI-tree layer and its console interactor;
  an interactive run    the REPL: interactors, comma commands, the aldo
  (-i, or no action)    debugger an error breaks into, Control-C policy;
  --dribble[-interactors]  the recorder, which tees that REPL;
  --dcl gui / ncurses   the GUI and full-screen DCL renderers and their
                        selection (tui / auto are the line renderer in
                        both variants: the child's captured stdout is no TTY).

Rather than a second, poorer copy of each in alfe, such a run IS the program's:
the clautolisp backend runs it as the subprocess variant, so the default and
--backend subprocess behave identically by construction."
  (flet ((source (group option)
           ;; The option, or the environment variable that stood for it:
           ;; the user must be told what THEY wrote.
           (or (clautolisp.autolisp-cli:option-environment-source options group)
               option)))
    (cond ((eq (cli-options-host options) :cadtui)
           (let ((by (source :host "--host")))
             (values by (if (string= by "--host")
                            "the cadtui host (--host cadtui)"
                            (format nil "the cadtui host (~A=cadtui)" by)))))
          ((some (lambda (action) (eq (action-kind action) :interactive))
                 (plan-from-options options))
           (values "--interactive"
                   "an interactive session (-i, or no -l / -x / --main / FILE)"))
          ((clautolisp.autolisp-cli:cli-options-dribble options)
           (let ((by (source :dribble "--dribble")))
             (values by (if (string= by "--dribble")
                            "a recording (--dribble)"
                            (format nil "a recording (~A)" by)))))
          ((member (clautolisp.autolisp-cli:cli-options-dcl options) '(:gui :ncurses))
           (let ((by (source :dcl "--dcl"))
                 (mode (clautolisp.autolisp-cli:cli-options-dcl options)))
             (values by
                     (if (string= by "--dcl")
                         (format nil "the ~(~A~) DCL renderer (--dcl ~:*~(~A~))" mode)
                         (format nil "the ~(~A~) DCL renderer (~A=~:*~:*~(~A~))" mode by)))))
          (t nil))))

(defun %clautolisp-variant (options)
  "The clautolisp engine variant OPTIONS ask for: the --backend one, except
that a run needing the clautolisp PROGRAM's own machinery
(CLAUTOLISP-PROGRAM-REQUIREMENT: --host cadtui, an interactive session,
--dribble, --dcl gui/ncurses) is the program's, so it means the subprocess
variant. Asking for one of those and --backend direct together is a
contradiction, and a usage error."
  (let ((variant (cli-options-backend-variant options)))
    (multiple-value-bind (option reason) (clautolisp-program-requirement options)
      (cond ((null option) variant)
            ((eq variant :direct)
             (error 'cli-usage-error
                    :option option
                    :message (format nil "~A runs in the clautolisp executable, not in alfe's embedded engine: it cannot be combined with --backend direct (leave --backend out, or use --backend subprocess)"
                                     reason)))
            (t :subprocess)))))

(defun resolve-backend (options &key (detect-p t))
  "Apply the spec's backend-defaulting algorithm to OPTIONS. Returns
the registered backend instance to drive.

Algorithm (matches spec section \"Algorithme par défaut\"):
  1. Explicit --bricscad / --autocad / --clautolisp wins.
  2. Otherwise, $ALFE_BACKEND_OVERRIDE supplies a default for early
     adopters.
  3. Otherwise, $AUTOLISP_BACKEND supplies the legacy default. It is
     already in the slot by then (APPLY-AUTOLISP-BACKEND-DEFAULT, after
     argv, only when neither a selector nor $ALFE_BACKEND_OVERRIDE is
     set), so it reads as step 1 below.
  4. Otherwise, the default is :clautolisp — the in-process engine
     that ships with alfe and is available on every system. CAD
     backends are NEVER auto-selected: they require explicit
     --autocad / --bricscad (a host with both BricsCAD and
     AutoCAD installed got surprising and order-dependent results
     from the historical auto-detect; with this rule, `alfe` with
     no flags always means \"talk to the in-process clautolisp
     engine\").
  5. If the :clautolisp backend itself isn't registered (a
     stripped-down test image), the first registered backend
     wins; if there are none, signal BACKEND-NOT-AVAILABLE.

DETECT-P, when NIL, skips the DETECT call on the selected backend
— used by --dry-run, which prints the action plan but never
actually launches an engine. With DETECT-P NIL the function
returns the registered instance unconditionally. Without this
knob a host that doesn't have BricsCAD or AutoCAD installed would
fail `alfe --bricscad --dry-run -x \"(+ 1 2)\"` with exit 3 even
though no engine is actually needed — caught by the matching
conformance scenarios under tests/scenarios/{bricscad,cli}/."
  (let* ((selected (or (cli-options-backend options)
                       (let ((override (env-default :override)))
                         (when override
                           (parse-backend-symbol
                            override "$ALFE_BACKEND_OVERRIDE")))
                       ;; Default — no auto-detection of CADs.
                       ;; The :clautolisp engine ships with alfe and
                       ;; is always available; CADs need explicit
                       ;; opt-in via --autocad / --bricscad. If the
                       ;; :clautolisp key isn't registered (test
                       ;; image rebound *backends* to an echo-only
                       ;; map), fall back to the first registered
                       ;; backend below.
                       (when (find :clautolisp (list-backends))
                         :clautolisp))))
    (log-debug "resolve-backend: selected ~S (source: ~A)"
               selected
               (cond ((and (cli-options-backend options)
                           (assoc :backend (clautolisp.autolisp-cli:cli-options-environment-sources options)))
                      "$AUTOLISP_BACKEND")
                     ((cli-options-backend options) "explicit flag")
                     ((env-default :override)        "$ALFE_BACKEND_OVERRIDE")
                     (t                               "default :clautolisp")))
    (when selected
      (let ((backend (find-backend selected)))
        (unless backend
          (error 'backend-not-available
                 :backend selected
                 :message (format nil "Backend ~S is not registered."
                                  selected)))
        ;; When --backend subprocess is in play and the selected
        ;; backend is the clautolisp one, swap in a fresh instance
        ;; tagged with the requested variant. The registered backend
        ;; is the :direct default; we don't mutate it.
        (let ((variant (if (eq selected :clautolisp)
                           (%clautolisp-variant options)
                           (cli-options-backend-variant options))))
          (when (and (eq selected :clautolisp)
                     (member variant '(:subprocess :direct)))
            (when (find-symbol "MAKE-CLAUTOLISP-BACKEND"
                               '#:alfe.backend.clautolisp)
              (log-debug "resolve-backend: clautolisp variant = ~S" variant)
              (setf backend
                    (funcall (find-symbol "MAKE-CLAUTOLISP-BACKEND"
                                          '#:alfe.backend.clautolisp)
                             :variant variant)))))
        (return-from resolve-backend
          (if detect-p (detect backend) backend))))
    ;; Stripped-down test image: :clautolisp wasn't registered,
    ;; nothing else explicit chosen. Fall back to the first
    ;; registered backend (the FiveAM test image rebinds *backends*
    ;; to an echo-only map and expects the auto-resolver to pick
    ;; echo here).
    (let ((all (list-backends)))
      (dolist (key all)
        (let ((backend (find-backend key)))
          (cond
            (detect-p
             (handler-case
                 (return-from resolve-backend (detect backend))
               (backend-not-available () nil)))
            (t
             (return-from resolve-backend backend))))))
    (error 'backend-not-available
           :message "No backend registered.")))

;;; --- action plan ----------------------------------------------------

(defun %with-script-line-actions (actions lines)
  "ACTIONS with one :SCRIPT-LINE action per --script-line LINE, after the
others and before an explicit :QUIT: a CAD runs them from its command script
once alfe's session has ended, so they come last for every backend."
  (if (null lines)
      actions
      (let ((quit (member :quit actions :key #'action-kind)))
        (append (ldiff actions quit)
                (mapcar #'action-script-line lines)
                quit))))

(defun plan-from-options (options)
  "Return the ordered action plan from OPTIONS. PURE — does not
touch the filesystem.

The CLI-supplied actions (-l / -x / --main / positional) run in
command-line order. A synthetic terminator is appended depending
on what the user expressed:

  * The user explicitly requested -i / :interactive → no terminator;
    the backend will hand control to its REPL once the queue drains.
  * The user explicitly requested --quit / :quit → no terminator;
    their :quit already terminates the queue.
  * The user supplied content actions (-l / -x / --main / positional)
    but neither -i nor --quit → append :quit so the backend exits
    cleanly after the last action (batch mode, current behaviour).
  * The user supplied no content actions at all (e.g. plain `alfe')
    → append :interactive. Per command-line-option-ammendment.issue,
    `alfe' alone drops into the REPL the same way `clautolisp' does,
    because the init-file loads in EFFECTIVE-PLAN are machinery,
    not user intent.

This function is a pure transformation of OPTIONS; tests can
inspect it without worrying about user init files on the test
host. The init-file prepending lives in EFFECTIVE-PLAN below — it
walks the filesystem, so only the live run path + the dry-run
renderer go through it."
  (let* ((actions (%with-script-line-actions
                   (copy-list (cli-options-actions options))
                   (cli-options-script-lines options)))
         (has-content
           (some (lambda (a) (member (action-kind a) '(:load :eval :main :script-line)))
                 actions))
         (has-interactive
           (or (cli-options-interactive-p options)
               (some (lambda (a) (eq (action-kind a) :interactive)) actions)))
         (has-quit
           (or (cli-options-quit-p options)
               (some (lambda (a) (eq (action-kind a) :quit)) actions))))
    ;; --detached (alfe-detached-mode): the session is left for a GUI driver
    ;; after the start-up actions, and the --at-resume forms run once it is
    ;; resumed, before the usual end. Combined with -i, a usage error (see
    ;; VALIDATE-DETACHED-OPTIONS).
    (when (cli-options-detached-p options)
      (let ((detach (cons (action-detach
                           :then (cli-options-detached-then options)
                           :timeout (cli-options-detached-timeout options))
                          (mapcar #'action-eval (cli-options-at-resume options))))
            (quit (position :quit actions :key #'action-kind)))
        ;; Before an explicit --quit, which ends the queue.
        (setf actions (if quit
                          (append (subseq actions 0 quit) detach (subseq actions quit))
                          (append actions detach))))
      (setf has-content t))
    (cond
      ;; User explicitly asked for REPL or quit — keep queue as-is.
      ((or has-interactive has-quit) actions)
      ;; User has content actions but neither -i nor --quit —
      ;; append :quit so the backend exits after the last action
      ;; (batch mode).
      (has-content (append actions (list (action-quit))))
      ;; No user actions of any kind — implicit -i: drop into REPL.
      (t (append actions (list (action-interactive)))))))

(defun resolve-init-file-actions (options)
  "Walk the alfe init-file stems and return a list of (:load PATH)
actions, one per existing file in stem-list order. Returns NIL
when --no-init is set OR $AUTOLISP_NO_INIT / $ALFE_NO_INIT gate
the lookup."
  (when (no-init-requested-p (cli-options-no-init-p options)
                             "ALFE_NO_INIT")
    (return-from resolve-init-file-actions nil))
  (loop for path in (find-init-files *default-alfe-stems*)
        collect (action-load (namestring path)
                             :encoding (cli-options-load-encoding options))))

(defun effective-plan (options)
  "Return the action plan that will actually be handed to the
backend: init-file loads first (when the lookup is not gated),
then PLAN-FROM-OPTIONS. Touches the filesystem (via
RESOLVE-INIT-FILE-ACTIONS); intended for the live run path and
the dry-run renderer."
  ;; Hook :plan sees the whole plan — init files, user actions and the
  ;; terminator — so a plug-in can put actions in front of everything (EPUREE
  ;; does), and --dry-run shows what it did.
  (run-hook :plan
            (append (resolve-init-file-actions options)
                    (plan-from-options options))))

;;; --- dry-run renderer ----------------------------------------------

(defun render-action (action)
  (let ((kind (action-kind action))
        (payload (action-payload action)))
    (case kind
      (:load        (format nil "load ~S" (getf payload :path)))
      (:eval        (format nil "eval ~S" payload))
      (:main        (format nil "main ~A" payload))
      (:interactive "interactive")
      (:quit        "quit"))))

(defun emit-dry-run (options backend &optional (stream *standard-output*))
  (format stream "~&alfe --dry-run~%")
  (format stream "  backend:   ~A~%" (alfe.backend:backend-name backend))
  (format stream "  dialect:   ~A~%" (cli-options-dialect options))
  (format stream "  host:      ~A~%" (cli-options-host options))
  (format stream "  mode:      ~A~%" (cli-options-mode options))
  (format stream "  workdir:   ~A~%" (or (cli-options-workdir options) "<auto>"))
  (format stream "  actions:~%")
  (dolist (action (effective-plan options))
    (format stream "    - ~A~%" (render-action action)))
  (dolist (line (run-hook :dry-run-report nil))
    (format stream "  ~A~%" line))
  (finish-output stream))

;;; --- --print-command ------------------------------------------------
;;;
;;; --print-command stages a run for real (workdir, run-common.lsp,
;;; run.scr / bridge script, …) and prints the CAD command line alfe
;;; WOULD spawn, instead of spawning it. It is the debugging companion
;;; to --dry-run: --dry-run resolves nothing and touches no disk;
;;; --print-command resolves the engine, writes the launch artefacts,
;;; and therefore prints the exact argv, binary path included.
;;;
;;; The printed line goes to *STANDARD-OUTPUT* ALONE (no banner), so
;;; `cmd=$(alfe --print-command --bricscad …)` is usable directly;
;;; everything else is logged at :verbose.

(defparameter +shell-safe-characters+
  "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_@%+=:,./-"
  "Characters that need no quoting in a POSIX shell word. Deliberately
conservative: anything outside this set sends the argument through
single-quote escaping.")

(defun shell-quote-argument (string)
  "Quote STRING for a POSIX shell (sh/bash). Uses single quotes, with
the standard `'\\''` trick for an embedded single quote, so the result
is safe for any byte sequence."
  (if (and (plusp (length string))
           (every (lambda (char) (find char +shell-safe-characters+)) string))
      string
      (with-output-to-string (out)
        (write-char #\' out)
        (loop for char across string
              do (if (char= char #\')
                     (write-string "'\\''" out)
                     (write-char char out)))
        (write-char #\' out))))

(defun windows-quote-argument (string)
  "Quote STRING for a Windows command line (cmd.exe / PowerShell's
argument mode). Double quotes are the only portable grouping there;
we quote whenever the argument holds whitespace or a shell
metacharacter, and escape an embedded double quote as \\\"."
  (if (and (plusp (length string))
           (notany (lambda (char)
                     (or (member char '(#\Space #\Tab #\Newline))
                         (find char "&|<>^\"'`,;=()%!")))
                   string))
      string
      (with-output-to-string (out)
        (write-char #\" out)
        (loop for char across string
              do (when (char= char #\") (write-char #\\ out))
                 (write-char char out))
        (write-char #\" out))))

(defun quote-command-argument (string &optional os)
  "Quote STRING for OS's shell (:WINDOWS → cmd rules, anything else →
POSIX rules). OS defaults to the host OS as ALFE.BACKEND.CAD-COMMON
sees it — resolved at call time because that package loads after this
file, and because the test suite overrides it."
  (let ((os (or os (uiop:symbol-call :alfe.backend.cad-common :host-os))))
    (if (eq os :windows)
        (windows-quote-argument string)
        (shell-quote-argument string))))

(defun format-launch-command (argv &optional os)
  "Render ARGV (binary in CAR) as one shell-ready command line, each
element quoted for OS. This is what --print-command writes to stdout."
  (format nil "~{~A~^ ~}"
          (mapcar (lambda (argument) (quote-command-argument argument os))
                  argv)))

;;; --- top-level RUN --------------------------------------------------

;;; --- G1: the `terminal` situation encoding -- the code is shared ---------
;;; (clautolisp.autolisp-cli, terminal.lisp) since the clautolisp tool applies
;;; -Eterminal to its own streams too; these keep alfe's names.

(defun console-is-terminal-p (options)
  "True when the `console' situation of OPTIONS' run is alfe's own terminal:
the selected backend is the clautolisp engine (the default, as in
RESOLVE-BACKEND), whose console is in-process -- the same stream as the
terminal. A CAD backend (--autocad / --bricscad, or --cad naming one, or an
$ALFE_BACKEND_OVERRIDE) has a console DEVICE of its own, which -Econsole
describes; it must not reconfigure alfe's terminal then. Decided from OPTIONS
alone because the terminal is reconfigured before the backend is resolved."
  (let ((selected
          (or (cli-options-backend options)
              ;; --cad is resolved later (apply-cad-selection); it names a
              ;; CAD program, so treat it as one.
              (and (cli-options-cad options) :cad)
              (let ((override (env-default :override)))
                (and override
                     (ignore-errors
                      (parse-backend-symbol override "$ALFE_BACKEND_OVERRIDE"))))
              :clautolisp)))
    (eq selected :clautolisp)))

(defun terminal-encoding-plan (options)
  (clautolisp.autolisp-cli:terminal-encoding-plan
   options :fold-console (console-is-terminal-p options)))

(defun apply-terminal-encoding (options)
  (clautolisp.autolisp-cli:apply-terminal-encoding
   options :tool "alfe" :fold-console (console-is-terminal-p options)))

;;; --- section 6 point 1: one START-ENGINE keyword per situation -----------
;;;
;;; START-ENGINE used to receive only the two legacy mirrors (:load-encoding =
;;; source, :io-encoding = terminal). SITUATION-ENGINE-KEYWORDS resolves every
;;; situation x direction once, here, with the right resolver per boundary:
;;;   - source / file / log / terminal: CLI-SITUATION-ENCODING -- the bare -E
;;;     reaches them (they are ours, or follow our choice);
;;;   - console / cadstdio: CLI-SITUATION-ENCODING-EXPLICIT -- only an option
;;;     naming them; a bare -E must not reach a product-fixed boundary (a
;;;     blanket -E UTF-8 once made alfe read accoreconsole's UTF-16LE pipe as
;;;     UTF-8).
;;; The terminal pair folds an explicit -Econsole in when the console IS the
;;; terminal (CONSOLE-IS-TERMINAL-P: the clautolisp engine), with the same
;;; precedence as the terminal plan, so what alfe applies to its own streams
;;; and what it forwards to a clautolisp child agree.

(defun situation-engine-keywords (options &key
                                            (console-is-terminal-p
                                             (and options
                                                  (console-is-terminal-p options))))
  "The START-ENGINE keyword plist for every encoding situation of OPTIONS (a
cli-options record, or NIL -> every value NIL): :SOURCE-ENCODING
:FILE-READ-ENCODING :FILE-WRITE-ENCODING :CONSOLE-IN-ENCODING
:CONSOLE-OUT-ENCODING :CADSTDIO-IN-ENCODING :CADSTDIO-OUT-ENCODING
:LOG-ENCODING :TERMINAL-IN-ENCODING :TERMINAL-OUT-ENCODING. Each value is the
canonical encoding name the user asked for, or NIL (the backend default)."
  (flet ((all (situation &optional direction)
           (and options (cli-situation-encoding options situation direction)))
         (explicit (situation &optional direction)
           (and options
                (cli-situation-encoding-explicit options situation direction)))
         (terminal (direction)
           (and options
                (clautolisp.autolisp-cli:terminal-situation-encoding
                 options direction :fold-console console-is-terminal-p))))
    (list :source-encoding       (all "source")
          :file-read-encoding    (all "file" "read")
          :file-write-encoding   (all "file" "write")
          :console-in-encoding   (explicit "console" "in")
          :console-out-encoding  (explicit "console" "out")
          :cadstdio-in-encoding  (explicit "cadstdio" "in")
          :cadstdio-out-encoding (explicit "cadstdio" "out")
          :log-encoding          (all "log")
          :terminal-in-encoding  (terminal "in")
          :terminal-out-encoding (terminal "out"))))

(defun windows-console-code-page (external-format)
  (clautolisp.autolisp-cli:windows-console-code-page external-format))

;;; --- G2: the `console` encoding alfe DECODES the CAD's output AS ---
;;;
;;; The file-IPC drain (drain-stdout/-stderr → decode-console-octets) reads
;;; the CAD's console/stdout bytes back through the protocol channel files.
;;; RESOLVED-CONSOLE-ENCODING picks the codec from the resolved `console`
;;; (then `cadstdio`) situation; NIL from the CLI → :AUTO, i.e. the robust
;;; auto-detect cascade — the behaviour-preserving default. A per-backend
;;; default (accoreconsole → true UTF-16LE) is deliberately NOT forced here
;;; yet: that flip waits on real-runner verification (Phase 2 plan).
;;;
;;; Only an option NAMING the console / cadstdio counts (the EXPLICIT
;;; resolver): the bare -E / --encoding no longer reaches the BricsCAD drain.
;;; It used to -- -E UTF-8, meant for the source files and alfe's terminal,
;;; forced the drain to UTF-8 over the auto-detect cascade that reads a
;;; BricsCAD/Windows cp1252 drain (E3) correctly. AutoCAD already had this
;;; rule (%AUTOCAD-REQUESTED-STDIO-ENCODING); both CAD drains now agree.
(defun resolved-console-encoding (options)
  "The encoding alfe should decode the CAD console output AS — the explicitly
requested `console`-out / `console` / `cadstdio`-out / `cadstdio` situation,
or :AUTO when none was requested (a bare -E does not count)."
  (or (and options
           (or (cli-situation-encoding-explicit options "console" "out")
               (cli-situation-encoding-explicit options "cadstdio" "out")))
      :auto))

;;; --- backend selection: resolve --cad DENOTATION ---
;;;
;;; --cad names a specific installed CAD by its canonical denotation. It is
;;; resolved here (not at parse time) because the autocad→acad/accoreconsole
;;; choice depends on the fully-parsed --mode. Resolution sets the backend and
;;; overrides that backend's discovery by exporting its $*_EXE env var to the
;;; chosen path (the DETECT methods already prefer $*_EXE), so no backend code
;;; needs to change. alfe.backend.cad-common loads after this file, so its
;;; functions are reached via UIOP:SYMBOL-CALL.

(defun %default-mode (options mode)
  "Set --mode to MODE unless the user already chose one explicitly."
  (when (eq (cli-options-mode options) :auto)
    (setf (cli-options-mode options) mode)))

(defun apply-cad-selection (options)
  "Resolve --cad DENOTATION (if given) to an installed CAD program, set the
backend, and point the backend's discovery at the chosen executable. A
denotation that matches nothing is a usage error listing the way to see them."
  (let ((den (cli-options-cad options)))
    (when den
      (let* ((programs (uiop:symbol-call :alfe.backend.cad-common
                                         :discover-cad-programs))
             (program (uiop:symbol-call :alfe.backend.cad-common
                                        :resolve-cad-denotation den programs
                                        :mode (cli-options-mode options))))
        (unless program
          (error 'cli-usage-error
                 :option "--cad"
                 :message (format nil "unknown CAD program ~S (see --list-cad-programs)"
                                  den)))
        (let ((kind (uiop:symbol-call :alfe.backend.cad-common :cad-program-kind program))
              (path (uiop:symbol-call :alfe.backend.cad-common :cad-program-path program)))
          (log-verbose "cli: --cad ~S -> ~A ~A"
                       den
                       (uiop:symbol-call :alfe.backend.cad-common
                                         :cad-program-denotation program)
                       path)
          (ecase kind
            (:acad          (%set-backend-checked options :autocad "--cad")
                            (setf (uiop:getenv "AUTOCAD_EXE") path)
                            (%default-mode options :automation))
            (:accoreconsole (%set-backend-checked options :autocad "--cad")
                            (setf (uiop:getenv "AUTOCAD_ACCORECONSOLE") path)
                            (%default-mode options :batch))
            (:bricscad      (%set-backend-checked options :bricscad "--cad")
                            (setf (uiop:getenv "BRICSCAD_EXE") path))
            (:clautolisp    (%set-backend-checked options :clautolisp "--cad"))))))))

(defun apply-cad-instance-policy (options)
  "Settle whether a CAD run LAUNCHES a new instance or ATTACHES to a running
one (alfe-cad-launch-new-by-default, pjb 2026-10-23).

Launching is the default: a batch run -- CI above all -- must not land in a
CAD somebody else is using, and must not run beside another instance. Attaching
is asked for explicitly, with --backend attach (the running instance) or
--attach-pid PID (that one). An attach goes through the CAD's automation
interface, so it implies --mode automation; --mode batch always starts its own
CAD process, so the two together are a usage error rather than a silent launch.
--attach-pid with --backend launch, or with a backend that is not a CAD, is
one too."
  (let ((pid (cli-options-attach-pid options))
        (cad-p (member (cli-options-backend options) '(:autocad :bricscad))))
    (when pid
      (when (eq (cli-options-backend-variant options) :launch)
        (error 'cli-usage-error
               :option "--attach-pid"
               :message "--attach-pid attaches to a running CAD; it cannot be combined with --backend launch"))
      (unless cad-p
        (error 'cli-usage-error
               :option "--attach-pid"
               :message "--attach-pid names a running CAD: it needs --autocad, --bricscad or --cad"))
      (setf (cli-options-backend-variant options) :attach))
    (when (and cad-p (eq (cli-options-backend-variant options) :attach))
      (case (cli-options-mode options)
        (:auto (setf (cli-options-mode options) :automation))
        (:batch
         (error 'cli-usage-error
                :option (if pid "--attach-pid" "--backend attach")
                :message "attaching to a running CAD goes through its automation interface (COM on Windows, AppleScript on macOS): it cannot be combined with --mode batch, which always starts a new CAD process"))))
    options))

(defun %print-alfe-backtrace (condition stream)
  "Dump CONDITION and the live CL backtrace to STREAM. Used by the
--on-error debug|ignore policies; portable across SBCL and CCL, and a
no-op note elsewhere."
  (format stream "~&alfe[on-error]: ~A~%~%Backtrace:~%" condition)
  (ignore-errors
   #+sbcl (sb-debug:print-backtrace :stream stream :count 200)
   #+ccl  (ccl:print-call-history :stream stream :detailed-p nil)
   #-(or sbcl ccl)
   (format stream "  (no backtrace: unsupported CL implementation)~%"))
  (finish-output stream))

(defun %load-installed-plugins (argv version)
  "Load the plug-ins ARGV allows: --no-plugins (or $ALFE_NO_PLUGINS) loads
none and forgets any registered before; --plugin-path adds roots."
  (multiple-value-bind (directories none) (prescan-plugin-arguments argv)
    (cond ((alfe.plugin:plugins-disabled-p none)
           (alfe.plugin:reset-plugins))
          (t
           (load-plugins :directories directories
                         :version (or version "0.0.0"))))))

(defun %compile-plugin-command (file version)
  "--compile-plugin FILE: compile FILE for this alfe, print where, and return
the exit status: 0, EX_NOINPUT (66) when FILE cannot be opened, EX_DATAERR
(65) when it does not compile (or is not named NAME.lisp)."
  (handler-case
      (let ((output (compile-plugin file :version (or version "0.0.0"))))
        (format t "~&~A~%" (uiop:native-namestring output))
        (finish-output)
        clautolisp.sysexits:+ex-ok+)
    (error (condition)
      (format *error-output* "~&alfe: --compile-plugin: ~A~%" condition)
      (if (typep condition 'file-error)
          clautolisp.sysexits:+ex-noinput+
          clautolisp.sysexits:+ex-dataerr+))))

(defun %condition-phase (condition)
  (typecase condition
    (cli-usage-error :usage)
    (backend-error (alfe.error:backend-error-phase condition))
    (t :internal)))

(defun %report-error-to-plugins (condition)
  "Hook :error, at the point of the error (before any unwinding, so the
--on-error backtrace is untouched). A failing handler must not mask the
error it was told about."
  (handler-case (run-hook :error condition :phase (%condition-phase condition))
    (error (failure)
      (log-debug "cli: hook :error failed: ~A" failure))))

(defmacro %with-error-hook (&body body)
  `(handler-bind ((error #'%report-error-to-plugins))
     ,@body))

(defun run (argv &key version)
  "alfe entry point. ARGV is the argument list *without* the program
name; VERSION is the version string printed by --version. Returns an
integer exit code; the executable's MAIN wraps this and calls UIOP:QUIT
with the result.

The exit statuses are the <sysexits.h> codes (sysexits-exit-statuses.issue;
the table is in the alfe specification, Exit status):
  0  — success
  1  — the user's AutoLISP program failed
  N  — the program's own (exit N) / (quit N) / autolisp-set-status N
  64..78 — the condition that stopped the run, mapped by
       ALFE.ERROR:EXIT-CODE-FOR-CONDITION (EX_USAGE for a usage error,
       EX_UNAVAILABLE for an engine that is not there, ...)"
  (handler-case
      (let ((*on-error* :quit))
        (handler-bind
            ((error (lambda (condition)
                      (when (member *on-error* '(:debug :ignore))
                        (%print-alfe-backtrace condition *error-output*)))))
        (let ((options (progn
                         ;; Plug-ins first: their options are what the
                         ;; parser must accept.
                         (%load-installed-plugins argv version)
                         (let ((options (parse-arguments argv)))
                           ;; --on-error also governs how alfe reports its
                           ;; OWN unexpected conditions (see *ON-ERROR*).
                           (setf *on-error*
                                 (or (clautolisp.autolisp-cli:cli-options-on-error
                                      options)
                                     :quit))
                           options))))
        (cond
          ((cli-options-help-p options)
           (print-usage)
           0)
          ((cli-options-version-p options)
           (print-version (or version "0.0.0"))
           0)
          ((cli-options-list-encodings-p options)
           (clautolisp.autolisp-cli:print-encodings)
           0)
          ((cli-options-list-dialects-p options)
           (clautolisp.autolisp-cli:print-dialects)
           0)
          ((cli-options-list-hosts-p options)
           ;; The shared parser has always ACCEPTED --list-hosts and set
           ;; this slot; with no branch here alfe fell through to its REPL
           ;; instead of answering (alfe-list-hosts-ignored). ALIASES NIL:
           ;; alfe takes cador, cadtui and nihil and nothing else, so the
           ;; shared note about mock / null / none would name spellings it
           ;; refuses.
           (clautolisp.autolisp-cli:print-hosts :aliases nil)
           0)
          ((cli-options-list-situations-p options)
           (clautolisp.autolisp-cli:print-situations
            :backend (cli-options-backend options))
           0)
          ((cli-options-list-cad-programs-p options)
           ;; alfe.backend.cad-common loads AFTER this file (concrete backends
           ;; self-register at runtime; cli never names their packages), so
           ;; resolve PRINT-CAD-PROGRAMS at call time.
           (uiop:symbol-call :alfe.backend.cad-common :print-cad-programs)
           0)
          ((cli-options-probe-gui-p options)
           ;; Same late-resolution as --list-cad-programs: the GUI probe lives
           ;; in alfe.backend.cad-common, which loads after this file.
           (uiop:symbol-call :alfe.backend.cad-common :print-gui-availability)
           0)
          ((cli-options-list-plugins-p options)
           (print-plugins)
           0)
          ((cli-options-compile-plugin options)
           (%compile-plugin-command (cli-options-compile-plugin options) version))
          ((progn (validate-detached-options options)
                  (cli-options-session-dir options))
           ;; A GUI driver's client of a detached session: no backend.
           (uiop:symbol-call :alfe.backend.cad-common :run-session-client options))
          (t
           (set-level (cli-options-verbosity options))
           ;; G1: apply the resolved `terminal` encoding to alfe's OWN
           ;; standard streams FIRST — before any output (the debug dump,
           ;; the colour probe, the plan) so the whole run honours it. A
           ;; no-op unless -Eterminal[-in|-out] was given.
           (apply-terminal-encoding options)
           ;; Resolve --cad DENOTATION -> backend + $*_EXE override (needs
           ;; --mode, which is now parsed). No-op unless --cad was given.
           (apply-cad-selection options)
           ;; Launch a new CAD (the default) or attach to a running one.
           (apply-cad-instance-policy options)
           ;; Once the log level is set, dump the resolved option
           ;; surface at :debug so a `--debug` run shows what the
           ;; parser decided. Mirrors the bash autolisp script's
           ;; startup "[DEBUG] OS=…" dump.
           (log-debug "cli: version ~A" (or version "0.0.0"))
           (log-debug "cli: backend ~S, dialect ~S, host ~S, mode ~S"
                      (cli-options-backend options)
                      (cli-options-dialect options)
                      (cli-options-host options)
                      (cli-options-mode options))
           (log-debug "cli: load-encoding ~S, io-encoding ~S, no-color-p ~A"
                      (cli-options-load-encoding options)
                      (cli-options-io-encoding options)
                      (cli-options-no-color-p options))
           (log-debug "cli: actions = ~D"
                      (length (cli-options-actions options)))
           ;; Colour policy is computed once, against *standard-output*
           ;; as it stood when the CLI started, and bound for the
           ;; duration of the run. The binding covers both the
           ;; in-process clautolisp backend (which prints AutoLISP
           ;; values directly from this process and therefore sees
           ;; *COLOR-OUTPUT*) and the dry-run renderer below. For
           ;; subprocess backends the runtime in the child does its
           ;; own probe; we additionally export $NO_COLOR=1 to the
           ;; child env when the parent's policy is off, so the
           ;; child's probe agrees with the parent.
           (let* ((color-policy
                    (clautolisp.autolisp-runtime:resolve-color-policy
                     :no-color-flag (cli-options-no-color-p options))))
             (when (and (null color-policy)
                        (or (cli-options-no-color-p options)
                            (clautolisp.autolisp-runtime:env-no-color-set-p)))
               ;; Make the off-policy explicit to any subprocess —
               ;; child can't observe our --no-color flag directly.
               (setf (uiop:getenv "NO_COLOR") "1"))
             (let ((clautolisp.autolisp-runtime:*color-output* color-policy))
               ;; --dry-run resolves the backend by *name* only (no
               ;; engine probe), so an `alfe --bricscad --dry-run …`
               ;; invocation on a host without BricsCAD still prints
               ;; the action plan and exits 0 — matching the user
               ;; intent of "show me what would happen" rather than
               ;; "verify the engine works".
               (with-run-context (options :version version)
                 (%with-error-hook
                   (run-hook :cli-parsed options)
                   (let ((backend (%resolve-backend-watched options)))
                     ;; The debugger options a CAD backend cannot honour are
                     ;; refused, never silently ignored -- dry run included.
                     (check-debugger-options-for-backend
                      options (alfe.backend:backend-name backend))
                     (check-detached-options-for-backend
                      options (alfe.backend:backend-name backend))
                     ;; From here the run's backend is the one really chosen
                     ;; (an $ALFE_BACKEND_OVERRIDE, a default), which is what
                     ;; a plug-in's :applies-to is matched against.
                     (setf (alfe.plugin:context-backend alfe.plugin:*context*)
                           (alfe.backend:backend-name backend))
                     (run-hook :backend-selected backend
                               :options options
                               :dry-run-p (cli-options-dry-run-p options))
                     (cond
                       ((cli-options-dry-run-p options)
                        (emit-dry-run options backend)
                        0)
                       ((cli-options-print-command-p options)
                        (print-command-plan options backend :version-text version))
                       (t
                        (run-plan options backend :version-text version)))))))))))))
    ;; One report, one mapping for every error that ends the run
    ;; (sysexits-exit-statuses.issue).
    (error (condition)
      (format *error-output* "~&alfe: ~A~%" condition)
      (exit-code-for-condition condition))))

;;; --- detached mode (alfe-detached-mode): option combinations ------------

(defun validate-detached-options (options)
  "Signal a CLI-USAGE-ERROR for an impossible --detached / --session
combination. Pure: no backend is needed."
  (flet ((usage (option message)
           (error 'cli-usage-error :option option :message message)))
    (let ((detached (cli-options-detached-p options))
          (session (cli-options-session-dir options))
          (post (cli-options-post-p options))
          (result (cli-options-result-request options))
          (wait (cli-options-result-wait options)))
      (unless detached
        (cond ((cli-options-detached-then options)
               (usage "--then" "--then needs --detached."))
              ((cli-options-detached-timeout options)
               (usage "--detached-timeout" "--detached-timeout needs --detached."))
              ((cli-options-at-resume options)
               (usage "--at-resume" "--at-resume needs --detached."))))
      (when detached
        (when (or (cli-options-interactive-p options)
                  (some (lambda (a) (eq (action-kind a) :interactive))
                        (cli-options-actions options)))
          (usage "--detached" "--detached cannot go with -i: the session is left to a GUI driver."))
        (when (eq (cli-options-mode options) :batch)
          (usage "--detached" "--detached needs the automation mode: in batch mode the CAD's script quits as soon as the protocol loop is left."))
        (when session
          (usage "--session" "--session is a driver's client of a detached run, not a run.")))
      (cond ((and (or post result wait) (null session))
             (usage (cond (post "--post") (result "--result") (t "--wait"))
                    "--post, --result and --wait need --session WORKDIR."))
            ((and session (not (or post result)))
             (usage "--session" "--session needs --post or --result N."))
            ((and post result)
             (usage "--post" "--post and --result are two separate calls."))
            ((and wait (not result))
             (usage "--wait" "--wait goes with --result N."))))))

(defun check-detached-options-for-backend (options backend-name)
  "--detached frees a CAD's GUI: under another backend, a usage error."
  (when (and (cli-options-detached-p options)
             (not (member backend-name '(:autocad :bricscad))))
    (error 'cli-usage-error
           :option "--detached"
           :message (format nil "--detached needs a CAD backend (--autocad or --bricscad), not ~(~A~)."
                            backend-name))))

(defparameter +cad-refused-debugger-options+
  '("--on-interrupt" "--on-quit" "--debugger-ui" "--aldb-listen" "--aldb-stdio")
  "The debugger options a CAD backend (--autocad / --bricscad) refuses. They
configure aldo, the clautolisp engine's debugger, and the AutoLISP of a CAD runs
in the CAD, with no aldo: honouring them is impossible and ignoring them would
lie. --on-error is not among them: under every backend it also governs how
alfe reports its own unexpected conditions (*ON-ERROR*).")

(defun check-debugger-options-for-backend (options backend-name)
  "Signal a CLI-USAGE-ERROR when OPTIONS carry a debugger option the backend
BACKEND-NAME cannot honour (+CAD-REFUSED-DEBUGGER-OPTIONS+ under a CAD
backend). The clautolisp backend honours them all, in both variants."
  (when (member backend-name '(:autocad :bricscad))
    (let ((refused (remove-if-not
                    (lambda (name)
                      (member name +cad-refused-debugger-options+ :test #'string=))
                    (clautolisp.autolisp-cli:given-debugger-options options))))
      (when refused
        (error 'cli-usage-error
               :option (format nil "~{~A~^, ~}" refused)
               :message
               (format nil "~:[this option configures~;these options configure~] ~
aldo, the debugger of the clautolisp engine; the ~(~A~) backend runs AutoLISP in ~
the CAD, which has no aldo (use --clautolisp, or drop ~:[it~;them~])"
                       (rest refused) backend-name (rest refused)))))))

(defun effective-dialect (options)
  "Resolve the dialect to run, per alfe-clautolisp-dialect.issue point 1.
A CAD backend imposes its own dialect and IGNORES --dialect; the
clautolisp backend (the default) HONOURS --dialect, defaulting to
clautolisp. Because the backend selectors only set the backend, --dialect
takes effect regardless of option order."
  (case (cli-options-backend options)
    (:autocad  :autocad-2026)
    (:bricscad :bricscad-v26)
    ;; :clautolisp or nil (default backend): honour --dialect, whose
    ;; slot defaults to :clautolisp when the user gave no --dialect.
    (t (cli-options-dialect options))))

(defun %session-dwg (options backend workdir)
  "The drawing the session starts on: with --template NAME|PATH a copy of
that template in WORKDIR (alfe-template-option) -- looked up in the folders
of the backend's CAD, or of the dialect's product under clautolisp --
else --dwg. An unknown template fails the run with the templates found
listed (EX_NOINPUT), and so does a --dwg naming no file under the BricsCAD
backend, which would otherwise start on the cached template or a new
drawing, silently (deferred-alfe-bricscad-ignores-dwg-option; that issue keeps
AutoCAD's and clautolisp's drawing selection unchanged -- the clautolisp
engine refuses a missing drawing itself, with the same status)."
  (let ((template (cli-options-template options)))
    (if (null template)
        (let ((dwg (cli-options-dwg options)))
          (when (and dwg
                     (eq (alfe.backend:backend-name backend) :bricscad)
                     (not (probe-file dwg)))
            (error 'clautolisp.autolisp-cli:cli-error
                   :option "--dwg"
                   :status clautolisp.sysexits:+ex-noinput+
                   :message (format nil "no drawing ~A" dwg)))
          dwg)
        (let* ((name (alfe.backend:backend-name backend))
               (product (if (member name '(:autocad :bricscad))
                            name
                            (ignore-errors
                             (clautolisp.autolisp-reader:autolisp-dialect-product
                              (clautolisp.autolisp-reader:find-autolisp-dialect
                               (effective-dialect options))))))
               (source (alfe.template:find-template template product)))
          (unless source
            (error 'clautolisp.autolisp-cli:cli-error
                   :option "--template"
                   :status clautolisp.sysexits:+ex-noinput+
                   :message (format nil "no template named ~A~@[ for ~(~A~)~]; the templates found:~:[ none~;~:*~{~%    ~A~}~]"
                                    template product
                                    (mapcar #'uiop:native-namestring
                                            (alfe.template:list-templates product)))))
          (uiop:native-namestring (alfe.template:copy-template source workdir))))))

(defun %write-workdir-path-file (options workdir)
  "If --write-workdir-path FILE was given, write WORKDIR's absolute path to
FILE (one line). Best-effort: a write failure is logged, never fatal — the
run must proceed even if the caller's path-capture file is unwritable."
  (let ((path (cli-options-write-workdir-path options)))
    (when path
      (handler-case
          (with-open-file (out path :direction :output
                                    :if-exists :supersede
                                    :if-does-not-exist :create)
            (write-line (namestring (truename workdir)) out))
        (error (e)
          (log-verbose "cli: could not write workdir path to ~S: ~A" path e))))))

(defun %safe-hook (name value &rest details)
  "Run the hook NAME during teardown. An error in a handler is reported, not
propagated: shutdown and cleanup must still happen, and the run's own
outcome must not be replaced by a plug-in's teardown failure."
  (handler-case (apply #'run-hook name value details)
    (error (condition)
      (format *error-output* "~&alfe: warning: hook ~S failed: ~A~%"
              name condition)
      nil)))

(defun %eval-plan-with-hooks (session plan)
  "Evaluate PLAN through EVAL-PLAN-WITH-ACTION-HOOKS, calling :pre-action and
:post-action around each action. Used only when an active plug-in registered
one of the two hooks. How the actions are separated is the backend's business:
the CAD backends evaluate the plan one action at a time and stop at the first
that fails; the clautolisp backend, in both variants, stops at the action
boundaries of the ONE run it would make without hooks, so the run -- its state,
output, stopping point and exit status -- is the same with or without a
plug-in (alfe-clautolisp-backend-semantic-parity.issue)."
  (let ((count (length plan)))
    (eval-plan-with-action-hooks
     session plan
     (lambda (action index)
       (run-hook :pre-action action :index index :count count
                                    :session session))
     (lambda (action index result)
       (run-hook :post-action action :index index :count count
                                     :session session :result result)))))

(defun %prepare-workdir-or-fail (backend workdir-root)
  "PREPARE-WORKDIR, with a workdir that cannot be created reported as a
BACKEND-BOOTSTRAP-ERROR of code :CANNOT-CREATE-WORKDIR, whose exit status
is EX_CANTCREAT (73) (sysexits-exit-statuses.issue)."
  (handler-case (prepare-workdir backend workdir-root)
    (file-error (condition)
      (error 'alfe.error:backend-bootstrap-error
             :backend (alfe.backend:backend-name backend)
             :code :cannot-create-workdir
             :message (format nil "cannot create the workdir~@[ ~A~]: ~A"
                              workdir-root condition)))))

(defun check-expression-complete (text &key (source-name "<-x>"))
  "Signal the reader's :unexpected-eof error when TEXT, an expression sent
to a CAD as one request, ends inside a list, a string or a comment; return
T otherwise. The CAD-side reader (autolisp-protocol-remote-read) would wait
for the rest of such a form until the request timed out (75): PowerShell
5.1 turns the \"\" of -x '(= \"\" x)' into one \"
(verify-epure-api-rows-test-unloaded-functions). The clautolisp engine
refuses the same text at once with EX_DATAERR (65), and so does alfe now,
before any CAD is started. Any other reader complaint is left to the CAD,
whose reader is the one that counts."
  (handler-case
      (progn
        (clautolisp.autolisp-runtime:read-runtime-from-string
         text
         :options (clautolisp.autolisp-runtime:derive-reader-options-for-dialect
                   (clautolisp.autolisp-reader:autolisp-dialect-strict)
                   :source-name source-name))
        t)
    (simple-error (condition)
      (let ((first (first (simple-condition-format-arguments condition))))
        (if (and (typep first 'clautolisp.autolisp-reader:diagnostic)
                 (member (clautolisp.autolisp-reader:diagnostic-code first)
                         '(:unexpected-eof :unterminated-string)))
            (error condition)
            t)))))

(defun %check-cad-expressions-complete (backend plan)
  "Return PLAN, after refusing an :eval action whose text is incomplete
(a list, string or comment left open) when BACKEND is a CAD's: the
reader's error ends the run with EX_DATAERR (65), as the clautolisp
engine ends it, instead of a CAD that waits for the rest of the form
until the request times out (verify-epure-api-rows-test-unloaded-functions)."
  (unless (eq (alfe.backend:backend-name backend) :clautolisp)
    (dolist (action plan)
      (when (eq (alfe.backend:action-kind action) :eval)
        (check-expression-complete (alfe.backend:action-payload action)))))
  plan)

(defun %resolve-backend-watched (options)
  "RESOLVE-BACKEND -- under the run watchdog in the alfe executable: the
detection probes install paths, which may sit on a network drive that no
longer answers (alfe-bricscad-batch-hangs-past-timeout)."
  (flet ((resolve ()
           (resolve-backend options
                            :detect-p (not (cli-options-dry-run-p options)))))
    (if alfe.backend:*run-watchdog-enabled-p*
        (progn
          (alfe.backend:start-run-watchdog)
          (alfe.backend:watchdog-phase :detect 600)
          (unwind-protect (resolve)
            (alfe.backend:stop-run-watchdog)))
        (resolve))))

(defun run-plan (options backend &key version-text)
  "Drive a real backend through the action plan. Returns the exit code.
VERSION-TEXT propagates the alfe version string from RUN so backends
can publish it as the *AUTOLISP-VERSION* global of their hosted
engine."
  (log-verbose "cli: load-encoding ~S, io-encoding ~S"
               (cli-options-load-encoding options)
               (cli-options-io-encoding options))
  (let* ((started-at (get-internal-real-time))
         ;; Every phase of a CAD run is bounded as a whole, in the alfe
         ;; executable (alfe-bricscad-batch-hangs-past-timeout).
         (watchdog (and alfe.backend:*run-watchdog-enabled-p*
                        (not (member (alfe.backend:backend-name backend)
                                     '(:clautolisp :echo)))
                        (prog1 (alfe.backend:start-run-watchdog)
                          (alfe.backend:watchdog-phase :prepare 600))))
         ;; The plan first, before a workdir exists or a CAD is launched: a
         ;; plug-in that cannot build its part of it (EPUREE without ALPM)
         ;; says so at once, not after a two-minute CAD start.
         (plan (%check-cad-expressions-complete backend (effective-plan options)))
         (workdir (%prepare-workdir-or-fail backend (cli-options-workdir options)))
         (session nil)
         (exit-code nil)
         (completed nil)
         (shutdown-error nil)
         (alfe.backend:*recorded-outcome* nil)
         (alfe.backend:*interrupt-requested* nil)
         (alfe.backend:*forced-shutdown* nil)
         (alfe.backend:*cad-exit-mode* (cli-options-cad-exit options)))
    ;; The start's own bound (its READY wait) is set by the backend once it
    ;; knows it; until then, the preparation's.
    (alfe.backend:watchdog-phase :start 600)
    ;; Everything after the workdir exists is protected: whatever fails --
    ;; a hook, the engine's start, the plan -- the CAD alfe started is shut
    ;; down and the workdir cleaned up (alfe-cad-lifecycle-rules, rule 5).
    (%call-with-cad-interrupts
     backend (lambda () session)
     (lambda ()
    (unwind-protect
         (progn
           (%write-workdir-path-file options workdir)
           (run-hook :workdir-prepared workdir)
           (setf session (apply #'start-engine backend workdir
                         :dialect (effective-dialect options)
                         :host (cli-options-host options)
                         :mock-input nil
                         :bootstrap-phase
                         (cli-options-bootstrap-phase options)
                         :interactive-p
                         (cli-options-interactive-p options)
                         :mode (cli-options-mode options)
                         :dwg (%session-dwg options backend workdir)
                         :load-encoding
                         (cli-options-load-encoding options)
                         :io-encoding
                         (cli-options-io-encoding options)
                         :cli-options options
                         :version-text version-text
                         ;; one keyword per encoding situation
                         ;; (encoding-situations section 6 point 1)
                         (situation-engine-keywords
                          options
                          :console-is-terminal-p
                          (eq (alfe.backend:backend-name backend) :clautolisp))))
           ;; Start recording, for the backends alfe records itself. The
           ;; clautolisp backend is NOT one of them: its flags were forwarded
           ;; to the engine, which records its own REPL, and a second alfe-side
           ;; file would be a poorer copy of the same session
           ;; (alfe-dribble.issue; pjb's split).
           (%warn-encoding-replacement-ignored options backend)
           (%warn-portability-warning-mode-ignored options backend)
           (%start-dribble-if-asked options version-text)
           (setf exit-code
             (progn
             (run-hook :engine-started session)
             ;; An explicit --timeout bounds each request; with none, a
             ;; running request is kept alive while the CAD lives.
             (alfe.backend:watchdog-phase
              :eval (let ((timeout (cli-options-timeout options)))
                      (and timeout
                           (* (max 1 (length plan)) (+ timeout 60)))))
             (log-verbose "cli: resolved plan with ~D action~:P" (length plan))
             (loop for action in plan
                   for i from 1
                   do (log-verbose "cli: plan[~D] = ~A"
                                   i (render-action action)))
             (let ((result (if (or (hook-active-p :pre-action)
                                   (hook-active-p :post-action))
                               (%eval-plan-with-hooks session plan)
                               (eval-plan session plan))))
               ;; The backend contract is: EVAL-PLAN writes live output
               ;; to *STANDARD-OUTPUT* / *ERROR-OUTPUT* during the call,
               ;; AND captures a copy in EVAL-RESULT-{OUTPUT,ERROR-OUTPUT}
               ;; for tests and diagnostics. We do not re-echo the capture
               ;; here — doing so would double-print everything the backend
               ;; already wrote to the live streams. Backends that genuinely
               ;; capture-only (e.g. the file-IPC drivers, which read
               ;; stdout.txt back from disk *after* the engine wrote it)
               ;; are responsible for replaying their own capture to the
               ;; live streams from inside EVAL-PLAN.
               ;;
               ;; We intentionally do NOT auto-print EVAL-RESULT-VALUE
               ;; here. Per the alfe spec ("Action output semantics"),
               ;; `-x EXPR' / `-l FILE' / `--main FN' are not REPL
               ;; steps — they are batch evaluations whose value is
               ;; discarded unless the user wrote an explicit
               ;; (print …) / (princ …) / (prin1 …). That makes alfe
               ;; behave identically across all three backends (the CAD
               ;; backends never had auto-print) and matches AutoLISP's
               ;; convention where only the top-level REPL prints
               ;; values automatically.
               ;;
               ;; Earlier alfe versions did auto-print the value for the
               ;; clautolisp backend ("alfe -x '(+ 1 2)' → 3"); that was
               ;; surprising both because it diverged from the CAD
               ;; backends and because it produced double output when
               ;; the user's expression already printed (e.g.
               ;; "(princ \"hi\")" yielded "hi\"hi\""). The auto-print
               ;; is removed; users who want the value back must wrap
               ;; with (print …).
               (finish-output)
               (finish-output *error-output*)
               (let ((exit-code (run-hook :exit-code
                                          ;; The engine's own status when it
                                          ;; decided one (the clautolisp backend:
                                          ;; (exit N), a file error), else the
                                          ;; outcome's.
                                          ;; :aborted is a CAD that did not
                                          ;; answer in time: EX_TEMPFAIL.
                                          (or (eval-result-exit-code result)
                                              (ecase (eval-result-status result)
                                                (:success  clautolisp.sysexits:+ex-ok+)
                                                (:failed   clautolisp.sysexits:+exit-autolisp-error+)
                                                (:aborted  clautolisp.sysexits:+ex-tempfail+)))
                                          :result result))
                     (elapsed (/ (float (- (get-internal-real-time) started-at))
                                 internal-time-units-per-second)))
                 ;; The frontier: the results are checked and the outcome
                 ;; recorded BEFORE the shutdown closes a CAD this run created,
                 ;; whose own exit is past that point only a diagnostic
                 ;; (alfe-owned-cad-termination-after-recorded-results).
                 (let* ((checked (check-result-files (cli-options-result-files options)))
                        (results-ok (every (lambda (f) (eq (getf f :status) :ok)) checked)))
                   (when (and (not results-ok) (eql exit-code clautolisp.sysexits:+ex-ok+))
                     (setf exit-code clautolisp.sysexits:+ex-noinput+))
                   ;; --detached: the CAD's death is not a test failure, and
                   ;; the --then driver's own failure is the run's.
                   (when (cli-options-detached-p options)
                     (setf exit-code (%detached-exit-code exit-code)))
                   (setf alfe.backend:*recorded-outcome*
                         (list :status (eval-result-status result)
                               :exit-code exit-code
                               :result-files checked
                               :results-ok results-ok)))
                 (log-verbose "cli: plan finished status=~S exit=~D elapsed=~,2Fs"
                              (eval-result-status result) exit-code elapsed)
                 exit-code))))
           (setf completed t))
      ;; Runs on every exit, the start's failures included; never signals:
      ;; a shutdown problem must not hide the error that is unwinding.
      (alfe.backend:watchdog-phase
       :teardown alfe.backend:*watchdog-teardown-bound*)
      (unwind-protect
           (setf shutdown-error
                 (%teardown-run options backend workdir session completed))
        (when watchdog
          (alfe.backend:stop-run-watchdog))))))
    ;; Only a run that completed gets here; an error has gone on unwinding.
    (%run-exit-status exit-code shutdown-error)))

(defun %detached-exit-code (exit-code)
  "EXIT-CODE combined with the detached phase's outcome (alfe-detached-mode)."
  (flet ((cad-common (name)
           (let ((symbol (find-symbol name "ALFE.BACKEND.CAD-COMMON")))
             (and symbol (boundp symbol) (symbol-value symbol)))))
    (let ((outcome (cad-common "*DETACHED-OUTCOME*"))
          (driver (cad-common "*DETACHED-DRIVER-EXIT-CODE*")))
      (cond ((eq outcome :cad-died) clautolisp.sysexits:+ex-unavailable+)
            ((and (eql exit-code clautolisp.sysexits:+ex-ok+)
                  (integerp driver) (/= driver 0))
             driver)
            (t exit-code)))))

(defun %on-cad-interrupt (presses session)
  "What the PRESSES-th Control-C of a CAD run does (rule 4). The first, once
SESSION is running: INTERRUPT through the protocol, the plan stopping before
its next action. A second one -- or a first while the CAD is still starting
(SESSION NIL) --: the shutdown is forced and the run abandoned, exit 130."
  (cond
    ((and (= presses 1) session)
     (setf alfe.backend:*interrupt-requested* t)
     (format *error-output* "~&alfe: interrupt: asking the CAD to stop ~
(press Control-C again to force it)~%")
     (finish-output *error-output*)
     (ignore-errors (alfe.backend:request-control session :interrupt))
     nil)
    (t
     (setf alfe.backend:*interrupt-requested* t
           alfe.backend:*forced-shutdown* t)
     (format *error-output* "~&alfe: interrupt: forcing the shutdown~%")
     (finish-output *error-output*)
     (error 'clautolisp.autolisp-cli:cli-error
            :status clautolisp.sysexits:+exit-interrupted+
            :message "interrupted (Control-C)"))))

(defun %call-with-cad-interrupts (backend session-fn thunk)
  "Call THUNK with Control-C handled as alfe-cad-lifecycle-rules, rule 4,
says, for a CAD backend (the clautolisp engine applies --on-interrupt):
- the FIRST Control-C, once the CAD is running, is forwarded through the
  protocol (INTERRUPT): the CAD acknowledges it between two requests and ends
  its loop; the plan stops; the usual shutdown follows; the exit status is
  130. A busy CAD only acknowledges it once its current request is done;
- a SECOND Control-C -- or the first one while the CAD is still starting --
  forces it: the run is abandoned (exit status 130) and the shutdown kills a
  CAD alfe launched at once, or disconnects from one it attached to.
SESSION-FN returns the session, NIL while the CAD is starting."
  (if (member (alfe.backend:backend-name backend) '(:clautolisp :echo))
      (funcall thunk)
      (let ((presses 0))
        (flet ((on-interrupt ()
                 (%on-cad-interrupt (incf presses) (funcall session-fn))))
          ;; The flags are bound by the caller, around the run AND its
          ;; teardown: a second Control-C during a slow shutdown forces it.
          ;; SBCL on MS-Windows has no SIGINT handler (the token is NIL): it
          ;; signals SB-SYS:INTERACTIVE-INTERRUPT instead, handled the same.
          (handler-bind (#+sbcl
                         (sb-sys:interactive-interrupt
                           (lambda (condition)
                             (on-interrupt)
                             (let ((restart (find-restart 'continue condition)))
                               (when restart (invoke-restart restart))))))
            (clautolisp.autolisp-cli:call-with-sigint-handler
             #'on-interrupt thunk))))))

(defun %teardown-run (options backend workdir session completed)
  "Shut SESSION down (when the engine started) and clean up after the run:
hooks, --cad-log, --cleanup-report, the dribble, the workdir. Returns the
shutdown's error, or NIL; never signals. COMPLETED is NIL when an error is
unwinding: a shutdown problem is then only warned about, the run's own
error being what is reported. The workdir is kept on a shutdown error (its
evidence) or with --keep-workdir."
  (let ((shutdown-error nil)
        (crash-evidence nil))
    (when session
      (%safe-hook :pre-shutdown session :reason :cli-exit)
      (handler-case (shutdown session :reason :cli-exit)
        (error (condition) (setf shutdown-error condition)))
      (%safe-hook :post-shutdown session :workdir workdir))
    ;; --detached: a driver still inside SendCommand "ALFE-RESUME " returns
    ;; once the session has ended -- waited for, or stopped, only now.
    (when (cli-options-detached-p options)
      (ignore-errors
       (uiop:symbol-call :alfe.backend.cad-common :finish-detached-driver)))
    (when (and shutdown-error (not completed))
      (format *error-output* "~&alfe: warning: the CAD shutdown after that failure: ~A~%"
              shutdown-error))
    ;; The CAD is gone: what Windows kept of a crash of it is copied into the
    ;; workdir, which is then kept. The exit status is not changed
    ;; (alfe-cad-crash-report-collection).
    (setf crash-evidence
          (ignore-errors
           (alfe.backend:collect-crash-evidence
            backend workdir
            :abnormal-p (or (not completed)
                            shutdown-error
                            (eq (getf alfe.backend:*recorded-outcome* :status) :aborted)))))
    (ignore-errors (write-cad-log-if-asked options backend workdir))
    (write-cleanup-report-if-asked options workdir shutdown-error)
    (ignore-errors (alfe.dribble:stop-dribble))
    (when (and crash-evidence (not (cli-options-keep-workdir-p options)))
      (log-warn "cli: the workdir ~A is kept: it holds the CAD's crash evidence" workdir))
    (handler-case (cleanup-workdir backend workdir
                                   :keep-p (or shutdown-error
                                               crash-evidence
                                               (cli-options-keep-workdir-p options)))
      (error (condition)
        (log-warn "cli: the workdir ~A could not be removed: ~A" workdir condition)))
    shutdown-error))

(defun %run-exit-status (exit-code shutdown-error)
  "The exit status of a run whose plan gave EXIT-CODE and whose shutdown
signalled SHUTDOWN-ERROR (or NIL) -- alfe-cad-lifecycle-rules, rule 2:
- no shutdown error: EXIT-CODE;
- the script failed (EXIT-CODE not 0): its status is reported, and the
  shutdown problem is only a warning;
- the script succeeded: the log says so, then the shutdown's error decides
  the status (a CAD that had to be killed, could not be identified, did
  not restore its settings...). A CI job can read the script's result from
  that line and ignore the bad shutdown."
  (cond ((null shutdown-error) exit-code)
        ((not (eql exit-code clautolisp.sysexits:+ex-ok+))
         (format *error-output* "~&alfe: warning: the CAD shutdown failed: ~A~%~
alfe: the script's exit status ~D is reported.~%"
                 shutdown-error exit-code)
         exit-code)
        (t
         (format *error-output* "~&alfe: the script succeeded (exit status 0); the CAD shutdown did not.~%")
         (error shutdown-error))))

;;; --- recorded results and the cleanup report -------------------------
;;; (alfe-owned-cad-termination-after-recorded-results)

(defun %file-octet-length (path)
  (ignore-errors
   (with-open-file (in path :element-type '(unsigned-byte 8)) (file-length in))))

(defun xml-document-complete-p (text)
  "True when TEXT, an XML document, ends by closing its root element: the
check that a report written by a run that stopped half-way fails. Not a
validation: only the prolog (<?...?>, comments, <!DOCTYPE>) is skipped and
the root's end tag (or its self-closing tag) looked for at the very end."
  (let* ((s (string-right-trim '(#\Space #\Tab #\Return #\Newline) text))
         (pos (position #\< s)))
    (loop while pos
          do (cond ((and (< (1+ pos) (length s)) (char= (char s (1+ pos)) #\?))
                    (let ((end (search "?>" s :start2 pos)))
                      (setf pos (and end (position #\< s :start (+ end 2))))))
                   ((string= "<!--" s :start2 pos :end2 (min (length s) (+ pos 4)))
                    (let ((end (search "-->" s :start2 pos)))
                      (setf pos (and end (position #\< s :start (+ end 3))))))
                   ((and (< (1+ pos) (length s)) (char= (char s (1+ pos)) #\!))
                    (let ((end (position #\> s :start pos)))
                      (setf pos (and end (position #\< s :start (1+ end))))))
                   (t (return))))
    (when pos
      (let* ((name-end (or (position-if (lambda (c) (member c '(#\Space #\Tab #\Return #\Newline #\/ #\>)))
                                        s :start (1+ pos))
                           (length s)))
             (name (subseq s (1+ pos) name-end))
             (tag-end (position #\> s :start pos)))
        (and (plusp (length name))
             tag-end
             (or (and (= tag-end (1- (length s)))
                      (char= (char s (1- tag-end)) #\/))
                 (let ((close (format nil "</~A>" name)))
                   (and (> (length s) (length close))
                        (string= close s :start2 (- (length s) (length close)))))))))))

(defun check-result-file (path &key (settle 0.2))
  "Check that the run wrote PATH completely. Returns (:PATH P :STATUS S :SIZE N)
with S :OK, :MISSING, :EMPTY, :UNSTABLE (its size changed over SETTLE
seconds: still being written) or :INCOMPLETE (an .xml file whose root
element is not closed)."
  (let ((file (probe-file path)))
    (if (null file)
        (list :path path :status :missing :size 0)
        (let ((size (%file-octet-length file)))
          (when (and size (plusp size) (plusp settle))
            (sleep settle))
          (let ((again (%file-octet-length file)))
            (list :path path
                  :size (or again 0)
                  :status (cond ((or (null again) (zerop again)) :empty)
                                ((not (eql size again)) :unstable)
                                ((and (equalp (pathname-type file) "xml")
                                      (not (xml-document-complete-p
                                            (uiop:read-file-string file :external-format :latin-1))))
                                 :incomplete)
                                (t :ok))))))))

(defun check-result-files (paths)
  "CHECK-RESULT-FILE on each of PATHS (--result-file), each failure reported."
  (loop for path in paths
        for checked = (check-result-file path)
        unless (eq (getf checked :status) :ok)
          do (log-error "cli: --result-file ~A: ~(~A~)" path (getf checked :status))
        collect checked))

(defun write-cleanup-report-if-asked (options workdir cleanup-error)
  "--cleanup-report FILE: copy the cleanup report the backend wrote in WORKDIR
(ALFE.BACKEND:*CLEANUP-REPORT-FILE-NAME*) to FILE; when it wrote none (no CAD
of its own to close, or a shutdown that failed before), write one that says so.
A report that cannot be written is warned about."
  (let ((file (cli-options-cleanup-report options)))
    (when file
      (handler-case
          (let ((source (and workdir
                             (probe-file (merge-pathnames
                                          alfe.backend:*cleanup-report-file-name* workdir)))))
            (if source
                (uiop:copy-file source file)
                (alfe.backend:write-key-value-file
                 (uiop:parse-native-namestring file)
                 `(("contract" . 2)
                   ("owned" . ,(if cleanup-error "unknown" "none"))
                   ("cleanup" . ,(if cleanup-error
                                     (string-downcase
                                      (princ-to-string
                                       (if (typep cleanup-error 'alfe.error:backend-error)
                                           (alfe.error:backend-error-code cleanup-error)
                                           :error)))
                                     "none"))
                   ("detail" . ,(and cleanup-error (princ-to-string cleanup-error)))))))
        (error (e)
          (log-warn "cli: --cleanup-report ~A cannot be written: ~A" file e))))))

(defun %warn-portability-warning-mode-ignored (options backend)
  "--portability-warning-mode is the clautolisp engine's: a CAD reports nothing
about portability. Warned, never silently dropped."
  (let ((mode (clautolisp.autolisp-cli:cli-options-portability-warning-mode options)))
    (when (and mode (not (eq (alfe.backend:backend-name backend) :clautolisp)))
      (log-warn "cli: --portability-warning-mode ~(~A~) ignored: the ~(~A~) backend ~
runs the program in the CAD, which has no portability warnings."
                mode (alfe.backend:backend-name backend)))))

(defun %warn-encoding-replacement-ignored (options backend)
  "-Ereplacement-out, its per-situation forms and -Ereplacement-in are
clautolisp's: a CAD writes an unencodable character its own way (AutoCAD the
low byte, BricsCAD a best-fit or \\U+XXXX; encoding-replacement-character-option)
and decodes a source its own way, and nothing alfe can pass it changes that.
Warned, never silently dropped."
  (let ((given (clautolisp.autolisp-cli:encoding-replacement-option-arguments options)))
    (when (and given (not (eq (alfe.backend:backend-name backend) :clautolisp)))
      (log-warn "cli: ~{~A ~A~^ ~} ignored: the ~(~A~) backend handles a character ~
its encoding cannot hold, or a byte it cannot decode, its own way; the option ~
is clautolisp's."
                given (alfe.backend:backend-name backend)))))

(defun write-cad-log-if-asked (options backend workdir)
  "--cad-log FILE: write the CAD's own command-history log of this run
(ALFE.BACKEND:COLLECT-ENGINE-LOG) to FILE, in UTF-8 with LF line ends. Several
log files (one per drawing) are written one after the other, each under a
`==> NAME <==' line. A backend without a CAD log (clautolisp), or a CAD that
wrote none, is warned about and FILE is not created. Returns FILE's pathname
when it was written, else NIL."
  (let ((file (cli-options-cad-log options)))
    (when file
      (multiple-value-bind (entries status)
          (alfe.backend:collect-engine-log backend workdir :cli-options options)
        (case status
          (:unsupported
           (log-warn "cli: --cad-log ~A ignored: the ~(~A~) backend has no CAD log ~
to collect (clautolisp writes its own LOGFILEMODE log where LOGFILEPATH points; ~
-Elog sets its encoding)."
                     file (alfe.backend:backend-name backend))
           nil)
          (:none
           (log-warn "cli: --cad-log ~A: the CAD wrote no log (none in ~A logs/; ~
BricsCAD on macOS writes none in batch mode, and --bootstrap-phase marker / core ~
do not turn it on)."
                     file workdir)
           nil)
          (t
           (handler-case
               (with-open-file (out file :direction :output
                                         :if-exists :supersede
                                         :if-does-not-exist :create
                                         :external-format :utf-8)
                 (dolist (entry entries)
                   (when (rest entries)
                     (format out "==> ~A <==~%" (car entry)))
                   (write-string (cdr entry) out)
                   (unless (or (zerop (length (cdr entry)))
                               (char= #\Newline
                                      (char (cdr entry) (1- (length (cdr entry))))))
                     (terpri out)))
                 (log-verbose "cli: --cad-log: ~D CAD log file~:P written to ~A"
                              (length entries) file)
                 (pathname file))
             (error (e)
               (log-warn "cli: --cad-log ~A cannot be written: ~A" file e)
               nil))))))))

(defun %start-dribble-if-asked (options version-text)
  "Start alfe's own recording when --dribble was given AND the selected backend
is one alfe records: the CAD backends. Returns the path, or NIL.

VERSION-TEXT is alfe's own version, threaded from RUN -- alfe.tool owns the
stamp and loads after this file, so the value is passed in rather than reached
for.

The clautolisp backend is excluded BY DESIGN, not by omission: its --dribble was
forwarded into the spawned engine's argv (or, in :direct mode, the engine's own
recording is already in-process), and the engine's REPL transcript is richer
than anything alfe could reconstruct from the outside -- it has the prompts, the
interactor stack, and the values. Recording both would leave two files for one
session, which is the double-recording the issue's acceptance criteria forbid."
  (let ((dribble (clautolisp.autolisp-cli:cli-options-dribble options))
        (kind (cli-options-backend options)))
    (when (and dribble (member kind '(:autocad :bricscad)))
      (let ((path (handler-case
                   (alfe.dribble:start-dribble
                     :file dribble
                     :backend kind
                     :alfe-version version-text
                     ;; What alfe KNOWS now: the --cad denotation it resolved
                     ;; (acad-2022, bricscad-v25, …). The engine has not answered
                     ;; yet and may never; ALFE.DRIBBLE writes `unknown' then, and
                     ;; the header is not delayed for it -- a transcript that
                     ;; appeared only after a successful CAD start would be
                     ;; missing the sessions worth reading.
                     :cad-version (cli-options-cad options))
                    ;; A transcript that cannot be created: EX_CANTCREAT
                    ;; (sysexits-exit-statuses.issue).
                    (file-error (condition)
                      (error 'clautolisp.autolisp-cli:cli-error
                             :option "--dribble"
                             :message (format nil "cannot create the transcript: ~A"
                                              condition)
                             :status clautolisp.sysexits:+ex-cantcreat+)))))
        (log-verbose "cli: dribble recording into ~A" path)
        path))))

(defun print-command-plan (options backend &key version-text
                                                (stream *standard-output*))
  "Implement --print-command. Returns the exit code (0 on success).

Prepares the workdir and stages every launch artefact exactly as
RUN-PLAN would — same runtime/bootstrap staging, same run-common.lsp,
same run.scr or bridge script — then prints the CAD command line alfe
WOULD spawn and returns, without spawning anything. The argv is
captured by handing START-ENGINE a :LAUNCHER closure that records its
argument and returns NIL (the same seam the test suite uses for the
mock CAD), with :WAIT-FOR-READY NIL since no engine will ever publish
READY.

Only the CAD backends have a command line; asking for one under
--clautolisp is a usage error rather than a silent empty answer, so a
caller doing `cmd=$(alfe --print-command …)` fails loudly.

No SHUTDOWN is performed: nothing was launched, and BricsCAD's
SHUTDOWN would spend its 5 s waiting for a STOPPED status that cannot
arrive. The workdir is removed on the way out unless --keep-workdir
was given — so the printed command references a directory that no
longer exists unless the user asked to keep it. That is deliberate:
--print-command must not litter the temp tree by default."
  (let ((backend-name (alfe.backend:backend-name backend)))
    (unless (member backend-name '(:autocad :bricscad))
      (error 'cli-usage-error
             :option "--print-command"
             :message
             (format nil
                     "applies to the CAD backends (--autocad / --bricscad); ~
backend ~(~A~) runs in-process and has no external command line."
                     backend-name)))
    (let ((captured nil)
          (directory nil)
          (keep-p (cli-options-keep-workdir-p options))
          (workdir (let ((wd (prepare-workdir backend
                                              (cli-options-workdir options))))
                     (%write-workdir-path-file options wd)
                     (run-hook :workdir-prepared wd)
                     wd)))
      (unwind-protect
           (progn
             (apply #'start-engine backend workdir
                           :dialect (effective-dialect options)
                           :host (cli-options-host options)
                           :mock-input nil
                           :bootstrap-phase (cli-options-bootstrap-phase options)
                           :interactive-p (cli-options-interactive-p options)
                           :mode (cli-options-mode options)
                           :dwg (%session-dwg options backend workdir)
                           :load-encoding (cli-options-load-encoding options)
                           :io-encoding (cli-options-io-encoding options)
                           :cli-options options
                           :version-text version-text
                           :wait-for-ready nil
                           :launcher (lambda (argv &rest keys)
                                       (setf captured argv
                                             directory (getf keys :directory))
                                       nil)
                           ;; one keyword per encoding situation (a CAD
                           ;; backend here: its console is its own device)
                           (situation-engine-keywords
                            options
                            :console-is-terminal-p
                            (eq (alfe.backend:backend-name backend) :clautolisp)))
             (unless captured
               (error 'alfe.error:backend-bootstrap-error
                      :backend backend-name
                      :code :no-launch-command
                      :message
                      (format nil "Backend ~(~A~) staged the workdir but produced ~
no launch command line." backend-name)))
             (log-verbose "cli: --print-command backend ~A, workdir ~A"
                          backend-name workdir)
             (log-debug "cli: --print-command argv = ~S" captured)
             ;; The command line, alone, on stdout: this is the deliverable.
             ;; A working directory chosen by a plug-in is part of the command:
             ;; running the line elsewhere would not start the same thing.
             (format stream "~&~@[cd ~A && ~]~A~%"
                     (and directory
                          (quote-command-argument
                           (uiop:native-namestring directory)))
                     (format-launch-command captured))
             (finish-output stream)
             (unless keep-p
               (log-verbose "cli: --print-command removing workdir ~A ~
(pass --keep-workdir to keep the staged artefacts)" workdir))
             0)
        (ignore-errors (cleanup-workdir backend workdir :keep-p keep-p))))))
