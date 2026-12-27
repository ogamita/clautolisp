;;;; autolisp-front-end/source/file-protocol.lisp
;;;;
;;;; alfe.protocol.file — the file-IPC driver shared by the BricsCAD
;;;; and AutoCAD backends. Phase 2 of the alfe rollout.
;;;;
;;;; Specified by ../issues/closed/alfe-file-protocol.issue and by
;;;; documentation/alfe--specifications.org sections "Protocole REPL
;;;; distant" and "Contrat AutoLISP côté runtime".
;;;;
;;;; The rationale lives in the spec: the AutoLISP REPL inside a CAD
;;;; engine has no IPC mechanism other than files (no sockets, no
;;;; pipes, no shared memory; the engine lives behind a GUI). So
;;;; alfe drops a small set of well-known files under
;;;; WORKDIR/protocol/ and the CAD-side runtime
;;;; (autolisp-remote-io.lsp, kept verbatim) reads/writes them on its
;;;; end. This file implements the *alfe-side* of that protocol — the
;;;; "shell" half of the legacy bash design.
;;;;
;;;; The contract is:
;;;;
;;;;   alfe atomically writes  stdin.txt / control.txt
;;;;   alfe reads incrementally stdout.txt / stderr.txt
;;;;   alfe polls               status.txt for state transitions
;;;;
;;;; "Atomically" means write to a temp file with a per-process suffix
;;;; (PATH.tmp.<pid>.<random>) and then RENAME-FILE onto the target.
;;;; The CAD-side runtime never sees a partial write.

