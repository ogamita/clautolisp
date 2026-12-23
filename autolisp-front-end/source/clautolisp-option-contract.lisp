;;;; -*- mode:lisp; coding:utf-8 -*-
;;;;
;;;; The option contract of alfe's clautolisp backend
;;;; (alfe-clautolisp-backend-semantic-parity.issue). Kept apart from
;;;; backend-clautolisp.lisp because it NAMES every option alfe accepts --
;;;; most of which are not transmitted to any engine.

(in-package #:alfe.backend.clautolisp)

;;; --- the option contract of the clautolisp backend -----------------
;;;
;;; alfe-clautolisp-backend-semantic-parity.issue: `--backend direct' and
;;; `--backend subprocess' are two transports for ONE engine, so every option
;;; alfe accepts with --clautolisp must mean the same thing under both. This
;;; table is where each option's treatment is written down ONCE. The test
;;; suite (backend-clautolisp-tests.lisp) fails when alfe's parser accepts an
;;; option this table does not classify, or classifies one the parser no
;;; longer accepts -- so a new shared option cannot be added without deciding
;;; how both variants consume it -- and runs the :ENGINE options through both
;;; variants, comparing what a program observes.
;;;
;;; Dispositions:
;;;   :FRONT-END  consumed by alfe itself, before either engine starts, so it
;;;               cannot differ between the variants;
;;;   :ENGINE     consumed by the engine, by both variants, to the same effect
;;;               (direct: in-process; subprocess: forwarded to the child);
;;;   :NO-EFFECT  accepted, and neither variant acts on it (CAD-only options);
;;;               identical by construction;
;;;   :PROGRAM    needs the clautolisp PROGRAM's own machinery (its REPL,
;;;               recorder, DCL renderers, cadtui), which alfe's image does
;;;               not embed: the run IS the program's -- the default variant
;;;               runs it as the subprocess (alfe.cli:clautolisp-program-
;;;               requirement), --backend direct is a usage error. Identical
;;;               by construction;
;;; Each :ENGINE / :PROGRAM entry says, with :FORWARD, how the SUBPROCESS
;;; variant hands the option to the child -- BUILD-SUBPROCESS-ARGV is derived
;;; from this table, so an option cannot be added here without saying how
;;; the child receives it, nor forwarded without being classified:
;;;   (FN ...)      functions of the subprocess session returning the argv
;;;                 fragment (one fragment per distinct function, in table
;;;                 order, so the -E family is forwarded once);
;;;   :PLAN         an action of the plan, forwarded as its -l / -x / -i;
;;;   :ENVIRONMENT  through the child's environment ($NO_COLOR);
;;;   :ACTION-BOUNDARIES  not handed to the child: alfe watches the child's
;;;                 action boundaries (--front-end-action-boundaries) and acts
;;;                 on the option itself (--timeout's deadline).
;;;
;;;   :DIVERGENT  KNOWN to behave differently in the two variants. None is
;;;               left; the disposition stays so a future exception has to be
;;;               written down here rather than discovered.

(defparameter *clautolisp-option-contract*
  '(;; informational, answered before any engine exists
    ("--help"               :front-end "alfe's usage")
    ("--version"            :front-end "alfe's version")
    ("--list-encodings"     :front-end "printed by alfe")
    ("--list-dialects"      :front-end "printed by alfe")
    ("--list-situations"    :front-end "printed by alfe")
    ("--list-hosts"         :front-end "printed by alfe")
    ("--list-cad-programs"  :front-end "printed by alfe")
    ;; alfe-detached-mode: frees a CAD's GUI; refused by alfe (usage error)
    ;; under --clautolisp, before either variant starts
    ("--detached"           :front-end "a usage error: no CAD GUI to free")
    ("--then"               :front-end "only with --detached")
    ("--detached-timeout"   :front-end "only with --detached")
    ("--at-resume"          :front-end "only with --detached")
    ;; a driver's client of a detached session's files: no engine at all
    ("--session"            :front-end "client of a detached session, no engine")
    ("--post"               :front-end "client of a detached session, no engine")
    ("--result"             :front-end "client of a detached session, no engine")
    ("--wait"               :front-end "client of a detached session, no engine")
    ("--probe-gui"          :front-end "printed by alfe: the desktop's availability for CAD automation")
    ("--list-plugins"       :front-end "printed by alfe")
    ("--compile-plugin"     :front-end "alfe compiles the plug-in")
    ("--dry-run"            :front-end "alfe prints the plan; no engine")
    ("--print-command"      :front-end "usage error for --clautolisp, both variants")
    ;; backend / variant selection
    ("--clautolisp"         :front-end "selects the backend")
    ("--autocad"            :front-end "selects another backend")
    ("--bricscad"           :front-end "selects another backend")
    ("--cad"                :front-end "selects a CAD backend")
    ("--backend"            :front-end "selects the variant itself")
    ("--attach-pid"         :front-end "selects the running CAD alfe attaches to")
    ;; alfe run machinery
    ("--workdir"            :front-end "alfe's workdir; *AUTOLISP-WORKDIR* via the shared bindings")
    ("--keep-workdir"       :front-end "alfe's workdir cleanup")
    ("--write-workdir-path" :front-end "written by alfe")
    ("--result-file"        :front-end "checked by alfe after the run, the same in both variants")
    ("--cleanup-report"     :front-end "written by alfe: owned=none, no CAD of its own to close")
    ("--plugin"             :front-end "alfe plug-ins; *AUTOLISP-PLUGIN-OPTIONS* via the shared bindings")
    ("--plugin-path"        :front-end "alfe plug-ins")
    ("--no-plugins"         :front-end "alfe plug-ins")
    ("--quiet"              :front-end "alfe's log level; *AUTOLISP-QUIET* via the shared bindings (the child runs --quiet)")
    ("--verbose"            :front-end "alfe's log level; *AUTOLISP-VERBOSE* via the shared bindings")
    ("--debug"              :front-end "alfe's log level; *AUTOLISP-DEBUG* via the shared bindings")
    ("--no-init"            :front-end "alfe resolves its init files into -l actions of the plan (the child runs --no-init)")
    ;; the engine
    ("--dialect"            :engine "direct: RESOLVE-CLAUTOLISP-DIALECT; subprocess: --dialect NAME"
     :forward (%forward-dialect))
    ("--strict"             :engine "as --dialect strict"
     :forward (%forward-dialect))
    ("--lax"                :engine "as --dialect lax"
     :forward (%forward-dialect))
    ("--portability-warning-mode" :engine "direct: SET-PORTABILITY-WARNING-MODE; subprocess: --portability-warning-mode MODE"
     :forward (%forward-portability-warning-mode))
    ("--host"               :engine "direct: RESOLVE-CLAUTOLISP-HOST; subprocess: --host NAME (cadtui is :PROGRAM: the default variant runs it as the subprocess, --backend direct is a usage error)"
     :forward (%forward-host))
    ("--dwg"                :engine "direct: HOST-OPEN-STARTUP-DRAWING with the DWG codec loaded; subprocess: --dwg FILE; same message and status when unreadable"
     :forward (%forward-dwg))
    ("--template"           :front-end "alfe copies the template into the run's workdir and starts the engine on the copy, as --dwg's drawing (%SESSION-DWG)")
    ("--load"              :engine "direct: in-process load binding *AUTOLISP-LOAD-PATHNAME*; subprocess: -l"
     :forward :plan)
    ("--eval"               :engine "direct: in-process, binding *AUTOLISP-EXPRESSION*; subprocess: -x"
     :forward :plan)
    ("--main"               :engine "both: evaluated as -x \"(NAME)\""
     :forward :plan)
    ("--quit"               :engine "ends the plan; implicit in the child"
     :forward :plan)
    ("--script-line"        :engine "both: RUN-AUTOLISP-SCRIPT-LINE after the other actions (direct: in-process; subprocess: --script-line)"
     :forward :plan)
    ("--no-color"           :engine "direct: *COLOR-OUTPUT*; subprocess: $NO_COLOR"
     :forward :environment)
    ("--encoding"           :engine "every situation below"
     :forward (%forward-source-encoding %situation-cli-flags))
    ("--source-encoding"    :engine "direct: session default source encoding; subprocess: -Esource"
     :forward (%forward-source-encoding))
    ("--file-encoding"      :engine "direct: *AUTOLISP-FILE-READ/WRITE-ENCODING*; subprocess: -Efile-read/-write"
     :forward (%situation-cli-flags))
    ("--file-read-encoding" :engine "as --file-encoding, read side"
     :forward (%situation-cli-flags))
    ("--file-write-encoding" :engine "as --file-encoding, write side"
     :forward (%situation-cli-flags))
    ("--log-encoding"       :engine "direct: *AUTOLISP-LOG-ENCODING*; subprocess: -Elog"
     :forward (%situation-cli-flags))
    ("--terminal-encoding"  :engine "direct: alfe's own streams; subprocess: -Eterminal-in/-out and the capture decoding"
     :forward (%situation-cli-flags))
    ("--terminal-input-encoding"  :engine "as --terminal-encoding, input side"
     :forward (%situation-cli-flags))
    ("--terminal-output-encoding" :engine "as --terminal-encoding, output side"
     :forward (%situation-cli-flags))
    ("--console-encoding"   :engine "the engine's console IS its terminal: folded into --terminal-encoding"
     :forward (%situation-cli-flags))
    ("--console-input-encoding"  :engine "folded into --terminal-input-encoding"
     :forward (%situation-cli-flags))
    ("--console-output-encoding" :engine "folded into --terminal-output-encoding"
     :forward (%situation-cli-flags))
    ("--encoding-replacement-out" :engine "direct: *AUTOLISP-ENCODING-REPLACEMENT-OUT*; subprocess: -Ereplacement-out"
     :forward (%forward-encoding-replacement))
    ("--file-write-encoding-replacement" :engine "direct: *AUTOLISP-FILE-WRITE-ENCODING-REPLACEMENT*; subprocess: -Efile-write-replacement"
     :forward (%forward-encoding-replacement))
    ("--terminal-output-encoding-replacement" :engine "direct: *AUTOLISP-TERMINAL-ENCODING-REPLACEMENT*; subprocess: -Eterminal-out-replacement"
     :forward (%forward-encoding-replacement))
    ("--encoding-replacement-in" :engine "direct: *AUTOLISP-ENCODING-REPLACEMENT-IN*; subprocess: -Ereplacement-in"
     :forward (%forward-encoding-replacement))
    ;; the debugger (aldo) options, shared with the clautolisp program
    ;; (debugger-public-interface-and-on-error.issue, pjb 2026-10-06). The
    ;; direct variant resolves and applies them with the program's own
    ;; functions (CALL-WITH-DIRECT-DEBUGGER); the subprocess variant forwards
    ;; the ones given verbatim (DEBUGGER-OPTION-ARGUMENTS) and, when they start
    ;; a debugger, gives the child alfe's terminal.
    ("--on-error"           :engine "direct: RESOLVE-DEBUGGER-SETTINGS + the aldo session; subprocess: --on-error POLICY (also: alfe's own unexpected conditions, under every backend)"
     :forward (%debugger-cli-flags))
    ("--on-interrupt"       :engine "direct: the program's SIGINT handler for the run; subprocess: --on-interrupt POLICY, Control-C left to (or passed on to) the child"
     :forward (%debugger-cli-flags))
    ("--on-quit"            :engine "direct: *CLAL-ON-QUIT* + a session under debug; subprocess: --on-quit POLICY"
     :forward (%debugger-cli-flags))
    ("--debugger-ui"        :engine "direct: the aldo session's UI; subprocess: --debugger-ui UI, the child on alfe's terminal"
     :forward (%debugger-cli-flags))
    ("--aldb-listen"        :engine "direct: the aldb listener in alfe's process; subprocess: --aldb-listen [HOST:]PORT, the listener in the child"
     :forward (%debugger-cli-flags))
    ("--aldb-stdio"         :engine "direct: aldb RPC over alfe's stdin/stdout; subprocess: --aldb-stdio, the child on alfe's terminal"
     :forward (%debugger-cli-flags))
    ;; each batch action is bounded, in both variants, exit 75
    ("--timeout"            :engine "direct: a timer interrupts the evaluating thread at the deadline; subprocess: a deadline between the child's action boundaries, the child killed; both report the same line and exit 75 (EX_TEMPFAIL). Not for a run that talks to the user (-i, a debugger, a DCL dialog on the terminal). *AUTOLISP-TIMEOUT* via the shared bindings"
     :forward :action-boundaries)
    ;; accepted, acted on by neither variant
    ("--mode"               :no-effect "CAD launch mode")
    ("--bootstrap-phase"    :no-effect "CAD bootstrap truncation")
    ("--cad-log"            :no-effect "no CAD log to collect: warned and ignored in both variants")
    ("--ready-timeout"      :no-effect "no CAD start to wait for: the engine is in-process or a child")
    ("--cad-exit"           :no-effect "no CAD to end: the engine is in-process or a child")
    ("--cadstdio-encoding"  :no-effect "no CAD subprocess pipes")
    ("--cadstdio-input-encoding"  :no-effect "no CAD subprocess pipes")
    ("--cadstdio-output-encoding" :no-effect "no CAD subprocess pipes")
    ;; the clautolisp program's own machinery: the run is the program's
    ("--interactive"        :program "the clautolisp REPL (interactors, comma commands, the aldo debugger on an error); also a run with no action"
     :forward :plan)
    ("--dribble"            :program "the program's recorder of its REPL (nothing to record in a batch run, as with clautolisp)"
     :forward (%dribble-cli-flags))
    ("--dribble-interactors" :program "as --dribble"
     :forward (%dribble-cli-flags))
    ("--dcl"                :program "gui / ncurses: the program's renderers, on alfe's terminal; tui / auto: the line renderer in both variants (the child's captured stdout is no TTY), forwarded as --dcl"
     :forward (%forward-dcl)))
  "The treatment of every option alfe accepts, under --clautolisp, by the two
engine variants: (LONG-NAME DISPOSITION HOW &key FORWARD). See the comment
above.")

(defun clautolisp-option-disposition (long-name)
  "The disposition of the option LONG-NAME in *CLAUTOLISP-OPTION-CONTRACT*,
or NIL when the contract does not classify it."
  (second (assoc long-name *clautolisp-option-contract* :test #'string=)))

(defun clautolisp-option-forward (long-name)
  "The :FORWARD of the option LONG-NAME in *CLAUTOLISP-OPTION-CONTRACT*: a
list of argv-fragment functions, :PLAN, :ENVIRONMENT, :ACTION-BOUNDARIES, or
NIL."
  (getf (cdddr (assoc long-name *clautolisp-option-contract* :test #'string=))
        :forward))

(defun contract-subprocess-forwarders ()
  "The argv-fragment functions of the contract, each once, in table order."
  (let ((result '()))
    (dolist (entry *clautolisp-option-contract* (nreverse result))
      (let ((forward (getf (cdddr entry) :forward)))
        (when (listp forward)
          (dolist (fn forward)
            (pushnew fn result)))))))
