;;;; autolisp-front-end/source/backend.lisp
;;;;
;;;; Abstract backend protocol for alfe. The generics below are the
;;;; *uniform* surface alfe.cli calls into; concrete backends specialise
;;;; them while alfe.cli stays backend-agnostic. The spec for this
;;;; surface is ../issues/closed/alfe-backend-interface.issue.
;;;;
;;;; The package also defines:
;;;;
;;;;   - `session`   — the per-run state object every backend extends
;;;;                   via subclassing.
;;;;   - `*backends*` — a registry of detector entry points keyed by
;;;;                   backend symbol. Each per-backend module registers
;;;;                   itself at load time with REGISTER-BACKEND.
;;;;   - action-plan helpers (MAKE-ACTION / ACTION-KIND / …) — the
;;;;                   record type alfe.cli builds and EVAL-PLAN
;;;;                   consumes.
;;;;
;;;; Concrete backends (clautolisp / bricscad / autocad / echo) live in
;;;; their own files and register themselves once their package is
;;;; loaded.

(defpackage #:alfe.backend
  (:use #:cl)
  (:export ;; a CAD crash's evidence, collected before the cleanup
           #:collect-crash-evidence
           ;; the run watchdog: every phase of a CAD run is bounded
           #:*run-watchdog-enabled-p*
           #:*watchdog-slack*
           #:*watchdog-teardown-bound*
           #:start-run-watchdog
           #:stop-run-watchdog
           #:watchdog-phase
           #:watchdog-note-emergency
           ;; backend registry
           #:*backends*
           #:register-backend
           #:find-backend
           #:list-backends
           ;; backend abstract class + generics
           #:backend
           #:backend-name
           #:backend-display-name
           #:backend-supports-vlisp-compile-p
           #:detect
           #:prepare-workdir
           #:start-engine
           #:eval-plan
           #:eval-plan-with-action-hooks
           #:read-output
           #:send-input
           #:request-control
           #:shutdown
           #:cleanup-workdir
           #:collect-engine-log
           ;; session struct + accessors
           #:session
           #:make-session
           #:session-backend
           #:session-workdir
           #:session-dialect
           #:session-state
           #:session-handle
           #:session-request-timeout
           #:session-state-set
           ;; canonical session states
           #:+session-states+
           ;; action-plan helpers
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
           ;; structured result returned by EVAL-PLAN
           #:eval-result
           #:make-eval-result
           #:eval-result-status
           #:eval-result-value
           #:eval-result-output
           #:eval-result-error-output
           #:eval-result-condition
           #:eval-result-exit-code
           ;; the recorded run, for a shutdown that outlives its engine
           #:*recorded-outcome*
           #:*interrupt-requested*
           #:*forced-shutdown*
           #:*cad-exit-mode*
           #:*cleanup-report-file-name*
           #:write-key-value-file
           #:read-key-value-file
           #:key-value))

(in-package #:alfe.backend)

;;; --- the recorded run (alfe-owned-cad-termination-after-recorded-results)

(defvar *recorded-outcome* nil
  "The run's outcome once alfe has decided it, before SHUTDOWN: a plist
(:STATUS S :EXIT-CODE N :RESULT-FILES (...) :RESULTS-OK B), or NIL while
none is (a plan that ended in an error). The CLI binds it around a run; a
backend whose shutdown ends a CAD process it created writes it down as the
frontier past which that process's own exit is a diagnostic, not the result.")

(defvar *interrupt-requested* nil
  "True once the user pressed Control-C during a CAD run: the CLI forwarded
INTERRUPT through the protocol, and the plan stops before its next action
(alfe-cad-lifecycle-rules, rule 4).")

(defvar *forced-shutdown* nil
  "True after a SECOND Control-C: the shutdown does not wait for the CAD --
it kills a CAD alfe launched at once, and disconnects from one it attached
to (rule 4).")

(defvar *cad-exit-mode* :quit
  "How a CAD alfe started ends once the run is over (--cad-exit).
:QUIT, the default: it is asked to stop, closes its drawing and quits by
itself (alfe-cad-lifecycle-rules). :KILL: once the results are recorded it is
killed at once (SIGKILL, or the COM bridge's forced end), without the stop
request -- for a CAD whose own exit crashes (BricsCAD V26 macOS, campaign
finding F-EXITCRASH), so that no crash report is produced. A CAD alfe only
attached to is never killed: it is released as with :QUIT.")

(defparameter *cleanup-report-file-name* "owned-cad-cleanup-report.txt"
  "The KEY=VALUE cleanup report a backend writes in its workdir when its
shutdown ends a CAD it owns; alfe --cleanup-report FILE copies it out.")

;;; KEY=VALUE files, written whole: the handshake and report files of the
;;; owned-CAD close, read by alfe, its PowerShell helper and CI scripts alike.

(defun %one-line (value)
  (substitute-if #\Space (lambda (c) (member c '(#\Return #\Newline)))
                 (if (null value) "" (princ-to-string value))))

(defun write-key-value-file (path pairs)
  "Write PAIRS, ((KEY . VALUE) ...), to PATH as KEY=VALUE lines followed by
end=1, through a temporary file renamed onto PATH: a reader sees all of it
or nothing. A NIL value is written empty."
  (let ((tmp (uiop:parse-native-namestring
              (concatenate 'string (uiop:native-namestring path) ".tmp"))))
    (with-open-file (out tmp :direction :output :if-exists :supersede
                             :if-does-not-exist :create :external-format :utf-8)
      (loop for (key . value) in pairs
            do (format out "~A=~A~%" key (%one-line value)))
      (write-line "end=1" out))
    (uiop:rename-file-overwriting-target tmp path)
    path))

(defun read-key-value-file (path)
  "The ((KEY . VALUE) ...) of the KEY=VALUE file at PATH, without its end=1;
NIL while the file is absent or incomplete (not yet ending with end=1)."
  (let ((text (ignore-errors (and (probe-file path) (uiop:read-file-string path)))))
    (when text
      (let ((pairs (loop for line in (uiop:split-string text :separator '(#\Newline))
                         for trimmed = (string-trim '(#\Space #\Tab #\Return) line)
                         for eq = (position #\= trimmed)
                         when (and eq (plusp eq))
                           collect (cons (subseq trimmed 0 eq) (subseq trimmed (1+ eq))))))
        (when (equal (car (last pairs)) '("end" . "1"))
          (butlast pairs))))))

(defun key-value (pairs key)
  (cdr (assoc key pairs :test #'string=)))

;;; --- backend registry ------------------------------------------------

(defparameter *backends* (make-hash-table :test #'eql)
  "Map from backend symbol (e.g. :clautolisp) to an instance of a
concrete BACKEND subclass. Populated by REGISTER-BACKEND at the time
each backend module is loaded. The CLI default-resolver iterates over
this map to find a backend whose DETECT generic returns a value.")

(defun register-backend (backend-symbol instance)
  "Register INSTANCE under BACKEND-SYMBOL. Re-registering replaces the
previous entry — useful for tests that swap in stubs."
  (setf (gethash backend-symbol *backends*) instance))

(defun find-backend (backend-symbol)
  "Return the backend registered under BACKEND-SYMBOL, or NIL."
  (gethash backend-symbol *backends*))

(defun list-backends ()
  "Return the list of registered backend symbols, in insertion order
when the host implementation supports it."
  (let (result)
    (maphash (lambda (key value)
               (declare (ignore value))
               (push key result))
             *backends*)
    (nreverse result)))

;;; --- backend abstract class + generics ------------------------------

(defclass backend ()
  ((name
    :initarg :name
    :reader backend-name
    :documentation
    "Keyword matching the CLI flag and the registry key. One of
:clautolisp, :bricscad, :autocad, :echo (the test mock).")
   (display-name
    :initarg :display-name
    :reader backend-display-name
    :initform nil
    :documentation
    "Human-readable name printed in --verbose traces and error
messages. Falls back to the symbol when NIL.")
   (supports-vlisp-compile-p
    :initarg :supports-vlisp-compile-p
    :reader backend-supports-vlisp-compile-p
    :initform nil
    :documentation
    "Capability flag consumed by the CLI's --mode automation fast
path; only AutoCAD on Windows sets this true today."))
  (:documentation
   "Common superclass for every alfe backend. Concrete classes add
backend-private slots (the engine binary path, the file-protocol
workdir, the COM dispatch object, …) and specialise the generics
below."))

(defgeneric detect (backend &key)
  (:documentation
   "Return BACKEND (possibly populated with discovery results) if the
engine is available on this host, or signal
ALFE.ERROR:BACKEND-NOT-AVAILABLE otherwise. Backends may accept
backend-specific keyword arguments (e.g. :install-root, :prefer-arch).
The CLI default-resolver calls DETECT with no keywords."))

(defgeneric prepare-workdir (backend workdir-root &key)
  (:documentation
   "Build the per-run WORKDIR for this BACKEND under WORKDIR-ROOT,
including backend-specific subdirs (`protocol/` for CAD backends,
no extra structure for clautolisp). Returns the absolute workdir
pathname."))

(defgeneric start-engine (backend workdir &key dialect host
                                          mock-input bootstrap-phase
                                          interactive-p mode dwg
                                          load-encoding
                                          io-encoding
                                          source-encoding
                                          file-read-encoding file-write-encoding
                                          console-in-encoding console-out-encoding
                                          cadstdio-in-encoding cadstdio-out-encoding
                                          log-encoding
                                          terminal-in-encoding terminal-out-encoding
                                          cli-options version-text)
  (:documentation
   "Bring BACKEND up to the READY state under WORKDIR, returning a
session handle (a `session` instance, or a subclass thereof). For
clautolisp this binds an evaluation context; for CAD backends this
writes the runtime LSP, launches the engine, and polls status.txt
until READY.

The encoding SITUATIONS (encoding-situations-cli-options.issue, section 6
point 1) arrive one keyword per situation x direction, each the canonical
encoding name the user asked for (e.g. \"UTF-8\") or NIL for the backend
default: SOURCE-ENCODING (-Esource), FILE-READ-ENCODING / FILE-WRITE-ENCODING
(-Efile[-read|-write]), CONSOLE-IN-ENCODING / CONSOLE-OUT-ENCODING
(-Econsole[-in|-out]), CADSTDIO-IN-ENCODING / CADSTDIO-OUT-ENCODING
(-Ecadstdio[-in|-out]), LOG-ENCODING (-Elog) and TERMINAL-IN-ENCODING /
TERMINAL-OUT-ENCODING (-Eterminal[-in|-out]). ALFE.CLI:SITUATION-ENGINE-KEYWORDS
builds them: the bare -E / --encoding reaches source, file, log and terminal
but never console or cadstdio (product-fixed boundaries), and when the backend
is the clautolisp engine an explicit -Econsole is folded into the terminal
pair (its console is its terminal). A backend honours the situations it can
and ignores (or warns about) the others.

LOAD-ENCODING / IO-ENCODING are the legacy mirrors of SOURCE-ENCODING /
TERMINAL-*-ENCODING (the `source' / `terminal' resolution with the bare -E),
kept for compatibility with callers that pass only them; a backend prefers
the per-situation keyword when it is given.

CLI-OPTIONS is the fully-parsed CLAUTOLISP.AUTOLISP-CLI:CLI-OPTIONS
struct (or NIL). When non-NIL, the backend installs the matching
*AUTOLISP-…* globals (transmit-options.issue) in the engine — for
the in-process clautolisp backend that's a direct call into
INSTALL-TRANSMIT-VARIABLES against the just-created context; for
CAD backends that means emitting additional (setq …) forms into
run-common.lsp. The clautolisp subprocess variant ignores
CLI-OPTIONS — the spawned `clautolisp-sbcl` binary installs its
own *AUTOLISP-…* globals from its own argv."))

(defgeneric eval-plan (session plan)
  (:documentation
   "Execute an action PLAN (list of action records built by
ALFE.BACKEND:MAKE-ACTION) against SESSION. Returns an EVAL-RESULT."))

(defgeneric eval-plan-with-action-hooks (session plan before-action after-action)
  (:documentation
   "Execute PLAN against SESSION as EVAL-PLAN does, calling BEFORE-ACTION with
(ACTION INDEX) before each action and AFTER-ACTION with (ACTION INDEX RESULT)
after it, INDEX counting the actions of PLAN from 1 and RESULT the action's own
EVAL-RESULT. Returns the EVAL-RESULT of the whole plan. alfe's :PRE-ACTION and
:POST-ACTION plug-in hooks are called through it.

The default method evaluates PLAN one action at a time (one EVAL-PLAN call per
action) and stops at the first action that does not succeed. A backend that can
stop at the action boundaries of ONE run specialises it, so that the run is the
one EVAL-PLAN would make -- the clautolisp backend does, in both of its
variants (alfe-clautolisp-backend-semantic-parity.issue)."))

(defgeneric read-output (session &key timeout)
  (:documentation
   "Drain stdout and stderr captured since the previous call. Returns
(VALUES STDOUT STDERR). For in-process backends both strings may be
empty because output went straight to the live streams; for file-IPC
backends, this reads from `stdout.txt` and `stderr.txt`."))

(defgeneric send-input (session text)
  (:documentation
   "Send a line of user input. For clautolisp direct, push into the
eval thread's input channel. For CAD backends, atomic write to
`stdin.txt`."))

(defgeneric request-control (session command)
  (:documentation
   "Out-of-band control. COMMAND is one of :ping :shutdown :interrupt.
Backends signal ALFE.ERROR:BACKEND-PROTOCOL-ERROR on an unknown
command."))

(defgeneric shutdown (session &key reason)
  (:documentation
   "Tear down SESSION. Idempotent: a second SHUTDOWN on an already
:stopped session is a no-op. REASON is recorded in the session
handle for the CLI's exit-trace renderer."))

(defgeneric cleanup-workdir (backend workdir &key keep-p)
  (:documentation
   "Remove WORKDIR unless KEEP-P or $AUTOLISP_KEEP_WORKDIR is set.
Default method delegates to ALFE.WORKDIR:REMOVE-WORKDIR — backends
override only when they have extra cleanup (e.g. a lock-file the
CAD process might still hold)."))

(defgeneric collect-engine-log (backend workdir &key cli-options)
  (:documentation
   "The engine's own command-history log (LOGFILEMODE) of the run that used
WORKDIR, read after the engine has shut down and before the workdir is removed
(alfe --cad-log; the `log' encoding situation). Returns (values ENTRIES
STATUS): ENTRIES a list of (NAME . TEXT), one per log file in the order the
engine wrote them, TEXT decoded per -Elog (else the backend's measured
default) with LF line ends; STATUS :COLLECTED, :NONE (the engine wrote no
log) or :UNSUPPORTED (the backend has no CAD log for alfe to collect -- the
default)."))

(defmethod collect-engine-log ((backend backend) workdir &key cli-options)
  (declare (ignore workdir cli-options))
  (values '() :unsupported))

(defmethod backend-display-name :around ((backend backend))
  (or (call-next-method) (backend-name backend)))

(defmethod cleanup-workdir ((backend backend) workdir &key keep-p)
  (alfe.workdir:remove-workdir workdir :keep-p keep-p))

;;; --- session struct -------------------------------------------------

(defparameter +session-states+
  '(:booting :ready :running :done :stopping :stopped :failed)
  "Canonical session-state vocabulary. The CLI's verbose mode renders
state transitions in this order; backends must report into the same
keyword set so the trace stays uniform across in-process and
file-IPC paths.")

(defstruct (session
            (:constructor %make-session)
            (:copier nil))
  "Per-run state shared by every backend. Concrete backends subclass
this struct via :include to add their backend-specific live handle.
The state slot follows the +SESSION-STATES+ vocabulary."
  (backend  nil)
  (workdir  nil)
  (dialect  nil)
  ;; REQUEST-TIMEOUT: the per-request wait budget the user asked for via
  ;; --timeout / $AUTOLISP_WAIT_SECS, or NIL when unspecified (backends then
  ;; fall back to their built-in default). CAD backends thread this into
  ;; DRIVE-PROTOCOL-ACTIONS so `alfe --timeout N' actually bounds (or, at the
  ;; default, keeps alive) a long eval — see
  ;; alfe-request-timeout-aborts-long-eval.
  (request-timeout nil)
  (state    :booting :type (member :booting :ready :running :done
                                   :stopping :stopped :failed))
  ;; HANDLE is opaque; backends store their engine handle here when
  ;; they do not subclass SESSION (the in-process clautolisp backend
  ;; will likely subclass; the echo backend uses HANDLE for its
  ;; scripted answer table).
  (handle   nil))

(defun make-session (&rest initargs &key backend workdir dialect (state :booting)
                                         handle)
  (declare (ignore backend workdir dialect handle))
  (apply #'%make-session :state state initargs))

(defun session-state-set (session new-state)
  "Set SESSION's state, validating NEW-STATE against +SESSION-STATES+.
The validation is here, not on the slot, so that backends which
include SESSION inherit a single canonical check."
  (unless (member new-state +session-states+)
    (error "Unknown session state ~S (expected one of ~S)."
           new-state +session-states+))
  (setf (session-state session) new-state))

;;; --- action-plan helpers --------------------------------------------

(defstruct (action
            (:constructor %make-action))
  "One node in an alfe action plan. KIND is one of :load :eval :main
:interactive :quit; PAYLOAD is the per-kind payload:
  :load        — a plist (:path PATH :encoding ENCODING-OR-NIL)
  :eval        — the expression text as a string
  :main        — the entry-point symbol-name as a string
  :interactive — NIL
  :script-line — the line's text (--script-line): run at the engine's TOP
                 LEVEL after the other actions -- by a CAD from its command
                 script once the session has ended
  :detach      — a plist (:then COMMAND :timeout SECS): --detached, after
                 the start-up actions -- the CAD's server loop is left for a
                 GUI driver until the session is resumed (alfe-detached-mode)
  :quit        — NIL"
  (kind     :eval  :type keyword)
  (payload  nil))

(defun make-action (kind &optional payload)
  "Constructor exported to alfe.cli. Validates KIND."
  (unless (member kind '(:load :eval :main :interactive :script-line :detach :quit))
    (error "Unknown action kind ~S." kind))
  (%make-action :kind kind :payload payload))

(defun action-load (path &key encoding)
  (make-action :load (list :path path :encoding encoding)))

(defun action-eval (text)
  (make-action :eval text))

(defun action-main (symbol-name)
  (make-action :main symbol-name))

(defun action-interactive ()
  (make-action :interactive nil))

(defun action-quit ()
  (make-action :quit nil))

(defun action-detach (&key then timeout)
  (make-action :detach (list :then then :timeout timeout)))

(defun action-script-line (text)
  (make-action :script-line text))

;;; --- structured EVAL-PLAN result ------------------------------------

(defstruct (eval-result
            (:constructor make-eval-result))
  "Returned by EVAL-PLAN. STATUS is :success on a clean run, :failed
when the user script errored, :aborted when an out-of-band signal
unwound the plan. VALUE is the final form's value rendered as a
string (or NIL on a failure path). OUTPUT and ERROR-OUTPUT capture
the textual stdout/stderr produced by the run. CONDITION, when
non-NIL, is the originating ALFE.ERROR:BACKEND-ERROR."
  (status        :success :type (member :success :failed :aborted))
  (value         nil)
  (output        "" :type string)
  (error-output  "" :type string)
  (condition     nil)
  ;; The process exit status the ENGINE itself decided, or NIL to derive it
  ;; from STATUS. Set by the clautolisp backend, both variants alike: (exit
  ;; N) / (quit N) / an AUTOLISP-SET-STATUS, a file error (EX_NOINPUT) --
  ;; the statuses of CLAUTOLISP.AUTOLISP-CLI:ENGINE-EXIT-STATUS, what the
  ;; clautolisp program exits with (alfe-clautolisp-backend-semantic-
  ;; parity.issue).
  (exit-code     nil))

(defmethod eval-plan-with-action-hooks (session plan before-action after-action)
  (let ((results '()))
    (loop for action in plan
          for index from 1
          do (funcall before-action action index)
             (let ((result (eval-plan session (list action))))
               (push result results)
               (funcall after-action action index result)
               (unless (eq (eval-result-status result) :success)
                 (return))))
    (setf results (nreverse results))
    (let ((last (car (last results))))
      (make-eval-result
       :status (if last (eval-result-status last) :success)
       :value (and last (eval-result-value last))
       :output (apply #'concatenate 'string (mapcar #'eval-result-output results))
       :error-output (apply #'concatenate 'string
                            (mapcar #'eval-result-error-output results))
       :condition (and last (eval-result-condition last))
       :exit-code (and last (eval-result-exit-code last))))))


;;; --- A CAD crash's evidence (alfe-cad-crash-report-collection) --------

(defgeneric collect-crash-evidence (backend workdir &key abnormal-p)
  (:documentation "After the shutdown, before the cleanup: copy the crash
evidence of the CAD this run owned (crash events, dumps, the WER report) into
WORKDIR's crash/ directory, and log what it says. ABNORMAL-P: the run did not
end well (a failed start, a CAD that stopped answering, a shutdown that had to
terminate it). Returns true when a crash was attributed -- the workdir is then
kept. Never changes the run's exit status.")
  (:method (backend workdir &key abnormal-p)
    (declare (ignore backend workdir abnormal-p))
    nil))

;;; --- The run watchdog (alfe-bricscad-batch-hangs-past-timeout) --------
;;;
;;; Each wait of a CAD run has its own bound -- the READY wait, a request's
;;; --timeout, the shutdown's acknowledgement and kill waits -- but a step
;;; nobody bounded (a blocked file or process call, a hook, a helper that
;;; never returns) left alfe hanging until the CI job's own limit: a
;;; BricsCAD batch run with --timeout 1200 was killed by the runner at
;;; 3600 s, its output lost. The watchdog bounds every PHASE of the run as
;;; a whole: when one outlasts its bound plus *WATCHDOG-SLACK*, it says
;;; which phase, prints a backtrace of the stuck thread where it can, ends
;;; the CAD alfe launched (the emergency the backend registered once it had
;;; spawned it) and exits 75 (EX_TEMPFAIL).
;;;
;;; It is enabled by the alfe executable only (*RUN-WATCHDOG-ENABLED-P*):
;;; a test calling RUN or RUN-PLAN must never see its process exit.

(defvar *run-watchdog-enabled-p* nil
  "True in the alfe executable: RUN-PLAN then watches a CAD run's phases.")

(defparameter *watchdog-slack* 120
  "Seconds a phase may outlast its own bound before the watchdog ends the run.")

(defparameter *watchdog-teardown-bound* 300
  "Seconds the teardown (shutdown, CAD log, cleanup report, workdir) may take.")

(defvar *run-watchdog* nil
  "The current run's watchdog, or NIL. Set globally (never bound): the
watchdog thread and the backends must all see it.")

(defstruct (run-watchdog (:constructor %make-run-watchdog))
  (lock (bt:make-lock "alfe run watchdog"))
  (phase nil)
  (phase-start 0)
  (bound nil)
  (deadline nil)
  (emergency nil)
  (thread nil)
  (main-thread nil)
  (stream nil)
  (exit-fn nil)
  (stopped nil))

(defun %watchdog-now () (get-internal-real-time))

(defun %watchdog-elapsed (start)
  (/ (float (- (%watchdog-now) start)) internal-time-units-per-second))

(defun %watchdog-exit (code)
  "End the process at once with CODE, from the watchdog thread: the main
thread is stuck and cannot be asked to unwind."
  #+sbcl (sb-ext:exit :code code :abort t)
  #-sbcl (uiop:quit code nil))

(defun start-run-watchdog (&key (stream *error-output*) (exit-fn #'%watchdog-exit)
                                (period 1))
  "Start watching the current run (see the section comment). EXIT-FN, called
with the exit status, and PERIOD (seconds between two checks) are the
tests' knobs. Returns the watchdog."
  (stop-run-watchdog)
  (let ((watchdog (%make-run-watchdog :stream stream :exit-fn exit-fn
                                      :main-thread (bt:current-thread))))
    (setf (run-watchdog-thread watchdog)
          (bt:make-thread (lambda () (%watchdog-loop watchdog period))
                          :name "alfe run watchdog"))
    (setf *run-watchdog* watchdog)))

(defun stop-run-watchdog ()
  "Stop watching: the run is over (or a test is)."
  (let ((watchdog *run-watchdog*))
    (when watchdog
      (bt:with-lock-held ((run-watchdog-lock watchdog))
        (setf (run-watchdog-stopped watchdog) t))
      (setf *run-watchdog* nil))
    nil))

(defun watchdog-phase (phase seconds)
  "The run enters PHASE (a keyword), which must end within SECONDS plus
*WATCHDOG-SLACK*; SECONDS NIL: a phase with no bound of its own (a request
with no explicit --timeout, kept alive while the CAD lives). A no-op when no
watchdog runs."
  (let ((watchdog *run-watchdog*))
    (when watchdog
      (bt:with-lock-held ((run-watchdog-lock watchdog))
        (let ((now (%watchdog-now)))
          (setf (run-watchdog-phase watchdog) phase
                (run-watchdog-phase-start watchdog) now
                (run-watchdog-bound watchdog) seconds
                (run-watchdog-deadline watchdog)
                (and seconds
                     (+ now (round (* (+ seconds *watchdog-slack*)
                                      internal-time-units-per-second)))))))
      (alfe.logging:log-debug "watchdog: phase ~(~A~)~@[, bound ~D s~]" phase seconds))
    phase))

(defun watchdog-note-emergency (function)
  "FUNCTION ends the CAD this run launched, when the watchdog has to abandon
the run: each backend registers it as soon as it has spawned the engine.
NIL clears it."
  (let ((watchdog *run-watchdog*))
    (when watchdog
      (bt:with-lock-held ((run-watchdog-lock watchdog))
        (setf (run-watchdog-emergency watchdog) function))))
  function)

(defun %watchdog-loop (watchdog period)
  (loop
    (sleep period)
    (multiple-value-bind (stopped expired)
        (bt:with-lock-held ((run-watchdog-lock watchdog))
          (values (run-watchdog-stopped watchdog)
                  (let ((deadline (run-watchdog-deadline watchdog)))
                    (and deadline (> (%watchdog-now) deadline)))))
      (cond (stopped (return))
            (expired (%watchdog-fire watchdog) (return))))))

(defun %call-bounded (function seconds)
  "Call FUNCTION in its own thread, waiting at most SECONDS for it."
  (let* ((done nil)
         (thread (bt:make-thread (lambda () (ignore-errors (funcall function))
                                   (setf done t))
                                 :name "alfe watchdog task"))
         (begin (%watchdog-now)))
    (declare (ignorable thread))
    (loop until (or done (>= (%watchdog-elapsed begin) seconds))
          do (sleep 0.1))
    done))

(defun %watchdog-fire (watchdog)
  (let ((stream (run-watchdog-stream watchdog))
        phase bound began emergency)
    (bt:with-lock-held ((run-watchdog-lock watchdog))
      (setf phase (run-watchdog-phase watchdog)
            bound (run-watchdog-bound watchdog)
            began (run-watchdog-phase-start watchdog)
            emergency (run-watchdog-emergency watchdog)))
    (ignore-errors
     (format stream "~&alfe: watchdog: the ~(~A~) phase has run ~D s, past its bound of ~D s ~
(plus ~D s); the run is abandoned, exit status 75.~%"
             phase (round (%watchdog-elapsed began)) bound *watchdog-slack*)
     (finish-output stream))
    ;; Where the run stood: the stuck thread's backtrace, when it can be
    ;; interrupted (SBCL; not inside a blocking foreign call on Windows).
    #+sbcl
    (let ((main (run-watchdog-main-thread watchdog)))
      (when (and main (bt:thread-alive-p main))
        (%call-bounded
         (lambda ()
           (let ((printed nil))
             (ignore-errors
              (sb-thread:interrupt-thread
               main (lambda ()
                      (ignore-errors
                       (format stream "~&alfe: watchdog: backtrace of the stuck thread:~%")
                       (sb-debug:print-backtrace :stream stream :count 40)
                       (finish-output stream))
                      (setf printed t))))
             (loop repeat 50 until printed do (sleep 0.1))
             (unless printed
               (ignore-errors
                (format stream "~&alfe: watchdog: no backtrace (the thread is inside a blocking call)~%")))))
         10)))
    (when emergency
      (ignore-errors
       (format stream "~&alfe: watchdog: ending the CAD this run launched~%")
       (finish-output stream))
      (unless (%call-bounded emergency 80)
        (ignore-errors
         (format stream "~&alfe: watchdog: the CAD could not be ended in time~%"))))
    (ignore-errors (finish-output stream))
    (ignore-errors (finish-output *standard-output*))
    (funcall (run-watchdog-exit-fn watchdog) 75)))