(defpackage #:alfe.protocol.file
  (:use #:cl)
  (:import-from #:clautolisp.pathname-mapping #:present-file)
  (:import-from #:alfe.error
                #:backend-protocol-error)
  (:import-from #:alfe.workdir
                #:ensure-subdir
                #:current-pid)
  (:import-from #:clautolisp.autolisp-reader
                #:diagnostic
                #:diagnostic-code
                #:autolisp-dialect-strict)
  (:import-from #:clautolisp.autolisp-runtime
                #:derive-reader-options-for-dialect
                #:read-runtime-from-string)
  (:import-from #:alfe.logging
                #:log-debug
                #:log-verbose)
  (:export ;; session struct + accessors
           #:protocol-session
           #:make-protocol-session
           #:protocol-session-p
           #:protocol-session-workdir
           #:protocol-session-protocol-dir
           #:protocol-session-status-path
           #:protocol-session-stdin-path
           #:protocol-session-stdout-path
           #:protocol-session-stderr-path
           #:protocol-session-control-path
           #:protocol-session-heartbeat-path
           #:protocol-session-read-buffer-path
           #:protocol-session-runtime-info-path
           #:protocol-session-runtime-flags-path
           #:protocol-session-runtime-lsp-source
           #:protocol-session-runtime-lsp-staged
           #:protocol-session-bootstrap-lsp-source
           #:protocol-session-bootstrap-lsp-staged
           #:protocol-session-debug-log-path
           #:protocol-session-stdout-offset
           #:protocol-session-stderr-offset
           #:protocol-session-debug-log-offset
           #:protocol-session-console-encoding
           #:decode-console-octets
           ;; lifecycle
           #:init-session
           #:reset-session
           #:stage-runtime-lsp
           #:stage-bootstrap-lsp
           #:emit-run-common-lsp
           ;; atomic writes
           #:write-atomic-file
           ;; reads
           #:read-file-as-string
           #:last-non-empty-line
           #:read-current-status
           ;; status polling
           #:+status-booting+
           #:+status-ready-prefix+
           #:+status-detached-prefix+
           #:+status-resumed+
           #:+status-running-prefix+
           #:+status-done-prefix+
           #:+status-stopping+
           #:+status-stopped+
           #:+status-failed-prefix+
           #:wait-for-status
           #:wait-for-status-prefix
           #:starts-with-p
           ;; output draining
           #:drain-stdout
           #:drain-stderr
           #:drain-debug-log
           #:stream-debug-log-to-logger
           ;; line-to-form reader
           #:read-balanced-form-from-lines
           ;; control commands
           #:send-stdin
           #:send-control
           ;; heartbeat
           #:read-heartbeat
           #:read-runtime-flags))

(in-package #:alfe.protocol.file)

;;; --- protocol slot inventory ---------------------------------------
;;;
;;; The file layout below matches the spec's *AUTOLISP-PROTOCOL-*FILE*
;;; table byte-for-byte. The accessors return absolute pathnames so
;;; callers can hand them to OPEN, PROBE-FILE, or RENAME-FILE without
;;; re-merging.

;;; --- status vocabulary --------------------------------------------
;;;
;;; The constants below are defined here, *before* INIT-SESSION /
;;; RESET-SESSION reference them — SBCL otherwise warns about
;;; reading a not-yet-bound variable at compile time.

(defparameter +status-booting+         "BOOTING")
(defparameter +status-ready-prefix+    "READY")
(defparameter +status-running-prefix+  "RUNNING")
(defparameter +status-done-prefix+     "DONE")
(defparameter +status-stopping+        "STOPPING")
(defparameter +status-stopped+         "STOPPED")
(defparameter +status-failed-prefix+   "FAILED")
;; alfe-detached-mode: the runtime left its loop for a GUI driver
;; ("DETACHED N", N the last request processed), and came back for good
;; (RESUMED, then "READY N").
(defparameter +status-detached-prefix+ "DETACHED")
(defparameter +status-resumed+         "RESUMED")

(defparameter +protocol-files+
  '((:status         . "status.txt")
    (:stdin          . "stdin.txt")
    (:stdout         . "stdout.txt")
    (:stderr         . "stderr.txt")
    (:control        . "control.txt")
    (:heartbeat      . "heartbeat.txt")
    (:read-buffer    . "read-buffer.lsp")
    (:runtime-info   . "runtime-info.txt")
    (:runtime-flags  . "runtime-flags.txt"))
  "Alist mapping logical slot keyword to relative basename under the
session's protocol/ directory. Used by INIT-SESSION when building a
fresh session struct and by tests that want to assert the layout
matches the spec.

`:runtime-flags' is the side channel the CAD-side eval wrapper
republishes after every protocol request -- it carries the current
values of `*AUTOLISP-DEBUG*' / `*AUTOLISP-VERBOSE*' so the alfe-side
logger can mirror toggles a REPL user makes via `setq', regardless
of what the CLI flag was at startup.")

;;; --- session struct ------------------------------------------------

(defstruct (protocol-session (:constructor %make-protocol-session))
  "Per-run state for the file-IPC driver. Every CAD backend that
needs file-IPC builds one of these via INIT-SESSION and threads it
through the EVAL-PLAN generic.

The STDOUT-OFFSET / STDERR-OFFSET slots are advanced by DRAIN-STDOUT
and DRAIN-STDERR so successive reads see only the new bytes."
  (workdir                nil :type (or null pathname))
  (protocol-dir           nil :type (or null pathname))
  (status-path            nil :type (or null pathname))
  (stdin-path             nil :type (or null pathname))
  (stdout-path            nil :type (or null pathname))
  (stderr-path            nil :type (or null pathname))
  (control-path           nil :type (or null pathname))
  (heartbeat-path         nil :type (or null pathname))
  (read-buffer-path       nil :type (or null pathname))
  (runtime-info-path      nil :type (or null pathname))
  ;; Republished after every eval by the run-common.lsp wrapper --
  ;; carries the live values of *AUTOLISP-DEBUG* / *AUTOLISP-VERBOSE*
  ;; so the alfe-side logger can mirror toggles a REPL user makes
  ;; via (setq *autolisp-debug* …) regardless of the CLI flag.
  (runtime-flags-path     nil :type (or null pathname))
  ;; The path to the source autolisp-remote-io.lsp the caller wants
  ;; us to stage into WORKDIR/runtime/. NIL means "the CAD backend
  ;; provides it later" (Phase 3 wires this up; tests pass NIL).
  (runtime-lsp-source     nil :type (or null pathname string))
  (runtime-lsp-staged     nil :type (or null pathname))
  ;; Same pair for autolisp-bootstrap.lsp — the ~67 autolisp-* helper
  ;; defuns that the runtime's server loop calls into. Staged before
  ;; the runtime so its (load) order in run-common.lsp matches.
  (bootstrap-lsp-source   nil :type (or null pathname string))
  (bootstrap-lsp-staged   nil :type (or null pathname))
  ;; Path of the CAD-side debug log (workdir/logs/debug.log). The
  ;; emitted run-common.lsp writes one line per bootstrap milestone
  ;; here (gated on *AUTOLISP_DEBUG*); DRAIN-DEBUG-LOG / the polling
  ;; helpers stream those lines back to the alfe logger so the user
  ;; sees them under --debug without having to read the workdir.
  (debug-log-path         nil :type (or null pathname))
  (stdout-offset            0 :type unsigned-byte)
  (stderr-offset            0 :type unsigned-byte)
  (debug-log-offset         0 :type unsigned-byte)
  ;; G2: how DRAIN-STDOUT/-STDERR decode the CAD's console output. :AUTO (the
  ;; default) keeps the robust auto-detect cascade — behaviour-preserving; a
  ;; keyword (e.g. :utf-16le for accoreconsole, :cp1252) forces that codec.
  ;; Set from the resolved `console` situation encoding at session start.
  (console-encoding      :auto))

;;; --- INIT-SESSION --------------------------------------------------

(defun init-session (workdir &key runtime-lsp-source bootstrap-lsp-source)
  "Build a fresh PROTOCOL-SESSION under WORKDIR. Creates
WORKDIR/protocol/ with the spec's slot inventory, publishes the
initial `BOOTING` line to status.txt via the atomic-publish
primitive, leaves the other slots empty (or absent, depending on
the slot's contract). Returns the session.

RUNTIME-LSP-SOURCE, when provided, is the absolute path of the
upstream autolisp-remote-io.lsp the caller wants staged under
WORKDIR/runtime/; pass NIL when staging is the caller's job
(tests do this). BOOTSTRAP-LSP-SOURCE is the analogous knob for the
bootstrap helper file (autolisp-bootstrap.lsp)."
  (let* ((workdir (uiop:ensure-directory-pathname workdir))
         (protocol-dir (ensure-subdir workdir "protocol"))
         ;; Mirror the path emit-run-common-lsp computes for the CAD-
         ;; side debug log: workdir/logs/debug.log. We DON'T eagerly
         ;; create logs/ here — the emitter does that at run-common
         ;; emission time — but tracking the path lets the polling
         ;; helpers tail the file as soon as it appears on disk.
         (debug-log-path (merge-pathnames "logs/debug.log" workdir))
         (session (%make-protocol-session
                   :workdir workdir
                   :protocol-dir protocol-dir
                   :status-path (merge-pathnames "status.txt" protocol-dir)
                   :stdin-path (merge-pathnames "stdin.txt" protocol-dir)
                   :stdout-path (merge-pathnames "stdout.txt" protocol-dir)
                   :stderr-path (merge-pathnames "stderr.txt" protocol-dir)
                   :control-path (merge-pathnames "control.txt" protocol-dir)
                   :heartbeat-path (merge-pathnames "heartbeat.txt" protocol-dir)
                   :read-buffer-path (merge-pathnames "read-buffer.lsp"
                                                      protocol-dir)
                   :runtime-info-path (merge-pathnames "runtime-info.txt"
                                                       protocol-dir)
                   :runtime-flags-path (merge-pathnames "runtime-flags.txt"
                                                        protocol-dir)
                   :runtime-lsp-source runtime-lsp-source
                   :bootstrap-lsp-source bootstrap-lsp-source
                   :debug-log-path debug-log-path)))
    (ensure-directories-exist protocol-dir)
    ;; A WORKDIR used before (--workdir, $AUTOLISP_WORKDIR) still has the
    ;; last session's slots. Its control.txt usually says SHUTDOWN: the new
    ;; CAD read it as its first control, stopped before publishing READY, and
    ;; the start failed at the time-out -- every second run
    ;; (alfe-reused-workdir-stale-control.issue). Nothing of a past session
    ;; may reach the new one.
    (dolist (path (list (protocol-session-stdin-path session)
                        (protocol-session-control-path session)
                        (merge-pathnames "results.txt" protocol-dir)))
      (when (present-file path)
        (delete-file path)))
    ;; Pre-create the empty output streams so the CAD-side runtime's
    ;; first append doesn't have to race a missing file. The
    ;; non-output slots (stdin, control) are intentionally absent
    ;; until something is published into them — the runtime side
    ;; detects pending input by PROBE-FILE.
    (touch-file (protocol-session-stdout-path session) :truncate t)
    (touch-file (protocol-session-stderr-path session) :truncate t)
    ;; Publish BOOTING. Use the atomic publisher so the runtime
    ;; never reads a partial banner if it happens to be polling
    ;; this exact moment.
    (write-atomic-file (protocol-session-status-path session)
                       +status-booting+)
    session))

(defun reset-session (session)
  "Truncate the published-by-runtime output channels, clear pending
input, and re-publish `BOOTING` on status.txt. Used between
back-to-back runs against the same WORKDIR (rare; useful for
soak-tests)."
  (touch-file (protocol-session-stdout-path session) :truncate t)
  (touch-file (protocol-session-stderr-path session) :truncate t)
  (when (present-file (protocol-session-stdin-path session))
    (ignore-errors (delete-file (protocol-session-stdin-path session))))
  (when (present-file (protocol-session-control-path session))
    (ignore-errors (delete-file (protocol-session-control-path session))))
  (setf (protocol-session-stdout-offset session) 0
        (protocol-session-stderr-offset session) 0)
  (write-atomic-file (protocol-session-status-path session)
                     +status-booting+)
  session)

(defun touch-file (path &key truncate)
  "Ensure PATH exists as an empty (or freshly truncated) file. Used
to pre-create the runtime's output channels so a polling reader has
something to OPEN."
  (with-open-file (out path
                       :direction :output
                       :if-exists (if truncate :supersede :append)
                       :if-does-not-exist :create
                       :external-format :utf-8)
    ;; Mention OUT in a no-op so SBCL stops warning that we both
    ;; declare it ignored AND read it (via the implicit close).
    (force-output out))
  path)

;;; --- atomic-write primitive ---------------------------------------

(defparameter *atomic-write-counter* 0
  "Monotonically-incrementing counter used as the unique component of
each atomic-write temp suffix. Under threaded contention the shared
*RANDOM-STATE* doesn't guarantee distinct draws across threads (its
internal mutation isn't atomic on every implementation), so we lean
on a counter plus a per-process random seed instead.")

(defparameter *atomic-write-counter-lock*
  #+(or sbcl ccl) (bordeaux-threads:make-lock "atomic-write-counter")
  #-(or sbcl ccl) nil
  "Lock protecting *ATOMIC-WRITE-COUNTER*. Pure CL-with-no-threading
implementations leave this NIL — the lock-guarded path falls back
to direct INCF.")

(defun next-atomic-counter ()
  (cond
    (*atomic-write-counter-lock*
     (bordeaux-threads:with-lock-held (*atomic-write-counter-lock*)
       (incf *atomic-write-counter*)))
    (t (incf *atomic-write-counter*))))

(defun atomic-temp-path (target)
  "Return a sibling pathname of TARGET safe for use as the
write-then-rename staging file. The caller owns the lifetime.

The temp name is built by NAMESTRING-concatenation rather than via
MAKE-PATHNAME with a multi-dot :type, because SBCL escapes the dots
in pathname components (a :type of \"txt.tmp.123.abc\" round-trips
as `txt\\.tmp\\.123\\.abc` and RENAME-FILE then fails).

The uniqueness component is a (pid, monotonic counter) pair —
guaranteed distinct across every call within one process, regardless
of how many threads are racing. The legacy bash wrapper used
`$$.$RANDOM` which works for the same reason."
  (let* ((counter (next-atomic-counter))
         (suffix  (format nil ".tmp.~D.~D" (current-pid) counter))
         (base    (namestring target)))
    (pathname (concatenate 'string base suffix))))

(defparameter +write-atomic-file-rename-attempts+ 100
  "How many times WRITE-ATOMIC-FILE tries its overwriting rename, 20 ms apart,
before re-signalling. Only a transient Windows sharing violation ever uses more
than one; see WRITE-ATOMIC-FILE.")

(defun write-atomic-file (target content &key (external-format :utf-8)
                                              (newline-p t))
  "Atomically publish CONTENT (a string) at TARGET. The implementation
writes CONTENT to a uniquely-named sibling of TARGET, then
RENAME-FILE's it onto TARGET. RENAME-FILE is atomic per POSIX on
the same filesystem, so the reader either sees the previous version
or the new one, never a torn write.

NEWLINE-P appends a trailing newline when CONTENT does not already
end in one — the runtime's `read-line` expects line-oriented
inputs. Pass :newline-p nil for binary-ish writes (rare)."
  (let* ((temp (atomic-temp-path target))
         (text (if (and newline-p
                        (plusp (length content))
                        (not (char= (char content (1- (length content)))
                                    #\Newline)))
                   (concatenate 'string content (string #\Newline))
                   content)))
    (with-open-file (out temp
                         :direction :output
                         :if-exists :supersede
                         :if-does-not-exist :create
                         :external-format external-format)
      (write-string text out)
      (finish-output out))
    ;; Use UIOP's overwriting-rename helper rather than CL's
    ;; RENAME-FILE: the standard's RENAME-FILE doesn't promise to
    ;; replace an existing target — SBCL happens to inherit POSIX
    ;; rename(2)'s replace-on-success semantic and works, but CCL
    ;; raises "File exists" instead. UIOP:RENAME-FILE-OVERWRITING-
    ;; TARGET dispatches to the right primitive per implementation
    ;; (POSIX rename on Unix, MoveFileEx with
    ;; MOVEFILE_REPLACE_EXISTING on Windows) so the contract holds
    ;; cross-Lisp + cross-OS without us probing *features*.
    ;;
    ;; ON WINDOWS THAT OVERWRITE CAN FAIL TRANSIENTLY, and is retried.
    ;; UIOP's Windows path is delete-target then rename -- two calls -- and
    ;; either one fails with a sharing violation while the OTHER party still
    ;; has TARGET open: the CAD reading stdin.txt or control.txt, alfe's
    ;; poller reading status.txt character by character. READ-FILE-AS-STRING
    ;; already retries that window from the reading side; this is the
    ;; writing side, which had nothing, so one unlucky tick signalled a
    ;; FILE-ERROR out of a protocol write. In the test suite's mock CAD that
    ;; killed the mock thread and the driver reported a bare :ABORTED on a
    ;; loaded runner (mock-cad-protocol-tests-flake-on-native-windows). Bounded
    ;; (about 2 s), then the error is re-signalled and the temp file removed,
    ;; so a genuinely unwritable target still fails loudly. Dormant on POSIX,
    ;; where rename(2) replaces atomically and does not signal.
    ;;
    ;; ERROR, not FILE-ERROR: SBCL signals a FILE-ERROR here, but CCL a bare
    ;; SIMPLE-ERROR ("Failed to rename ... : -21"), which a FILE-ERROR clause
    ;; lets straight through -- no retry, and the temp file left behind
    ;; (measured: protocol-write-atomic-file-gives-up-loudly-and-cleans-its-temp
    ;; failed under CCL only). The call does nothing but the rename, so any
    ;; error it signals is the rename failing.
    ;;
    ;; UNLESS THE TEMP FILE IS GONE: then the rename was done. Nobody else knows
    ;; that name. SBCL looks for the TRUENAME of the target once it has renamed,
    ;; and signals an error when the reader has already taken the file and deleted
    ;; it, as the CAD does with stdin.txt and control.txt.
    (loop for attempt from 1
          do (handler-case
                 (progn (uiop:rename-file-overwriting-target temp target)
                        (return))
               (error (condition)
                 (unless (probe-file temp)
                   (return))
                 (when (>= attempt +write-atomic-file-rename-attempts+)
                   (ignore-errors (delete-file temp))
                   (error condition))
                 (sleep 0.02))))
    target))

;;; --- reads ---------------------------------------------------------

(defun read-file-as-string (path &key (external-format :utf-8))
  "Slurp the entire contents of PATH as a UTF-8 string. Returns the
empty string when PATH does not exist; this is what the protocol
expects when the runtime hasn't published anything yet.

Opens with :IF-DOES-NOT-EXIST NIL rather than probe-then-open. On
Windows WRITE-ATOMIC-FILE is non-atomic (delete-target + rename — see
that function's Windows note), so a hot channel like status.txt vanishes
for an instant on every rewrite. A probe-then-open would race into that
delete-gap and signal FILE-DOES-NOT-EXIST (the reader-side twin of the
write contention we relaxed); collapsing the check into the open makes a
transient absence read as empty — identical to a never-written file — so
the pollers simply try again on the next tick. On POSIX rename(2) is
atomic and this path never triggers.

The Windows delete-target+rename window has a second manifestation
:IF-DOES-NOT-EXIST NIL does NOT cover — the open can land while the
target handle is held for the replace and fail with ACCESS-DENIED /
sharing-violation (a FILE-ERROR, not a does-not-exist), which used to
escape as an unhandled SIMPLE-FILE-ERROR and abort the caller
(intermittent `test:alfe:windows` on the CAD sentinel test). We treat
that transient the same way as the delete-gap: retry a few times with a
short back-off and, failing that, read as empty so the poller tries
again on its next tick. The retry loop is dormant on POSIX (rename(2)
is atomic, so the branch never fires) and is bounded, so a genuinely
unreadable file degrades to empty rather than looping."
  (labels ((slurp ()
             (with-open-file (in path :direction :input
                                      :external-format external-format
                                      :if-does-not-exist nil)
               (if (null in)
                   ""
                   (with-output-to-string (out)
                     (loop for ch = (read-char in nil :eof)
                           until (eq ch :eof)
                           do (write-char ch out))))))
           (attempt (n)
             ;; A FILE-ERROR is the open-time ACCESS-DENIED the Windows
             ;; replace window raises; a STREAM-ERROR is the same window
             ;; caught mid-read (the handle invalidated as the target is
             ;; swapped). Both are transient for this hot-poll channel, so
             ;; retry briefly, then read as empty.
             (handler-case (slurp)
               ((or file-error stream-error) (condition)
                 (declare (ignore condition))
                 (if (plusp n)
                     (progn (sleep 0.01) (attempt (1- n)))
                     "")))))
    (attempt 5)))

(defun last-non-empty-line (text)
  "Return the last non-blank line of TEXT, or NIL if TEXT has none.
The status channel records the entire transition history (the
runtime appends to it); the *current* state is the last line.

Splits on BOTH #\\Return and #\\Newline so a CRLF-terminated file --
which BricsCAD/AutoCAD on Windows produce (`STOPPED\\r\\n`) -- yields
the bare value `STOPPED`, not `STOPPED\\r`. Without this the exact
WAIT-FOR-STATUS (used for the terminal STOPPED transition) never
matches on Windows -> the quit action times out -> the whole run is
misreported :ABORTED and shutdown then blocks. Prefix waits
(READY/RUNNING/DONE) tolerated the stray CR by luck; the exact one
did not."
  (let ((lines (remove "" (uiop:split-string
                           text :separator '(#\Return #\Newline))
                       :test #'string=)))
    (and lines (car (last lines)))))

(defun read-current-status (session)
  "Return the last non-empty line of SESSION's status.txt, or NIL
when the status file is missing or empty. The spec defines the
status channel as a *sequence* of transitions; this helper plucks
the live state for callers that only need a snapshot."
  (last-non-empty-line
   (read-file-as-string (protocol-session-status-path session))))

;;; --- status polling -----------------------------------------------

(defparameter *poll-initial-ms* 50
  "Initial back-off interval (milliseconds) used by the polling
helpers. The interval doubles each iteration up to *poll-max-ms*.")

(defparameter *poll-max-ms* 500
  "Upper bound on the back-off interval (milliseconds).")

(defun sleep-ms (ms)
  (sleep (/ ms 1000.0)))

(defun universal-time-now ()
  (get-internal-real-time))

(defun seconds-elapsed-since (start)
  (/ (float (- (universal-time-now) start))
     internal-time-units-per-second))

(defun wait-for-status (session expected &key (timeout 10))
  "Poll status.txt until its current line is STRING= to EXPECTED, or
TIMEOUT seconds have passed. Returns (values matched-p elapsed
last-status). Used for terminal transitions whose target is known
exactly (`BOOTING` → `STOPPED`, etc.).

On every tick we also drain workdir/logs/debug.log into the alfe
logger so any CAD-side debug lines surface in near-real time under
--debug; no-ops cheaply when the file is absent or empty."
  (let ((start (universal-time-now))
        (interval-ms *poll-initial-ms*)
        (last-seen nil))
    (loop
      (stream-debug-log-to-logger session)
      (setf last-seen (read-current-status session))
      (when (and last-seen (string= last-seen expected))
        (stream-debug-log-to-logger session) ; final tail
        (return (values t (seconds-elapsed-since start) last-seen)))
      (when (>= (seconds-elapsed-since start) timeout)
        (stream-debug-log-to-logger session) ; final tail
        (return (values nil (seconds-elapsed-since start) last-seen)))
      (sleep-ms interval-ms)
      (setf interval-ms (min *poll-max-ms* (* 2 interval-ms))))))

(defun starts-with-p (string prefix)
  "True iff STRING begins with PREFIX. Used by wait-for-status-prefix
to match `READY 0`, `RUNNING 7`, `DONE 7 OK`, etc., where the
suffix carries a request-counter we don't pin a priori."
  (and (>= (length string) (length prefix))
       (string= prefix string :end2 (length prefix))))

(defun wait-for-status-prefix (session prefix
                               &key (timeout 10) running-prefix alive-p fail-prefix)
  "Like WAIT-FOR-STATUS but matches by prefix — the spec's status
table has parameterised states (`READY N`, `RUNNING N`, `DONE N OK`)
whose counter is set by the runtime.

On every tick we also stream any new CAD-side debug-log lines through
the alfe logger (see STREAM-DEBUG-LOG-TO-LOGGER) so under --debug the
user sees the remote bootstrap progress as it happens. We also drain
once more before each return so the *final* state of the log (a crash
message, the last `runtime LOAD succeeded` line, etc.) is surfaced
before the helper hands control back.

RUNNING-aware liveness (alfe-request-timeout-aborts-long-eval): a
request-timeout should measure *unresponsiveness*, not the duration of
a legitimately long computation. When RUNNING-PREFIX and ALIVE-P are
supplied, TIMEOUT bounds only the handshake window — the time until the
engine acknowledges the request by publishing a status that starts with
RUNNING-PREFIX (e.g. \"RUNNING 7\"). Once that acknowledgement is seen
and (FUNCALL ALIVE-P) is true, the wall-clock deadline is extended so a
long (eval ...) is not aborted while its CAD process is alive. ALIVE-P
(a thunk over UIOP:PROCESS-ALIVE-P) is also polled every tick: a dead
engine aborts promptly, whatever the elapsed time. With neither key —
the default, and every pre-existing caller — the behaviour is an
unchanged plain wall-clock timeout."
  (log-debug "protocol: wait-for-status-prefix ~S (timeout ~A s~:[~;, running-aware~])"
             prefix timeout (and running-prefix alive-p))
  (let ((start (universal-time-now))
        (deadline timeout)                ; extended while RUNNING and alive
        (interval-ms *poll-initial-ms*)
        (last-seen nil)
        (prev-status nil)
        (running-seen nil))
    (loop
      (stream-debug-log-to-logger session)
      (setf last-seen (read-current-status session))
      ;; Log on CHANGE only — the polling loop runs many times,
      ;; we don't want to flood the debug stream with identical
      ;; status reads. Matches the bash-script
      ;; `wait_for_status` pattern.
      (when (and last-seen (not (equal last-seen prev-status)))
        (log-debug "protocol: status now ~S (elapsed ~,2F s)"
                   last-seen (seconds-elapsed-since start))
        (setf prev-status last-seen))
      ;; FAIL-PREFIX (e.g. "FAILED" while waiting for READY): the engine
      ;; said it will never get there -- return at once, the status holding
      ;; its reason.
      (when (and fail-prefix last-seen
                 (some (lambda (p) (eql 0 (search p last-seen)))
                       (if (listp fail-prefix) fail-prefix (list fail-prefix))))
        (stream-debug-log-to-logger session)
        (return (values nil (seconds-elapsed-since start) last-seen)))
      ;; A dead engine aborts immediately — never wait out the remaining
      ;; deadline for a process that can no longer publish anything.
      (when (and alive-p (not (funcall alive-p)))
        (log-debug "protocol: engine process is no longer alive after ~,2F s (last status ~S)"
                   (seconds-elapsed-since start) last-seen)
        (stream-debug-log-to-logger session) ; final tail
        (return (values nil (seconds-elapsed-since start) last-seen)))
      (when (and last-seen (starts-with-p last-seen prefix))
        (log-debug "protocol: matched ~S after ~,2F s"
                   prefix (seconds-elapsed-since start))
        (stream-debug-log-to-logger session) ; final tail
        (return (values t (seconds-elapsed-since start) last-seen)))
      ;; Note the RUNNING N acknowledgement: proof the engine accepted the
      ;; request and is computing, so wall-clock alone must not kill it.
      (when (and running-prefix last-seen
                 (starts-with-p last-seen running-prefix))
        (setf running-seen t))
      (when (>= (seconds-elapsed-since start) deadline)
        (cond
          ;; Handshake done + engine alive: the deadline only guarded the
          ;; READY->RUNNING window. Push it forward and keep waiting on the
          ;; DONE prefix / liveness rather than aborting a live computation.
          ((and running-seen alive-p (funcall alive-p))
           (log-debug "protocol: ~,2F s elapsed but engine is RUNNING and alive; extending deadline"
                      (seconds-elapsed-since start))
           (setf deadline (+ (seconds-elapsed-since start) timeout)))
          (t
           (log-debug "protocol: timeout after ~,2F s (last status ~S)"
                      (seconds-elapsed-since start) last-seen)
           (stream-debug-log-to-logger session) ; final tail
           (return (values nil (seconds-elapsed-since start) last-seen)))))
      (sleep-ms interval-ms)
      (setf interval-ms (min *poll-max-ms* (* 2 interval-ms))))))

;;; --- output draining -----------------------------------------------

;;; --- robust console decoding (alfe-accoreconsole-encoding.issue) ----------
;;;
;;; The channel files carry whatever the CAD-resident runtime and the CAD
;;; console emit. That is UTF-8 for clautolisp and BricsCAD, but AutoCAD's
;;; accoreconsole on a non-UTF-8 Windows (e.g. French) writes UTF-16LE — a
;;; hard :UTF-8 external-format then dies with a decoding error mid-bootstrap.
;;; We instead read the raw octets and decode DEFENSIVELY: detect UTF-16LE
;;; (BOM or the NUL-at-odd-index pattern of ASCII-in-UTF-16), honour a UTF-8
;;; BOM, else decode UTF-8 with a per-byte Latin-1 fallback so no octet
;;; sequence can ever crash the reader. ASCII (the probe verdict lines) comes
;;; through intact in every case.

(defun %utf8-continuation-p (b) (= (logand b #xC0) #x80))

(defun %looks-utf-16le-p (bytes)
  "Heuristic UTF-16LE detection: a leading FF FE BOM, or — for pure ASCII
text encoded as UTF-16LE — a NUL byte at most odd indices."
  (let ((n (length bytes)))
    (cond
      ((and (>= n 2) (= (aref bytes 0) #xFF) (= (aref bytes 1) #xFE)) t)
      ((< n 4) nil)
      (t (let ((odd 0) (pairs 0))
           (loop for i from 1 below n by 2
                 do (incf pairs)
                    (when (zerop (aref bytes i)) (incf odd)))
           (and (plusp pairs) (>= odd (floor pairs 2))))))))

(defun %decode-utf-16le (bytes)
  "Decode BYTES as UTF-16LE (BMP; a leading BOM and lone surrogate halves
are skipped)."
  (with-output-to-string (out)
    (let ((start (if (and (>= (length bytes) 2)
                          (= (aref bytes 0) #xFF) (= (aref bytes 1) #xFE))
                     2 0)))
      (loop for i from start below (1- (length bytes)) by 2
            for code = (logior (aref bytes i) (ash (aref bytes (1+ i)) 8))
            unless (<= #xD800 code #xDFFF)
              do (write-char (code-char code) out)))))

(defun %decode-utf-8-lenient (bytes &optional (start 0))
  "Decode BYTES from START as UTF-8; any malformed byte is taken as its
Latin-1 character, so the decode never fails."
  (with-output-to-string (out)
    (let ((i start) (n (length bytes)))
      (flet ((c (k) (aref bytes k)))
        (loop while (< i n) do
          (let ((b (c i)))
            (cond
              ((< b #x80) (write-char (code-char b) out) (incf i))
              ((and (<= #xC2 b #xDF) (< (1+ i) n) (%utf8-continuation-p (c (1+ i))))
               (write-char (code-char (logior (ash (logand b #x1F) 6)
                                              (logand (c (1+ i)) #x3F)))
                           out)
               (incf i 2))
              ((and (<= #xE0 b #xEF) (< (+ i 2) n)
                    (%utf8-continuation-p (c (1+ i))) (%utf8-continuation-p (c (+ i 2))))
               (write-char (code-char (logior (ash (logand b #x0F) 12)
                                              (ash (logand (c (1+ i)) #x3F) 6)
                                              (logand (c (+ i 2)) #x3F)))
                           out)
               (incf i 3))
              ((and (<= #xF0 b #xF4) (< (+ i 3) n)
                    (%utf8-continuation-p (c (1+ i))) (%utf8-continuation-p (c (+ i 2)))
                    (%utf8-continuation-p (c (+ i 3))))
               (write-char (code-char (logior (ash (logand b #x07) 18)
                                              (ash (logand (c (1+ i)) #x3F) 12)
                                              (ash (logand (c (+ i 2)) #x3F) 6)
                                              (logand (c (+ i 3)) #x3F)))
                           out)
               (incf i 4))
              (t (write-char (code-char b) out) (incf i)))))))))

;;; The Windows-1252 (cp1252) 0x80–0x9F band maps to characters OTHER than the
;;; matching Latin-1 C1 controls — the euro at 0x80 being the one that bites.
;;; NIL slots (0x81/8D/8F/90/9D are undefined in cp1252) fall back to the raw
;;; byte so the decode still never fails.
(defparameter *cp1252-c1-table*
  #(#x20AC nil    #x201A #x0192 #x201E #x2026 #x2020 #x2021
    #x02C6 #x2030 #x0160 #x2039 #x0152 nil    #x017D nil
    nil    #x2018 #x2019 #x201C #x201D #x2022 #x2013 #x2014
    #x02DC #x2122 #x0161 #x203A #x0153 nil    #x017E #x0178)
  "cp1252 code points for bytes #x80–#x9F; NIL = undefined (use the byte).")

(defun %decode-latin1 (bytes &optional (start 0))
  "Every byte → its code-char (ISO-8859-1 is a total single-byte codec)."
  (let ((out (make-string (- (length bytes) start))))
    (loop for i from start below (length bytes)
          do (setf (char out (- i start)) (code-char (aref bytes i))))
    out))

(defun %decode-cp1252 (bytes &optional (start 0))
  "Decode BYTES as Windows-1252: 0x80–0x9F via *CP1252-C1-TABLE*, all other
bytes as ISO-8859-1. Never signals."
  (with-output-to-string (out)
    (loop for i from start below (length bytes)
          for b = (aref bytes i)
          do (write-char
              (code-char (if (<= #x80 b #x9F)
                             (or (aref *cp1252-c1-table* (- b #x80)) b)
                             b))
              out))))

(defun %decode-console-octets-auto (bytes)
  "The robust auto-detect cascade: UTF-16LE (BOM or heuristic), a UTF-8 BOM,
else lenient UTF-8. Never signals. This is the behaviour of the distinguished
:AUTO encoding — and the default, so an un-configured console is decoded
exactly as before G2."
  (cond
    ((%looks-utf-16le-p bytes) (%decode-utf-16le bytes))
    ((and (>= (length bytes) 3)
          (= (aref bytes 0) #xEF) (= (aref bytes 1) #xBB) (= (aref bytes 2) #xBF))
     (%decode-utf-8-lenient bytes 3))
    (t (%decode-utf-8-lenient bytes))))

(defun %canonical-console-encoding (encoding)
  "Fold an encoding designator (keyword or string, any case/aliases) to one of
the console decoder's canonical keywords, or :AUTO for nil / unknown."
  (cond
    ((null encoding) :auto)
    ((stringp encoding)
     (%canonical-console-encoding
      (intern (string-upcase (substitute #\- #\_ encoding)) :keyword)))
    (t (case encoding
         ((:auto) :auto)
         ((:utf-16le :utf16le :utf-16 :utf16 :ucs-2le) :utf-16le)
         ((:utf-8 :utf8) :utf-8)
         ((:iso-8859-1 :iso8859-1 :latin-1 :latin1 :ansi) :iso-8859-1)
         ((:cp1252 :windows-1252 :cp-1252) :cp1252)
         ((:us-ascii :ascii) :us-ascii)
         (t :auto)))))

(defun decode-console-octets (bytes &optional (encoding :auto))
  "Decode a channel octet vector to a string, never signalling. ENCODING
selects the codec; the default :AUTO runs the robust auto-detect cascade
(UTF-16LE / UTF-8 BOM / lenient UTF-8) — i.e. exactly the pre-G2 behaviour.
An explicit keyword/string (utf-16le, utf-8, iso-8859-1, cp1252, us-ascii)
decodes as that; anything unrecognised falls back to :AUTO."
  (if (zerop (length bytes))
      ""
      (ecase (%canonical-console-encoding encoding)
        (:auto      (%decode-console-octets-auto bytes))
        (:utf-16le  (%decode-utf-16le bytes))
        (:utf-8     (%decode-utf-8-lenient
                     bytes
                     (if (and (>= (length bytes) 3)
                              (= (aref bytes 0) #xEF) (= (aref bytes 1) #xBB)
                              (= (aref bytes 2) #xBF))
                         3 0)))
        (:iso-8859-1 (%decode-latin1 bytes))
        (:cp1252     (%decode-cp1252 bytes))
        ;; US-ASCII bytes are Latin-1-identical for ≤0x7F; keep >0x7F as the
        ;; raw byte rather than signalling (robustness over strictness here).
        (:us-ascii   (%decode-latin1 bytes)))))

(defun drain-channel (path offset-place &optional (encoding :auto))
  "Generic incremental reader. Opens PATH, skips to the saved OFFSET-PLACE
*byte* position, reads the rest as raw octets, decodes them
(DECODE-CONSOLE-OCTETS with ENCODING — :AUTO = the robust UTF-16LE / UTF-8 /
Latin-1 cascade, never signals), and advances OFFSET-PLACE to the new file
length. Returns the new text; the empty string when PATH does not exist yet.

The offset is a BYTE offset (was characters+UTF-8): the channel encoding
is not knowable ahead of time — accoreconsole on a non-UTF-8 Windows
writes UTF-16LE — so a hard character reader crashed bootstrap
(alfe-accoreconsole-encoding.issue). Only DRAIN-CHANNEL reads the offset,
so switching its basis to bytes is self-consistent."
  (cond
    ((not (present-file path)) "")
    (t
     (with-open-file (in path :direction :input
                              :element-type '(unsigned-byte 8))
       (let ((start (funcall offset-place))
             (end (file-length in)))
         (cond
           ((>= start end) "")
           (t
            (file-position in start)
            (let* ((buf (make-array (- end start) :element-type '(unsigned-byte 8)))
                   (got (read-sequence buf in)))
              (funcall offset-place (+ start got))
              (decode-console-octets (if (= got (length buf))
                                         buf
                                         (subseq buf 0 got))
                                     encoding)))))))))

(defun drain-stdout (session)
  "Return the bytes published to stdout.txt since the previous
DRAIN-STDOUT call. Advances SESSION's offset."
  (drain-channel
   (protocol-session-stdout-path session)
   (lambda (&optional new-value)
     (if new-value
         (setf (protocol-session-stdout-offset session) new-value)
         (protocol-session-stdout-offset session)))
   (protocol-session-console-encoding session)))

(defun drain-stderr (session)
  "Mirror of DRAIN-STDOUT for the stderr channel."
  (drain-channel
   (protocol-session-stderr-path session)
   (lambda (&optional new-value)
     (if new-value
         (setf (protocol-session-stderr-offset session) new-value)
         (protocol-session-stderr-offset session)))
   (protocol-session-console-encoding session)))

(defun drain-debug-log (session)
  "Read any new bytes from the CAD-side debug log (workdir/logs/debug.log)
since the previous call, and return them as a string. Empty string when
the file doesn't exist yet (the CAD hasn't published anything) or when
nothing new has been appended since the last drain. Advances the
SESSION's DEBUG-LOG-OFFSET as a side-effect.

The log is populated by the CAD-side ALFE-DEBUG-LOG helper that
EMIT-RUN-COMMON-LSP wires up; that helper no-ops when *AUTOLISP_DEBUG*
is nil, so under non-debug runs this drain consistently returns the
empty string and does no useful work — cheap enough to call on every
status-poll tick."
  (drain-channel
   (protocol-session-debug-log-path session)
   (lambda (&optional new-value)
     (if new-value
         (setf (protocol-session-debug-log-offset session) new-value)
         (protocol-session-debug-log-offset session)))))

(defun stream-debug-log-to-logger (session)
  "Drain any new lines from the CAD-side debug log and emit each one
through alfe.logging:log-debug so the user sees them under --debug
without having to inspect the workdir. Returns the number of lines
emitted (0 when the log is empty / not present, so the caller can
gate on it for a heartbeat-style status line).

Called from the protocol-polling helpers (WAIT-FOR-STATUS / WAIT-FOR-
STATUS-PREFIX) on every tick, so the CAD's bootstrap milestones
appear in alfe's output in near-real time. The CAD-side ALFE-DEBUG-LOG
helper writes one line per milestone (prefixed `[CAD] `), and this
function emits each verbatim so the source is unambiguous."
  (let* ((chunk (drain-debug-log session))
         (count 0))
    (when (plusp (length chunk))
      (dolist (line (uiop:split-string chunk :separator '(#\Newline)))
        (when (plusp (length line))
          (log-debug "~A" line)
          (incf count))))
    count))

;;; --- line-to-form reader ------------------------------------------

(defun incomplete-form-error-p (condition)
  "True iff CONDITION carries the reader's :unexpected-eof
diagnostic. Used by READ-BALANCED-FORM-FROM-LINES to know whether
to ask the line-source for another continuation."
  (let* ((arguments (simple-condition-format-arguments condition))
         (first (and arguments (first arguments))))
    (and (typep first 'diagnostic)
         (member (diagnostic-code first) '(:unexpected-eof :unterminated-string)))))

(defun read-balanced-form-from-lines (line-source
                                      &key (dialect (autolisp-dialect-strict))
                                           (source-name "<protocol-stdin>"))
  "Pull lines from LINE-SOURCE (a thunk returning the next line as a
string, or NIL on EOF) until the accumulated text is parser-
balanced under DIALECT. Returns (values text eof-p), where TEXT is
the concatenated lines suitable for hand-off to
READ-RUNTIME-FROM-STRING, or NIL on EOF without any line.

This is the alfe-side counterpart of the CAD runtime's
`autolisp-protocol-remote-read` — both sides agree on the same
parser, so a multi-line form composed line-by-line on the wire
reassembles identically on both sides."
  (let ((accumulated nil))
    (loop
      (let ((line (funcall line-source)))
        (cond
          ((and (null line) (null accumulated))
           (return (values nil t)))
          ((null line)
           (return (values accumulated nil)))
          (t
           (setf accumulated
                 (if accumulated
                     (concatenate 'string accumulated (string #\Newline) line)
                     line))
           (handler-case
               (progn
                 (read-runtime-from-string
                  accumulated
                  :options (derive-reader-options-for-dialect
                            dialect :source-name source-name))
                 (return (values accumulated nil)))
             (simple-error (condition)
               (unless (incomplete-form-error-p condition)
                 ;; Genuine reader error — surface the text so the
                 ;; caller can decide whether to error or retry.
                 (return (values accumulated nil)))))))))))

;;; --- control sender ------------------------------------------------

(defparameter +control-commands+ '("PING" "PREPARE-SHUTDOWN" "SHUTDOWN" "INTERRUPT" "DETACH")
  "The full set of out-of-band commands the spec defines for
control.txt. Listed here so SEND-CONTROL can refuse anything
unrecognised before it reaches the wire.")

(defun wait-for-slot-free (path &key (timeout 5))
  "Poll until PATH does not exist (the runtime has consumed any
previously-published value), or TIMEOUT expires. Returns T iff the
slot was found free within the budget."
  (let ((start (universal-time-now))
        (interval-ms *poll-initial-ms*))
    (loop
      (unless (present-file path)
        (return t))
      (when (>= (seconds-elapsed-since start) timeout)
        (return nil))
      (sleep-ms interval-ms)
      (setf interval-ms (min *poll-max-ms* (* 2 interval-ms))))))

(defun send-stdin (session text &key (wait-timeout 5))
  "Atomically publish TEXT into stdin.txt. Waits up to WAIT-TIMEOUT
seconds for any prior publication to be consumed (the runtime's
consumption is destructive: it deletes the file after reading), so
back-to-back sends don't lose lines. Signals BACKEND-PROTOCOL-ERROR
when the slot stays occupied past the timeout."
  (let ((path (protocol-session-stdin-path session)))
    (unless (wait-for-slot-free path :timeout wait-timeout)
      (error 'backend-protocol-error
             :backend :file-protocol
             :code :stdin-busy
             :message (format nil "stdin.txt did not become free within ~D s"
                              wait-timeout)
             :details (list :path path)))
    (write-atomic-file path text)))

(defun send-control (session command &key (wait-timeout 5))
  "Atomically publish COMMAND into control.txt. COMMAND is one of
:ping :shutdown :interrupt; SEND-CONTROL refuses anything else with
BACKEND-PROTOCOL-ERROR."
  (let ((path (protocol-session-control-path session))
        (text (case command
                (:ping      "PING")
                (:prepare-shutdown "PREPARE-SHUTDOWN")
                (:shutdown  "SHUTDOWN")
                (:interrupt "INTERRUPT")
                (:detach    "DETACH")
                (otherwise
                 (error 'backend-protocol-error
                        :backend :file-protocol
                        :code :unknown-control
                        :message (format nil "Unknown control command ~S"
                                         command)
                        :details (list :command command
                                       :allowed +control-commands+))))))
    (unless (wait-for-slot-free path :timeout wait-timeout)
      (error 'backend-protocol-error
             :backend :file-protocol
             :code :control-busy
             :message (format nil "control.txt did not become free within ~D s"
                              wait-timeout)
             :details (list :path path)))
    (write-atomic-file path text)))

;;; --- heartbeat -----------------------------------------------------

(defun read-heartbeat (session)
  "Return the last line of heartbeat.txt (the timestamp the runtime
last published), or NIL when no heartbeat has been published yet.
Absence is NOT an error: the spec calls heartbeat publication
optional."
  (let ((text (read-file-as-string
               (protocol-session-heartbeat-path session))))
    (and (plusp (length text))
         (last-non-empty-line text))))

(defun read-runtime-flags (session)
  "Return a property list of the current values of the CAD-side
runtime flags as last republished by the run-common.lsp eval
wrapper. The file is laid out one `KEY=VALUE' line per flag; we
parse the documented keys (DEBUG, VERBOSE) into the keyword plist
keys :DEBUG and :VERBOSE with T / NIL values.

Returns NIL when the file does not exist yet (the CAD hasn't gone
through its first eval) or when the parse comes up empty -- callers
should treat NIL as `no new information' and keep the alfe-side
verbosity at whatever it currently is."
  (let ((text (read-file-as-string
               (protocol-session-runtime-flags-path session)))
        (plist nil))
    (when (plusp (length text))
      (dolist (line (uiop:split-string text :separator '(#\Newline)))
        (let ((eq-pos (position #\= line)))
          (when eq-pos
            (let* ((raw-key (string-trim '(#\Space #\Tab #\Return)
                                         (subseq line 0 eq-pos)))
                   (raw-val (string-trim '(#\Space #\Tab #\Return)
                                         (subseq line (1+ eq-pos))))
                   (key (intern (string-upcase raw-key) :keyword))
                   (val (cond
                          ((string= raw-val "1") t)
                          ((string-equal raw-val "T") t)
                          ((zerop (length raw-val)) nil)
                          ((string= raw-val "0") nil)
                          ((string-equal raw-val "NIL") nil)
                          (t raw-val))))
              (setf (getf plist key) val))))))
    plist))

;;; --- run-common.lsp emitter ---------------------------------------
;;;
;;; This emitter materialises the run-common.lsp template documented
;;; in the spec (section "Emitted run-common.lsp template"), with
;;; placeholders bound to session-resolved absolute paths. The
;;; AutoLISP runtime (autolisp-remote-io.lsp) consumes
;;; *AUTOLISP_PROTOCOL_*FILE* globals (underscore-separated) while
;;; the spec template uses *AUTOLISP-PROTOCOL-*FILE* (hyphen-
;;; separated). To keep both consumers happy without forking the
;;; runtime we emit *both* spellings; AutoLISP's case-insensitive
;;; reader treats them as distinct identifiers because of the
;;; underscore-vs-hyphen difference.

(defun stringify-path (path)
  "Render PATH as an absolute namestring suitable for embedding in
AutoLISP source. Returns the empty string when PATH is NIL so the
emitted source still parses."
  (if path
      (namestring (truename* path))
      ""))

(defun truename* (path)
  "TRUENAME that doesn't signal when PATH refers to a not-yet-created
file. The protocol slots may not exist at emit time; the runtime
will create them. We prefer TRUENAME for the parent directory to
canonicalise but accept the merged path otherwise."
  (or (present-file path)
      (handler-case
          (merge-pathnames (file-namestring path)
                           (truename (make-pathname
                                      :defaults path
                                      :name nil :type nil :version nil)))
        (error () path))))

(defun bool->autolisp (boolean)
  (if boolean "T" "nil"))

(defun %render-autolisp-literal-element (value)
  "Render VALUE as its element-position spelling inside an already
quoted list context — symbols are bare, strings are quoted, lists
are parenthesised without a leading apostrophe. Inverse helper to
%RENDER-AUTOLISP-LITERAL, which prepends the apostrophe at top
level only."
  (cond
    ((null value) "nil")
    ((eq value t) "t")
    ((typep value 'clautolisp.autolisp-runtime:autolisp-symbol)
     (clautolisp.autolisp-runtime:autolisp-symbol-name value))
    ((typep value 'clautolisp.autolisp-runtime:autolisp-string)
     (format nil "~S"
             (clautolisp.autolisp-runtime.internal::autolisp-string-value value)))
    ((integerp value) (format nil "~D" value))
    ((consp value)
     ;; Nested list inside an already-quoted context: bare parens,
     ;; no extra apostrophe.
     (format nil "(~{~A~^ ~})"
             (mapcar #'%render-autolisp-literal-element value)))
    (t (format nil "~S" value))))

(defun %render-autolisp-literal (value)
  "Render VALUE as the AutoLISP literal source the remote engine
will read via LOAD. Used by EMIT-CLI-TRANSMIT-BINDINGS to format
the CLI-derived globals into setq forms. A list value is rendered
with a single leading apostrophe (`'(…)`); nested lists inside
are rendered bare (`(…)`) to avoid double-quoting."
  (cond
    ((null value) "nil")
    ((eq value t) "t")
    ((typep value 'clautolisp.autolisp-runtime:autolisp-symbol)
     (format nil "'~A"
             (clautolisp.autolisp-runtime:autolisp-symbol-name value)))
    ((typep value 'clautolisp.autolisp-runtime:autolisp-string)
     (format nil "~S"
             (clautolisp.autolisp-runtime.internal::autolisp-string-value value)))
    ((integerp value) (format nil "~D" value))
    ((consp value)
     (format nil "'(~{~A~^ ~})"
             (mapcar #'%render-autolisp-literal-element value)))
    (t (format nil "~S" value))))

(defun emit-cli-transmit-bindings (stream cli-options version-text emit-var
                                   &key (backend-name "CLAUTOLISP"))
  "Walk ALFE.CLI:CLI-OPTIONS-TRANSMIT-BINDINGS-FOR-ALFE on
CLI-OPTIONS (the alfe-side action-object → cons translation
wrapper) and emit a setq form per binding via EMIT-VAR (which
already knows the hyphen + underscore pairing convention). Skip
the dynamically-scoped *AUTOLISP-INTERACTIVE* / *AUTOLISP-LOAD-
PATHNAME* / *AUTOLISP-EXPRESSION* — those are set per-action by
the runtime, not statically at run-common emission. The HELP
string is omitted by default to keep run-common.lsp small; user
code that needs it can re-derive it from --help on demand.

BACKEND-NAME is the engine identity emitted as *AUTOLISP-BACKEND*
on the CAD-side runtime: \"BRICSCAD\" for the bricscad backend,
\"AUTOCAD\" for the autocad backend. *AUTOLISP-FRONTEND* always
emits as ALFE here — only alfe ships run-common.lsp."
  (declare (ignore stream))
  (let* ((bindings (alfe.cli:cli-options-transmit-bindings-for-alfe
                    cli-options
                    :backend backend-name
                    :version-text version-text))
         (skip '("*AUTOLISP-INTERACTIVE*"
                 "*AUTOLISP-LOAD-PATHNAME*"
                 "*AUTOLISP-EXPRESSION*"
                 "*AUTOLISP-HELP*")))
    (dolist (binding bindings)
      (let ((name (first binding))
            (value (second binding)))
        (unless (member name skip :test #'string=)
          (funcall emit-var
                   name
                   ;; Underscore-variant for the AutoCAD reader: the
                   ;; transmit globals are part of the same ;-_-
                   ;; double-emission scheme as the protocol slots.
                   (substitute #\_ #\- name)
                   (%render-autolisp-literal value)))))))

(defun autocad-target-p (backend-name cli-options)
  "True when this session targets AutoCAD — the engine whose `defun'
has no `&rest', so the fixed-arity shadows are the alternative to
install.

TWO signals, because neither alone covers every call. BACKEND-NAME is
what a real run carries (\"AUTOCAD\" / \"BRICSCAD\"): START-ENGINE on a
CAD backend IGNORES the :dialect argument, so CLI-OPTIONS still holds
the raw --dialect, which is :clautolisp whenever the user gave none. The
dialect is what a clautolisp-hosted session carries, where the backend
name says nothing about the CAD being emulated. NIL for BricsCAD and
for the vendor-neutral profiles, which keep probing the host.

The dialect keyword is resolved through the reader's registry, the
single place that knows the product behind a name (`autocad',
`autocad-2022', `autocad-mac', …)."
  (let* ((name (and cli-options (alfe.cli:cli-options-dialect cli-options)))
         (dialect (and name
                       (clautolisp.autolisp-reader:find-autolisp-dialect name))))
    (if (or (and backend-name (string-equal "AUTOCAD" backend-name))
            (and dialect
                 (eq :autocad
                     (clautolisp.autolisp-reader:autolisp-dialect-product
                      dialect))))
        t
        nil)))

(defun emit-run-common-lsp (session
                            &key (path
                                   (merge-pathnames
                                    "run-common.lsp"
                                    (protocol-session-workdir session)))
                                 (version '(0 0 3))
                                 (bootstrap-phase :full)
                                 (use-remote-protocol-p t)
                                 (quit-on-finish-p t)
                                 (quit-after-session-p nil)
                                 (debug-p nil)
                                 (invocation-dir (uiop:getcwd))
                                 (log-name "autolisp-session.log")
                                 cli-options
                                 version-text
                                 (backend-name "CLAUTOLISP")
                                 (variant nil)
                                 (open-write-ccs nil)
                                 (open-write-arg nil)
                                 (assume-no-rest-p
                                  (autocad-target-p backend-name cli-options)))
  "Write the run-common.lsp init script the CAD-side runtime sources
at startup. Substitutes the spec's placeholders with absolute paths
drawn from SESSION; the remaining knobs (BOOTSTRAP-PHASE, DEBUG-P,
…) come from the alfe CLI options.

ASSUME-NO-REST-P emits `(setq *ALFE-ASSUME-NO-REST* T)', which makes
the bridge take the no-&rest branch — the fixed-arity shadows plus
the walk-rewriting normalize — WITHOUT probing. That branch is the
one AutoCAD runs, since its `defun' has no `&rest'.

It DEFAULTS to the target (AUTOCAD-TARGET-P of BACKEND-NAME and the
dialect): when the session targets AutoCAD, alfe installs the AutoCAD
alternative instead of asking the host whether it happens to accept
`&rest'. A CAD backend imposes its
own dialect (EFFECTIVE-DIALECT), so this changes nothing for a real
AutoCAD — its probe failed anyway — and nothing for BricsCAD, which
keeps the variadic shadows. What it fixes is the case where the host
is NOT the declared target: clautolisp accepts `&rest' in every
dialect (it warns, per autolisp-spec ch.25, and runs on), so a
clautolisp engine asked for AutoCAD used to install shadows AutoCAD
could never have, and then warned five times about its own runtime.
The dialect warnings are the instrument that says which construct
needs a per-CAD alternative; honouring them here is what closes that
loop. Pass the keyword explicitly to override in either direction.

OPEN-WRITE-CCS, when a non-empty string (\"UTF-8\" / \"UTF-16LE\", from
ALFE.BACKEND.CAD-COMMON:CAD-OPEN-WRITE-CCS), emits
`(setq *ALFE-OPEN-WRITE-CCS* \"...\")': the bootstrap then rewrites the
user's OPEN calls into alfe-open*, which appends \",ccs=...\" to a plain
\"w\"/\"a\" mode (-Efile-write forwarded to the CAD's OPEN). NIL (the
default) emits nothing, so OPEN calls are never rewritten.

OPEN-WRITE-ARG, when a non-empty string (\"utf8\", AutoCAD only), emits
`(setq *ALFE-OPEN-WRITE-ARG* \"...\")': alfe-open* then passes it as the
third argument of a plain \"w\" or \"a\" OPEN when the CAD's LISPSYS is 1
or 2, and warns once per run (on the error channel) when it is 0.

Either one applies to EVERY action (alfe-efile-write-not-applied-to-l-file):
code loaded with alfe-load, and every protocol request -- the -l file read
by the deported loader, -x forms, --main, REPL input. A request's OPEN calls
are rewritten in its source TEXT (alfe-open-request-text in the bootstrap),
so the rest of the text reaches the CAD's LOAD as written.

When CLI-OPTIONS is non-NIL, the CLI-derived *AUTOLISP-…* globals
from transmit-options.issue are emitted at the *top* of the file
(*AUTOLISP-VERSION* in first position, per the issue's remote
table). They precede the protocol-related globals so the CAD-side
init code can branch on them while it's still wiring up the
protocol scaffolding. VERSION-TEXT is the alfe build version
string published as *AUTOLISP-VERSION* (e.g. \"1.0.9\"); the
run-common protocol generation (e.g. (0 0 3)) moves to
*AUTOLISP-RUNCOMMON-VERSION* to avoid collision.

Returns the path of the emitted file."
  (let* ((workdir (protocol-session-workdir session))
         (logs-dir (ensure-subdir workdir "logs"))
         (debug-file (merge-pathnames "debug.log" logs-dir))
         (outfile (merge-pathnames "output.txt" workdir))
         (errfile (merge-pathnames "errors.txt" workdir))
         (statusfile (merge-pathnames "status.txt" workdir))
         (inpfile (merge-pathnames "input.txt" workdir))
         (renderfile (merge-pathnames "render.txt" workdir))
         (lines
          (with-output-to-string (out)
            ;; ASCII-only header: the CAD-side LOAD path defaults to
            ;; the ASCII external-format on some BricsCAD / clautolisp
            ;; configurations, and any non-ASCII byte in run-common.lsp
            ;; aborts the load before alfe-debug-log can fire. The
            ;; vendored runtime+bootstrap follow the same rule.
            (format out ";;; alfe -- generated run-common.lsp~%")
            (format out ";;; This file is regenerated on every alfe invocation.~%")
            (format out ";;; Do not edit by hand.~%~%")
            ;; --- Injected globals (hyphen + underscore variants) ---
            (flet ((emit-var (hyphen underscore value-form)
                     (format out "(setq ~A ~A)~%" hyphen value-form)
                     (format out "(setq ~A ~A)~%" underscore value-form)))
              ;; --- CLI-derived globals (transmit-options.issue) ---
              ;; Emitted *first* so the CAD-side init code sees the
              ;; alfe-invocation metadata before any protocol wiring.
              ;; *AUTOLISP-VERSION* is the first entry per the issue's
              ;; remote table.
              (when cli-options
                (emit-cli-transmit-bindings out cli-options
                                            (or version-text "0.0.0")
                                            #'emit-var
                                            :backend-name backend-name))
              ;; -Efile-write forwarded to the CAD's own OPEN (only when
              ;; the CAD honours it: see CAD-FILE-ENCODING-PLAN). Absent,
              ;; the bootstrap never rewrites OPEN.
              (when (and (stringp open-write-ccs) (plusp (length open-write-ccs)))
                (format out "(setq *ALFE-OPEN-WRITE-CCS* ~S)~%" open-write-ccs))
              (when (and (stringp open-write-arg) (plusp (length open-write-arg)))
                (format out "(setq *ALFE-OPEN-WRITE-ARG* ~S)~%" open-write-arg))
              (flet ((emit-path (hyphen underscore path)
                       (emit-var hyphen underscore
                                 (format nil "~S" (stringify-path path)))))
                (emit-path "*AUTOLISP-OUTFILE*"                "*AUTOLISP_OUTFILE*"                outfile)
                (emit-path "*AUTOLISP-ERRFILE*"                "*AUTOLISP_ERRFILE*"                errfile)
                (emit-path "*AUTOLISP-STATUSFILE*"             "*AUTOLISP_STATUSFILE*"             statusfile)
                (emit-path "*AUTOLISP-INPFILE*"                "*AUTOLISP_INPFILE*"                inpfile)
                (emit-path "*AUTOLISP-LOGDIR*"                 "*AUTOLISP_LOGDIR*"                 logs-dir)
                (emit-path "*AUTOLISP-RENDERFILE*"             "*AUTOLISP_RENDERFILE*"             renderfile)
                (emit-path "*AUTOLISP-PROTOCOL-DIR*"           "*AUTOLISP_PROTOCOL_DIR*"
                           (protocol-session-protocol-dir session))
                (emit-path "*AUTOLISP-PROTOCOL-STATUSFILE*"    "*AUTOLISP_PROTOCOL_STATUSFILE*"
                           (protocol-session-status-path session))
                (emit-path "*AUTOLISP-PROTOCOL-STDINFILE*"     "*AUTOLISP_PROTOCOL_STDINFILE*"
                           (protocol-session-stdin-path session))
                (emit-path "*AUTOLISP-PROTOCOL-STDOUTFILE*"    "*AUTOLISP_PROTOCOL_STDOUTFILE*"
                           (protocol-session-stdout-path session))
                (emit-path "*AUTOLISP-PROTOCOL-STDERRFILE*"    "*AUTOLISP_PROTOCOL_STDERRFILE*"
                           (protocol-session-stderr-path session))
                (emit-path "*AUTOLISP-PROTOCOL-CONTROLFILE*"   "*AUTOLISP_PROTOCOL_CONTROLFILE*"
                           (protocol-session-control-path session))
                (emit-path "*AUTOLISP-PROTOCOL-HEARTBEATFILE*" "*AUTOLISP_PROTOCOL_HEARTBEATFILE*"
                           (protocol-session-heartbeat-path session))
                (emit-path "*AUTOLISP-PROTOCOL-READFILE*"      "*AUTOLISP_PROTOCOL_READFILE*"
                           (protocol-session-read-buffer-path session))
                (emit-path "*AUTOLISP-PROTOCOL-INFOFILE*"      "*AUTOLISP_PROTOCOL_INFOFILE*"
                           (protocol-session-runtime-info-path session))
                (emit-path "*AUTOLISP-PROTOCOL-FLAGSFILE*"     "*AUTOLISP_PROTOCOL_FLAGSFILE*"
                           (protocol-session-runtime-flags-path session))
                (emit-path "*AUTOLISP-PROTOCOL-RUNTIMEFILE*"   "*AUTOLISP_PROTOCOL_RUNTIMEFILE*"
                           (protocol-session-runtime-lsp-staged session))
                (emit-path "*AUTOLISP-DEBUGFILE*"              "*AUTOLISP_DEBUGFILE*"            debug-file))
              (emit-var "*AUTOLISP-USE-REMOTE-PROTOCOL*"
                        "*AUTOLISP_USE_REMOTE_PROTOCOL*"
                        (if use-remote-protocol-p "1" "0"))
              (emit-var "*AUTOLISP-LOGNAME*"
                        "*AUTOLISP_LOGNAME*"
                        (format nil "~S" log-name))
              (emit-var "*AUTOLISP-QUIT-ON-FINISH*"
                        "*AUTOLISP_QUIT_ON_FINISH*"
                        (bool->autolisp quit-on-finish-p))
              ;; A CAD alfe launched with no script to quit it (macOS
              ;; AppleScript automation) quits itself once the session ends,
              ;; without saving (alfe-cad-lifecycle-rules, rules 1-2).
              (emit-var "*AUTOLISP-QUIT-AFTER-SESSION*"
                        "*AUTOLISP_QUIT_AFTER_SESSION*"
                        (bool->autolisp quit-after-session-p))
              (emit-var "*AUTOLISP-BOOTSTRAP-PHASE*"
                        "*AUTOLISP_BOOTSTRAP_PHASE*"
                        (format nil "~S" (string-downcase
                                          (symbol-name bootstrap-phase))))
              (emit-var "*AUTOLISP-INVOCATION-DIR*"
                        "*AUTOLISP_INVOCATION_DIR*"
                        (format nil "~S" (namestring invocation-dir)))
              (emit-var "*AUTOLISP-DEBUG*"
                        "*AUTOLISP_DEBUG*"
                        (bool->autolisp debug-p))
              ;; The run-common.lsp protocol generation (a list like
              ;; (0 0 3)) used to be emitted as *AUTOLISP-VERSION*.
              ;; Renamed here to avoid colliding with the CLI-derived
              ;; *AUTOLISP-VERSION* (the alfe build version, a string)
              ;; published above when CLI-OPTIONS is supplied.
              (emit-var "*AUTOLISP-RUNCOMMON-VERSION*"
                        "*AUTOLISP_RUNCOMMON_VERSION*"
                        (format nil "'(~D ~D ~D)"
                                (first version)
                                (second version)
                                (third version))))
            ;; --- CAD-side debug logging helper -----------------------
            ;; A tiny self-contained logger that writes one line per
            ;; bootstrap milestone into *AUTOLISP_DEBUGFILE*. Defined
            ;; here BEFORE the bootstrap helpers (which define their
            ;; own autolisp-log-* helpers writing to other channels)
            ;; so we have visibility even if the bootstrap load itself
            ;; explodes.
            ;;
            ;; The logger no-ops when *AUTOLISP_DEBUG* is nil so a
            ;; non-debug run leaves no trace. Each write opens + closes
            ;; the file so a crash mid-bootstrap still leaves a
            ;; diagnosable tail on disk.
            (format out "~%~
;;; --- CAD-side debug logger (gated on *AUTOLISP_DEBUG*) ---~%~
(defun alfe-debug-log (alfe--msg / alfe--f alfe--path)~%~
  (if *AUTOLISP_DEBUG*~%~
    (progn~%~
      (setq alfe--path *AUTOLISP_DEBUGFILE*)~%~
      (if (and alfe--path (/= alfe--path \"\"))~%~
        (progn~%~
          (setq alfe--f (open alfe--path \"a\"))~%~
          (if alfe--f (progn (write-line (strcat \"[CAD] \" alfe--msg) alfe--f) (close alfe--f))))))))~%~
~%~
;;; --- caught-error message, never NIL (alfe-cad-nil-catch-all-message) ---~%~
;; AutoCAD answers NIL from vl-catch-all-error-message for some caught~%~
;; errors (BricsCAD \"\"). The bootstrap defines this same function; it is~%~
;; emitted here as well because the bootstrap-load diagnostic below runs~%~
;; before -- or without -- the bootstrap.~%~
(defun alfe-catch-all-message (alfe--e / alfe--m)~%~
  (setq alfe--m (vl-catch-all-error-message alfe--e))~%~
  (if (and (= (type alfe--m) 'STR) (/= alfe--m \"\"))~%~
    alfe--m~%~
    \"the engine supplied no message\"))~%~
(alfe-debug-log \"run-common.lsp evaluated; about to bootstrap runtime\")~%")
            ;; Native callbacks can run after LOAD returns (e.g. AutoCAD MNL).
            ;; On an &rest host the protocol shadows princ / print / prin1
            ;; with variadic definitions for the whole loop; the originals are
            ;; put back before returning to the CAD host. On a no-&rest host
            ;; (AutoCAD) the primitives are never redefined -- alfe-loaded
            ;; code calls the alfe-owned autolisp-princ-to & co. instead -- so
            ;; the restore below only re-assigns their own values there.
            (format out "~%(setq *ALFE-NATIVE-OUTPUT* (list princ print prin1))~%")
            ;; alfe-detached-mode: the CAD's own output primitives, put back
            ;; while the session is detached (alfe-io-detach) and replaced by
            ;; the protocol's again on ALFE-SERVE / ALFE-RESUME.
            (format out "(setq *ALFE-IO-NATIVES* (list (cons 'princ princ) (cons 'print print) (cons 'prin1 prin1) (cons 'prompt prompt) (cons 'terpri terpri)))~%")
            ;; alfe-detached-mode, section 7: this file is loaded again, as a
            ;; SECONDARY load (*ALFE-SECONDARY-LOAD*), into every other
            ;; document once the session has detached (vl-load-all): the
            ;; runtime's functions there, no server loop, the session adopted
            ;; as detached.
            (format out "(setq *ALFE-RUN-COMMON-FILE* ~S)~%" (namestring path))
            ;; --- Plug-in text, before anything is bootstrapped ---
            ;; Hook :run-common-prelude — AutoLISP source a plug-in wants the
            ;; engine to run first (alfe.plugin; nothing when none is active).
            ;; Not on a secondary load (see *ALFE-RUN-COMMON-FILE*).
            (dolist (text (alfe.plugin:run-hook :run-common-prelude nil
                                                :variant variant))
              (format out "~%(if (not *ALFE-SECONDARY-LOAD*) (progn~%~A~%))~%" text))
            ;; --- Source the CAD-side bootstrap helpers FIRST ---
            ;; autolisp-bootstrap.lsp defines the ~67 autolisp-* helper
            ;; functions (autolisp-eval-request-form, autolisp-log-err,
            ;; autolisp-set-status, …) that the runtime's server loop
            ;; calls into. Must be loaded BEFORE the runtime so the
            ;; loop's first eval doesn't hit an undefined function.
            (when (protocol-session-bootstrap-lsp-staged session)
              (let ((bootstrap-path (stringify-path
                                     (protocol-session-bootstrap-lsp-staged
                                      session))))
                (format out
                        "~%(alfe-debug-log (strcat \"loading bootstrap: \" ~S))~%~
(setq *ALFE-BOOTSTRAP-LOAD-RESULT*~%  ~
  (vl-catch-all-apply 'load (list ~S)))~%~
(if (vl-catch-all-error-p *ALFE-BOOTSTRAP-LOAD-RESULT*)~%  ~
  (alfe-debug-log (strcat \"bootstrap LOAD failed: \"~%    ~
    (alfe-catch-all-message *ALFE-BOOTSTRAP-LOAD-RESULT*)))~%  ~
  (alfe-debug-log \"bootstrap LOAD succeeded\"))~%"
                        bootstrap-path bootstrap-path)))
            ;; --- Source the CAD-side runtime ---
            ;; When the runtime has been staged, instruct the CAD to
            ;; LOAD it so the *AUTOLISP_PROTOCOL_* helpers exist before
            ;; user code runs, then enter the server loop at top level
            ;; so BricsCAD's SCR / accoreconsole doesn't fall through
            ;; to EOF and exit. The CAD backend is responsible for
            ;; sourcing run-common.lsp itself (usually via a one-line
            ;; SCR script).
            (cond
              ((protocol-session-runtime-lsp-staged session)
               (let ((runtime-path (stringify-path
                                    (protocol-session-runtime-lsp-staged
                                     session))))
                 (format out
                         "~%(alfe-debug-log (strcat \"loading runtime: \" ~S))~%~
(setq *ALFE-RUNTIME-LOAD-RESULT*~%  ~
  (vl-catch-all-apply 'load (list ~S)))~%~
(if (vl-catch-all-error-p *ALFE-RUNTIME-LOAD-RESULT*)~%  ~
  (alfe-debug-log (strcat \"runtime LOAD failed: \"~%    ~
    (alfe-catch-all-message *ALFE-RUNTIME-LOAD-RESULT*)))~%  ~
  (alfe-debug-log \"runtime LOAD succeeded\"))~%"
                         runtime-path runtime-path))
               ;; --- Bridge bootstrap I/O channels onto the file-IPC ---
               ;; The bootstrap's print/princ/prin1 shadows call into
               ;; autolisp-emit-user-line / autolisp-emit-user-out,
               ;; which (a) write to *AUTOLISP_OUTFILE* — not the
               ;; protocol stdout slot alfe drains — and (b) no-op
               ;; whenever *AUTOLISP_CAPTURE_STDOUT* is nil. That
               ;; flag is only flipped on inside autolisp-source-
               ;; load-core-impl, never around protocol-driven evals,
               ;; so every (print …) / (princ …) issued via -x / -e
               ;; vanished silently.
               ;;
               ;; Redefine the emitters here so they write straight to
               ;; *AUTOLISP_PROTOCOL_STDOUTFILE* and ignore the
               ;; capture flag. Same trick for autolisp-log-err →
               ;; *AUTOLISP_PROTOCOL_STDERRFILE*, so eval errors land
               ;; in alfe's stderr channel.
               (format out "~%~
;;; --- alfe: bridge bootstrap I/O channels onto the file-IPC ---~%~
(defun autolisp-emit-user-line (alfe--text)~%~
  (if *ALFE-IO-DETACHED*~%~
    (alfe-native-princ (strcat alfe--text \"\\n\"))~%~
    (autolisp-write-line *AUTOLISP_PROTOCOL_STDOUTFILE* alfe--text))~%~
  alfe--text)~%~
(defun autolisp-emit-user-out (alfe--obj)~%~
  (if *ALFE-IO-DETACHED*~%~
    (alfe-native-princ (strcat (autolisp-stdout-text alfe--obj) \"\\n\"))~%~
    (autolisp-write-line *AUTOLISP_PROTOCOL_STDOUTFILE*~%~
                         (autolisp-stdout-text alfe--obj)))~%~
  alfe--obj)~%~
;; alfe-princ-prin1-spurious-newlines: princ/prin1 must NOT terminate a~%~
;; line -- only terpri / print's framing / an explicit \\n breaks it. This~%~
;; RAW emitter appends TEXT to the byte-drained protocol stdout with no~%~
;; trailing newline (autolisp-write-string-to-file is char-wise, no \\n).~%~
(defun autolisp-emit-user-str (alfe--text / alfe--f)~%~
  (if *ALFE-IO-DETACHED*~%~
    (alfe-native-princ alfe--text)~%~
    (progn~%~
      (setq alfe--f (open *AUTOLISP_PROTOCOL_STDOUTFILE* \"a\"))~%~
      (if alfe--f (progn (autolisp-write-string-to-file alfe--text alfe--f) (close alfe--f)))))~%~
  alfe--text)~%~
;; While detached (alfe-detached-mode) the funnels above write to the CAD's~%~
;; console, so code defined before detaching (an -l file's functions, whose~%~
;; output calls the normaliser rewrote) behaves natively.~%~
(defun autolisp-log-err (alfe--text)~%~
  (if *ALFE-IO-DETACHED*~%~
    (alfe-native-princ (strcat \"\\n\" alfe--text))~%~
    (autolisp-write-line *AUTOLISP_PROTOCOL_STDERRFILE* alfe--text)))~%~
(setq *AUTOLISP_CAPTURE_STDOUT* T)~%~
;;; --- alfe: publish current verbosity flags after every eval ---~%~
;; alfe-publish-runtime-flags rewrites protocol/runtime-flags.txt in~%~
;; truncate mode so the alfe-side logger can mirror runtime-side~%~
;; (setq *autolisp-debug* …) toggles between requests, independent~%~
;; of whatever the CLI flag was at startup.~%~
(defun alfe-publish-runtime-flags (/ alfe--f)~%~
  (setq alfe--f (open *AUTOLISP_PROTOCOL_FLAGSFILE* \"w\"))~%~
  (if alfe--f~%~
    (progn~%~
      (write-line (strcat \"DEBUG=\" (if *AUTOLISP-DEBUG* \"1\" \"0\")) alfe--f)~%~
      (write-line (strcat \"VERBOSE=\" (if *AUTOLISP-VERBOSE* \"1\" \"0\")) alfe--f)~%~
      (close alfe--f))))~%~
;; The text alfe-eval.lsp gets for FORM. SOURCE, the text FORM was read~%~
;; from, is used whenever a text for the NORMALISED form can be made from~%~
;; it and verified (alfe-normalized-source-text in the bootstrap): SOURCE~%~
;; itself when normalize returned FORM (EQ: nothing was rewritten), or~%~
;; SOURCE with its princ/print/prin1/load calls padded IN THE TEXT when~%~
;; normalize rebuilt FORM (AutoCAD: (princ X) -> (princ X nil)) -- each~%~
;; used only if it reads back EQUAL to the normalised form, so the CAD~%~
;; never evaluates anything but that, and every real literal keeps the~%~
;; digits it was written with (alfe-normalised-form-reals-autocad).~%~
;; Otherwise (no text, or the check fails) the normalised form is printed~%~
;; with autolisp-form-source-text, reals at the CAD's best precision.~%~
;; With -Efile-write forwarded, a form that calls OPEN gets its OPEN calls~%~
;; rewritten into alfe-open* -- in its TEXT when that text is usable~%~
;; (alfe-open-request-text, alfe-efile-write-not-applied-to-l-file).~%~
(defun alfe-request-source-text (alfe--form alfe--normalized alfe--source / alfe--text)~%~
  (cond~%~
   ((alfe-open-request-p alfe--normalized)~%~
    (alfe-open-request-text alfe--form alfe--normalized alfe--source))~%~
   ((setq alfe--text (alfe-normalized-source-text alfe--form alfe--normalized alfe--source))~%~
    alfe--text)~%~
   (T (autolisp-form-source-text alfe--normalized))))~%~
;; Wrap autolisp-eval-request-form so the publish fires after every~%~
;; protocol-driven evaluation. For non-LOAD forms, we no longer call~%~
;; `(eval form)' inline — BricsCAD V26 mis-dispatches embedded~%~
;; `(lambda …)' inside the eval'd form when eval is called from a~%~
;; defun (mapcar treats the lambda as a literal cons and signals~%~
;; `bad argument type <1>; expected <CONS> at [car]'). Instead we~%~
;; stringify the form, write it to a temp .lsp file and call the~%~
;; native `load' (BricsCAD's, not the runtime's source-load helper).~%~
;; That routes the form through the host's normal reader-compiler~%~
;; pipeline — the same one the raw command-line REPL goes through —~%~
;; so embedded lambdas get their read-time compilation hints.~%~
;;~%~
;; See issues/closed/bricscad-rest-mapcar-lambda-bug.issue for the~%~
;; full diagnosis. Performance: per-request file write + load adds~%~
;; a few ms on SSDs, well below the human perception threshold for~%~
;; a typed-form REPL turn.~%~
;;~%~
;; WHAT is written to alfe-eval.lsp: the form's own SOURCE TEXT whenever~%~
;; the caller has it (the -l read loop, the protocol request, -x) -- with~%~
;; the normaliser's padding, if any, applied to that text -- so the CAD~%~
;; reads the digits the user wrote. Printing the form back instead~%~
;; rendered every real with PRINC, which keeps 6 significant digits on~%~
;; AutoCAD and 14 on BricsCAD: (setq a 1.5707963267948966) reached AutoCAD~%~
;; as (setq a 1.5708). When the form must be printed (no text, or the~%~
;; padded text does not read back as the normalised form) it goes through~%~
;; autolisp-form-source-text, which prints reals as precisely as the CAD's~%~
;; rtos allows. See alfe-cad-transport-rounds-reals and~%~
;; alfe-normalised-form-reals-autocad.~%~
(defun autolisp-eval-request-form (alfe--form)~%~
  (autolisp-eval-request-source alfe--form nil))~%~
(defun autolisp-eval-request-source (alfe--form alfe--source / alfe--r alfe--err alfe--path alfe--text alfe--f alfe--normalized)~%~
  (setq alfe--normalized (autolisp-normalize-princ-call alfe--form))~%~
  (cond~%~
    ((autolisp-load-form-p alfe--normalized)~%~
      (setq alfe--r (autolisp-eval-load-form alfe--normalized)))~%~
    (T~%~
      (setq alfe--path (strcat *AUTOLISP_PROTOCOL_DIR* \"alfe-eval.lsp\"))~%~
      (setq alfe--text (alfe-request-source-text alfe--form alfe--normalized alfe--source))~%~
      (setq alfe--f (open alfe--path \"w\"))~%~
      (if alfe--f~%~
        (progn~%~
          ;; Wrap in a setq so we can recover the form's value after~%~
          ;; load returns. *AUTOLISP-EVAL-RESULT* is reset before~%~
          ;; load so a failed/aborted load yields nil rather than a~%~
          ;; stale previous turn's value.~%~
          (write-line~%~
            (strcat \"(setq *AUTOLISP-EVAL-RESULT* \" alfe--text \")\") alfe--f)~%~
          (close alfe--f)~%~
          (setq *AUTOLISP-EVAL-RESULT* nil)~%~
          ;; The load's outcome must NOT be discarded. This override~%~
          ;; runs INSIDE the protocol server loop's own guard, and~%~
          ;; that loop reports `DONE N FAIL' + an `ERROR protocol~%~
          ;; request N: ...' line only for an error it sees itself.~%~
          ;; Catching here and returning made every signalling -x~%~
          ;; form report DONE N OK, exit 0, with no diagnostic~%~
          ;; anywhere and the form's output missing -- a false~%~
          ;; SUCCESS. See the issue file~%~
          ;; alfe-eval-x-output-lost-on-cad. The guard stays, so~%~
          ;; the runtime flags are still published for a failing~%~
          ;; turn, and the error is re-signalled afterwards.~%~
          ;; Re-signalling by MESSAGE keeps~%~
          ;; the loop's quit test working: it recognises a quit with~%~
          ;; autolisp-quit-signal-p on the message text. The message~%~
          ;; goes through alfe-catch-all-message: AutoCAD answers NIL~%~
          ;; for some errors, and a NIL alfe--err reported the failed~%~
          ;; request as DONE OK (alfe-cad-nil-catch-all-message).~%~
          (setq alfe--err (vl-catch-all-apply 'load (list alfe--path)))~%~
          (if (vl-catch-all-error-p alfe--err)~%~
            (setq alfe--err (alfe-catch-all-message alfe--err))~%~
            (progn~%~
              (setq alfe--err nil)~%~
              (setq alfe--r *AUTOLISP-EVAL-RESULT*))))~%~
        (setq alfe--r nil))))~%~
  (alfe-publish-runtime-flags)~%~
  ;; autolisp-raise, never `error': `error' is a BricsCAD / clautolisp~%~
  ;; extension and AutoCAD has none, so re-signalling with it there~%~
  ;; raised \"no function definition: ERROR\" INSTEAD of the real~%~
  ;; failure -- and that error, signalled while resolving the symbol,~%~
  ;; escapes vl-catch-all-apply. The bootstrap's autolisp-raise carries~%~
  ;; the message in the error context and aborts portably. See~%~
  ;; alfe-autocad-error-primitive-masks-load-failure.~%~
  (if alfe--err (autolisp-raise alfe--err) alfe--r))~%~
;;; --- alfe: explicit control sentinels via protocol/stdout.txt ---~%~
;; The polling mirror above (runtime-flags.txt) re-publishes after~%~
;; every eval and works for the (setq *autolisp-debug* …) case, but~%~
;; in BricsCAD batch -B mode it can race the alfe-side wait-done~%~
;; drain (the runtime publishes the file only AFTER the DONE status,~%~
;; on some configurations alfe sees DONE first and drains an empty~%~
;; flag file). The explicit form below sidesteps the race: the user~%~
;; calls (alfe-set-debugging T-or-NIL); we set the CAD-side global~%~
;; AND fire a sentinel line through *AUTOLISP_PROTOCOL_STDOUTFILE*~%~
;; that alfe parses inline, swallowing the line (it never reaches~%~
;; the terminal) and applying the control immediately.~%~
;;~%~
;; The sentinel format is `[ALFE-CONTROL] KEY=VALUE'. Currently~%~
;; supported keys: DEBUG (1|0). New keys can be added without~%~
;; touching alfe by piping further lines through the same channel.~%~
(defun alfe-set-debugging (alfe--on / )~%~
  (setq *AUTOLISP-DEBUG* alfe--on)~%~
  (setq *AUTOLISP_DEBUG* alfe--on)~%~
  (autolisp-write-line *AUTOLISP_PROTOCOL_STDOUTFILE*~%~
                       (strcat \"[ALFE-CONTROL] DEBUG=\" (if alfe--on \"1\" \"0\")))~%~
  alfe--on)~%~
(defun alfe-set-verbose (alfe--on / )~%~
  (setq *AUTOLISP-VERBOSE* alfe--on)~%~
  (setq *AUTOLISP_VERBOSE* alfe--on)~%~
  (autolisp-write-line *AUTOLISP_PROTOCOL_STDOUTFILE*~%~
                       (strcat \"[ALFE-CONTROL] VERBOSE=\" (if alfe--on \"1\" \"0\")))~%~
  alfe--on)~%~
;;; --- alfe: variadic shadows when the host supports `&rest' ---~%~
;; The bootstrap leaves princ/print/prin1/prompt alone and has a~%~
;; walk-rewriting `autolisp-normalize-princ-call' that rewrites their~%~
;; calls onto alfe-owned fixed-arity output functions before eval.~%~
;; The walk was made cons-identity-preserving in alfe 1.1.10~%~
;; (see issues/closed/bricscad-rest-mapcar-lambda-bug.issue), but~%~
;; even the cheap pre-walk costs cycles per request.~%~
;;~%~
;; When the host's `defun' supports `&rest' (BricsCAD V26 confirmed~%~
;; by Bricsys; AutoCAD versions vary), we can do better: install~%~
;; VARIADIC shadows that natively accept 0, 1, or 2 args, and make~%~
;; normalize a hard no-op. The user's form goes through eval with~%~
;; the reader's cons cells fully intact, no walk required.~%~
;;~%~
;; The probe defines a throwaway function and calls it; we install~%~
;; the variadic shadows only if both the defun AND the call succeed~%~
;; (some hosts accept `&rest' at defun-time but mishandle the bound~%~
;; rest-arg, which the call-time check catches).~%~
(defun alfe-host-supports-rest-p (/ alfe--probe alfe--call-result)~%~
  (setq alfe--probe~%~
    (vl-catch-all-apply~%~
      'eval~%~
      (list '(defun __alfe-amp-rest-probe (&rest alfe--x) alfe--x))))~%~
  (if (vl-catch-all-error-p alfe--probe)~%~
    nil~%~
    (progn~%~
      (setq alfe--call-result~%~
        (vl-catch-all-apply '__alfe-amp-rest-probe (list 1 2 3)))~%~
      (and (not (vl-catch-all-error-p alfe--call-result))~%~
           (listp alfe--call-result)~%~
           (= 3 (length alfe--call-result))))))~%~
;; *ALFE-ASSUME-NO-REST* forces the no-&rest branch on a host that~%~
;; does support it. The fallback shadows are the ones AutoCAD runs,~%~
;; and a host that has &rest can otherwise never exercise them --~%~
;; which is how they kept the spurious-newline framing for a whole~%~
;; release after the &rest branch was fixed. alfe emits NIL here~%~
;; unless asked for the other value, so a production run always~%~
;; probes.~%~
(setq *ALFE-ASSUME-NO-REST* ~:[nil~;T~])~%~
(if (and (not *ALFE-ASSUME-NO-REST*) (alfe-host-supports-rest-p))~%~
  (progn~%~
    (alfe-debug-log~%~
      \"host supports &rest; installing variadic shadows + no-op normalize\")~%~
    ;; (princ)             -> newline (alias for autolisp-princ-newline).~%~
    ;; (princ obj)         -> write obj to protocol stdout, return obj.~%~
    ;; (princ obj filedes) -> write obj to the open file FILEDES (a~%~
    ;;                        descriptor from (open ...)) and return~%~
    ;;                        obj. Output destined for a user-opened~%~
    ;;                        file must NOT leak onto protocol/stdout.txt.~%~
    ;;                        See issues/closed/alfe-bricscad-open.issue.~%~
    ;;                        autolisp-write-string-to-file lives in the~%~
    ;;                        bootstrap, loaded before this bridge.~%~
    (defun princ (&rest alfe--args)~%~
      (cond~%~
        ((null alfe--args)~%~
          (autolisp-princ-newline))~%~
        ((cadr alfe--args)~%~
          (autolisp-write-string-to-file (autolisp-str (car alfe--args)) (cadr alfe--args))~%~
          (car alfe--args))~%~
        (T~%~
          (autolisp-emit-user-str (autolisp-str (car alfe--args)))~%~
          (car alfe--args))))~%~
    ;; (print obj) writes a leading newline before obj; (print obj~%~
    ;; filedes) writes the documented leading-newline + trailing-space~%~
    ;; framing to the file. (print) with no args degrades to a bare~%~
    ;; newline.~%~
    (defun print (&rest alfe--args)~%~
      (cond~%~
        ((null alfe--args)~%~
          (autolisp-princ-newline))~%~
        ((cadr alfe--args)~%~
          (autolisp-write-string-to-file~%~
            (strcat \"\\n\" (autolisp-stdout-text (car alfe--args)) \" \") (cadr alfe--args))~%~
          (car alfe--args))~%~
        (T~%~
          (autolisp-emit-user-str~%~
            (strcat \"\\n\" (autolisp-stdout-text (car alfe--args)) \" \"))~%~
          (car alfe--args))))~%~
    (defun prin1 (&rest alfe--args)~%~
      (cond~%~
        ((null alfe--args)~%~
          (autolisp-emit-user-str (autolisp-stdout-text nil)))~%~
        ((cadr alfe--args)~%~
          (autolisp-write-string-to-file (autolisp-stdout-text (car alfe--args)) (cadr alfe--args))~%~
          (car alfe--args))~%~
        (T~%~
          (autolisp-emit-user-str (autolisp-stdout-text (car alfe--args)))~%~
          (car alfe--args))))~%~
    (defun prompt (&rest alfe--args)~%~
      (cond~%~
        ((null alfe--args) nil)~%~
        (T~%~
          (if (car alfe--args)~%~
            (progn~%~
              (autolisp-emit-user-line (autolisp-str (car alfe--args)))~%~
              (car alfe--args))~%~
            (car alfe--args)))))~%~
    ;; With princ/prin1 no longer forcing a newline, a direct (terpri) must~%~
    ;; route the line break to the protocol stdout (native terpri writes to~%~
    ;; the CAD console, which alfe never drains) -- otherwise consecutive~%~
    ;; output runs together. autolisp-princ-newline emits an empty line via~%~
    ;; emit-user-line. (Without &rest, the normaliser rewrites (terpri)~%~
    ;; onto autolisp-princ-newline instead, and terpri is left alone.)~%~
    (defun terpri () (autolisp-princ-newline))~%~
    ;; With variadic shadows in place, every documented (princ)~%~
    ;; arity is honoured natively — no source-form rewrite is~%~
    ;; needed. Replace normalize with the identity function so~%~
    ;; the user's form goes through eval with its original~%~
    ;; reader-built cons cells intact (which BricsCAD's mapcar~%~
    ;; relies on to recognise embedded lambdas as functions).~%~
    (defun autolisp-normalize-princ-call (alfe--form) alfe--form))~%~
  (progn~%~
    (alfe-debug-log~%~
      \"host lacks &rest; primitives left alone, normalize rewrites onto alfe-owned output functions\")~%~
    ;; alfe-autocad-fixed-arity-output-shadows. AutoCAD's defun has no~%~
    ;; &rest nor &optional, so a shadow of princ / print / prin1 could only~%~
    ;; be FIXED-arity -- and every caller alfe does not rewrite (a VLX or~%~
    ;; FAS, a file loaded with the native LOAD, a reactor) then failed with~%~
    ;; \"too few arguments\". So the primitives are NOT redefined here: the~%~
    ;; normaliser rewrites the calls of the code alfe evaluates onto the~%~
    ;; alfe-owned autolisp-princ-to / -print-to / -prin1-to (OBJ FILE),~%~
    ;; autolisp-emit-prompt and autolisp-princ-newline, and other code~%~
    ;; keeps the CAD's own primitives (its output reaches the CAD's command~%~
    ;; line and log -- --cad-log -- instead of alfe's stream).~%~
    ;;~%~
    ;; Their OUTPUT framing must match the variadic branch above, and the~%~
    ;; bootstrap's own bodies route through autolisp-emit-user-line /~%~
    ;; -user-out, which TERMINATE the line: that made (princ \"a\")~%~
    ;; (princ \"b\") come out as \"a<nl>b<nl>\" instead of \"ab\", and~%~
    ;; (print x) end with a newline instead of the documented trailing~%~
    ;; space (alfe-autocad-shadow-path-spurious-newlines). Re-point the~%~
    ;; three at the RAW emitter so both hosts produce identical bytes.~%~
    (defun autolisp-princ-to (alfe--obj alfe--file)~%~
      (if alfe--file~%~
        (progn (autolisp-write-string-to-file (autolisp-str alfe--obj) alfe--file) alfe--obj)~%~
        (progn (autolisp-emit-user-str (autolisp-str alfe--obj)) alfe--obj)))~%~
    (defun autolisp-print-to (alfe--obj alfe--file)~%~
      (if alfe--file~%~
        (progn~%~
          (autolisp-write-string-to-file~%~
            (strcat \"\\n\" (autolisp-stdout-text alfe--obj) \" \") alfe--file)~%~
          alfe--obj)~%~
        (progn~%~
          (autolisp-emit-user-str~%~
            (strcat \"\\n\" (autolisp-stdout-text alfe--obj) \" \"))~%~
          alfe--obj)))~%~
    (defun autolisp-prin1-to (alfe--obj alfe--file)~%~
      (if alfe--file~%~
        (progn (autolisp-write-string-to-file (autolisp-stdout-text alfe--obj) alfe--file) alfe--obj)~%~
        (progn (autolisp-emit-user-str (autolisp-stdout-text alfe--obj)) alfe--obj)))))~%~
;; Publish once at startup so alfe sees the initial values even~%~
;; before the first request lands.~%~
(alfe-publish-runtime-flags)~%~
(alfe-debug-log \"I/O bridged onto protocol/stdout.txt and protocol/stderr.txt\")~%"
                       assume-no-rest-p)
               ;; Drive the server loop. The runtime defines the
               ;; function but does not call it at top level; the
               ;; legacy bash wrapper emitted an autolisp-main-entry
               ;; tail that we replicate here in a leaner form.
               ;; vl-catch-all-apply contains any bootstrap error so a
               ;; misconfigured runtime publishes a FAILED status
               ;; rather than crashing BricsCAD silently. We also
               ;; surface the caught error to *AUTOLISP_DEBUGFILE* —
               ;; that's the single most-useful diagnostic when the
               ;; runtime references undefined helpers.
               ;; An error that escapes the server loop must not leave a
               ;; silent dead engine: report it on BOTH channels alfe polls
               ;; -- a FAILED status (terminal, recognised by the alfe-side
               ;; poller) and a stderr line -- so alfe reports the error and
               ;; aborts cleanly instead of hanging until READY-timeout. Both
               ;; writes are themselves guarded so a broken runtime can't
               ;; re-throw here.
               ;; Hook :run-common-epilogue — plug-in AutoLISP source, run with
               ;; the runtime loaded and its I/O bridged, just before the
               ;; server loop takes over the session.
               (dolist (text (alfe.plugin:run-hook :run-common-epilogue nil
                                                   :variant variant))
                 (format out "~%(if (not *ALFE-SECONDARY-LOAD*) (progn~%~A~%))~%" text))
               ;; A secondary load (another document, the session detached)
               ;; adopts the detached session instead of running the loop.
               (format out "~%(if *ALFE-SECONDARY-LOAD*~%  (alfe-adopt-detached)~%  (progn~%")
               (format out
                       "~%(alfe-debug-log \"entering autolisp-protocol-server-loop\")~%~
(setq *AUTOLISP-PROTOCOL-LOOP-RESULT*~%  ~
  (vl-catch-all-apply 'autolisp-protocol-server-loop nil))~%~
(if (vl-catch-all-error-p *AUTOLISP-PROTOCOL-LOOP-RESULT*)~%  ~
  (progn~%    ~
    (setq *ALFE-LOOP-ERRMSG*~%      ~
      (alfe-catch-all-message *AUTOLISP-PROTOCOL-LOOP-RESULT*))~%    ~
    (alfe-debug-log (strcat \"server-loop CAUGHT error: \" *ALFE-LOOP-ERRMSG*))~%    ~
    (vl-catch-all-apply 'autolisp-protocol-write-stderr~%      ~
      (list (strcat \"ERROR server-loop aborted: \" *ALFE-LOOP-ERRMSG*)))~%    ~
    (vl-catch-all-apply 'autolisp-protocol-set-status~%      ~
      (list (strcat \"FAILED \" *ALFE-LOOP-ERRMSG*))))~%  ~
  (alfe-debug-log \"server-loop returned normally\"))~%~
(setq princ (car *ALFE-NATIVE-OUTPUT*)~%  ~
      print (cadr *ALFE-NATIVE-OUTPUT*)~%  ~
      prin1 (caddr *ALFE-NATIVE-OUTPUT*))~%~
(princ)~%~
(if (and *AUTOLISP_QUIT_AFTER_SESSION* (not *ALFE-DETACHED*)) (autolisp-host-quit))~%")
               (format out "))~%"))
              (t
               (format out
                       "~%(alfe-debug-log \"WARNING: runtime LSP was not staged; no server loop will run\")~%"))))))
    (with-open-file (out path :direction :output
                              :if-exists :supersede
                              :if-does-not-exist :create
                              :external-format :utf-8)
      (write-string lines out))
    path))

;;; --- runtime LSP staging -------------------------------------------

(defun stage-runtime-lsp (session)
  "Copy the upstream autolisp-remote-io.lsp file (whose source path
SESSION's RUNTIME-LSP-SOURCE slot holds) into WORKDIR/runtime/ so
the CAD can LOAD it. Returns the staged absolute pathname, or NIL
when no source was provided (the caller is expected to wire one
up in Phase 3).

The staging is a verbatim file copy: the issue is emphatic that the
runtime is reused as-is, never patched."
  (let ((source (protocol-session-runtime-lsp-source session)))
    (when source
      (let* ((runtime-dir (ensure-subdir (protocol-session-workdir session)
                                         "runtime"))
             (target (merge-pathnames "autolisp-remote-io.lsp" runtime-dir)))
        (uiop:copy-file source target)
        (setf (protocol-session-runtime-lsp-staged session) target)
        target))))

(defun stage-bootstrap-lsp (session)
  "Copy the upstream autolisp-bootstrap.lsp file (whose source path
SESSION's BOOTSTRAP-LSP-SOURCE slot holds) into WORKDIR/runtime/ so
the CAD can LOAD it before the runtime. Returns the staged absolute
pathname, or NIL when no source was provided.

Like STAGE-RUNTIME-LSP, the staging is a verbatim file copy: both
.lsp files live in source/runtime/ next to this code and are reused
exactly as-checked-in."
  (let ((source (protocol-session-bootstrap-lsp-source session)))
    (when source
      (let* ((runtime-dir (ensure-subdir (protocol-session-workdir session)
                                         "runtime"))
             (target (merge-pathnames "autolisp-bootstrap.lsp" runtime-dir)))
        (uiop:copy-file source target)
        (setf (protocol-session-bootstrap-lsp-staged session) target)
        target))))


(defun prepare-cad-shutdown (session &key (timeout 5))
  "Require restoration acknowledgement before closing a live CAD transport."
  (when (string= (or (read-current-status session) "") "STOPPED")
    ;; The runtime's legacy stop path also restores before publishing STOPPED.
    (return-from prepare-cad-shutdown t))
  (when (uiop:string-prefix-p +status-detached-prefix+
                              (or (read-current-status session) ""))
    ;; A session left detached (alfe-detached-mode) restored itself when it
    ;; detached; no loop is there to acknowledge PREPARE-SHUTDOWN.
    (return-from prepare-cad-shutdown t))
  (send-control session :prepare-shutdown)
  (unless (wait-for-status session "RESTORED" :timeout timeout)
    (error 'backend-protocol-error :backend :file-protocol :phase :shutdown
           :code :restore-not-acknowledged
           :message "CAD did not acknowledge session restoration before shutdown."))
  t)
