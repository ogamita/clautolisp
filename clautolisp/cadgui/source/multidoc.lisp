;;;; cadgui multi-document workspace -- SLICE 1 of the cooperative-scheduler
;;;; integration (cadgui-2 "Threading architecture" / the scheduler remainder).
;;;;
;;;; The runtime already has a single-runner cooperative scheduler
;;;; (autolisp-runtime/source/scheduler.lisp) and cador already parks interactive
;;;; reads through it (prompt-api.lisp %cador-maybe-park-read): when a document's
;;;; evaluation runs on its own context thread and reaches a getpoint/entsel/ssget
;;;; with no input ready, it yields to the DRIVER, which performs the blocking
;;;; read on its own thread and resumes the context. At most one document context
;;;; evaluates at a time (the single-runner invariant); the others hold suspended
;;;; (parked) evaluations.
;;;;
;;;; This module is the cadgui side of that: a WORKSPACE of open documents, each
;;;; with its own cador host and a PER-DOCUMENT INPUT CHANNEL. The GUI (the Qt
;;;; main thread, later) fills a document's channel when the user clicks on its
;;;; canvas; the scheduler driver drains it to answer that document's parked read.
;;;; So two documents' getpoint-driven commands INTERLEAVE correctly, each
;;;; reading only its own input, with no cross-document bleed.
;;;;
;;;; Slice 1 is the CL foundation + headless driver, tested deterministically
;;;; (points supplied by the test instead of by canvas clicks). OUT of slice 1:
;;;; the Qt multi-window shell (a driver thread + per-document canvas, the active
;;;; document routing clicks to its channel), one shared cador host with N
;;;; drawings (slice 1 gives each document its own host), and document
;;;; switching/close UI.

(in-package #:clautolisp.cadgui)

(defstruct (cadgui-doc (:constructor %make-cadgui-doc))
  "An open document in a CADGUI-WORKSPACE, on the workspace's SHARED cador host
(one host, N drawings -- the cador-correct multi-document model). KEY is the
caller's label; CADOR-KEY is the cador document key (a string) on the shared
host; DRAWING is this document's own drawing (so it can be rendered without
being current); STREAM is this document's cador input stream (its channel), made
current with the document; CONTEXT is its scheduled-context; INPUT its channel."
  (key nil)
  (cador-key nil)
  (host nil)                             ; the workspace's SHARED cador host
  (drawing nil)
  (stream nil)
  (context nil)                          ; a runtime scheduled-context
  (input nil))                           ; a park-mailbox of input LINES

(defstruct (cadgui-workspace (:constructor %make-cadgui-workspace))
  "A multi-document cadgui workspace: the SHARED cador HOST (one host carrying all
the open drawings), the runtime SESSION that carries the single-runner
cooperative SCHEDULER, and the open DOCS. At most one document evaluates at a
time; the rest hold parked evaluations.

AWAITING / QUEUED are the MULTIPLEXING driver's state (used by
CADGUI-WORKSPACE-DRIVE-STEP): AWAITING maps a scheduled-context to T while it is
parked for input; QUEUED maps it to a FIFO of input lines that arrived before it
parked. They let the driver resume WHICHEVER document just got input, even if
another parked first (out-of-order input), through one wait point.

EVENTS / ENTITY-COUNTS are the STRUCTURED-INTERACTION protocol's state
(cadgui-action-layer slice C): as the driver processes each step it records a
structured event -- (:request ..), (:answer ..), (:entity-created ..), (:done ..)
-- onto EVENTS (newest first; CADGUI-WORKSPACE-EVENTS returns them in order), the
event stream an AI / test driver reads to follow what each command did without
screen-scraping. ENTITY-COUNTS maps a scheduled-context to the drawable-entity
count last observed for its document, so the driver can emit an :entity-created
event by diffing at a safe point (just after a park/done, when no context runs)."
  (host nil)
  (session nil)
  (scheduler nil)
  (docs '())
  (awaiting (make-hash-table :test 'eq))
  (queued (make-hash-table :test 'eq))
  (event-log '())
  (entity-counts (make-hash-table :test 'eq)))

(defun cadgui-make-workspace ()
  "A fresh workspace: ONE shared cador host whose first document is the SEEDED
startup document (the standard skeleton a DWG round trip needs; only nihil
starts empty), a session carrying the cooperative scheduler, and the activation
hook that switches the host's current document in lock-step with the scheduler."
  (let ((session (clautolisp.autolisp-runtime:make-runtime-session))
        (sched (clautolisp.autolisp-runtime:make-document-scheduler))
        (host (clautolisp.cador:make-cador)))    ; master's cador seeds a startup drawing by default
    (setf (clautolisp.autolisp-runtime:session-scheduler session) sched)
    (clautolisp.autolisp-runtime:set-runtime-session-host session host)   ; the one HAL host
    (let ((ws (%make-cadgui-workspace :host host :session session :scheduler sched))
          ;; The hook installed before this workspace -- nihil's load-time
          ;; default, or an earlier workspace's hook. *document-activation-hook*
          ;; is ONE shared global seam; chain to it so a document this workspace
          ;; does not own still gets its proper activation (see below).
          (previous-hook clautolisp.autolisp-runtime:*document-activation-hook*))
      ;; Documents share ONE cador host with N drawings. On every scheduler
      ;; activation (set-runtime-session-current-document fires this hook), make
      ;; that document's drawing current AND point the host's prompt-stream at
      ;; that document's input channel -- so typed (command)/entmake and
      ;; getpoint/entsel act on the right document despite the shared host.
      (setf clautolisp.autolisp-runtime:*document-activation-hook*
            (lambda (s doc) (%cadgui-activate-document ws s doc previous-hook)))
      ws)))

(defun %cadgui-activate-document (workspace session namespace previous-hook)
  "Document-activation hook: on the workspace's shared host, make current the
cador document NAMESPACE names, and point the host's prompt-stream at that
document's input channel. For a namespace this workspace does NOT own, defer to
PREVIOUS-HOOK -- the hook installed before this workspace -- rather than
no-op: *document-activation-hook* is a single shared global, so a plain no-op
would swallow the default activation of a non-cadgui session (or another
workspace) whose switch reaches this stale global hook. Chaining both keeps a
stale hook from misactivating this workspace's host AND preserves every other
owner's activation (regression: a cador multidocument session that runs after a
cadgui workspace in the same image, builtins-core-suite-pre-existing-failures)."
  (let* ((cador-key (clautolisp.autolisp-runtime:document-namespace-host-document-key namespace))
         (doc (and cador-key (find cador-key (cadgui-workspace-docs workspace)
                                   :key #'cadgui-doc-cador-key :test #'equal))))
    (if doc
        (let ((host (cadgui-workspace-host workspace)))
          (clautolisp.autolisp-host:host-activate-document host (cadgui-doc-cador-key doc))
          (setf (clautolisp.cador:cador-prompt-stream host) (cadgui-doc-stream doc)))
        (when previous-hook (funcall previous-hook session namespace)))))

(defun cadgui-doc-supply (doc line)
  "Supply the next input LINE (a string, e.g. a point \"x,y\") to DOC's channel --
the GUI side of a click. Non-blocking. :EOF ends the document's input."
  (clautolisp.autolisp-runtime:park-mailbox-push (cadgui-doc-input doc) line)
  doc)

(defun cadgui-doc-supply-point (doc x y)
  "Supply a world point (X,Y) to DOC -- what a canvas click on DOC's view sends."
  (cadgui-doc-supply doc (cadgui-point-line x y)))

;;; --- structured interaction: the event stream (slice C) -------------------
;;;
;;; The multiplexing driver is the one place that sees every park, every input
;;; arrival and every completion, so it is where the structured-interaction
;;; protocol lives. Each step records a machine-readable event onto the
;;; workspace -- a REQUEST when a document parks awaiting input, an ANSWER when
;;; input is delivered to it, an ENTITY-CREATED when a command grew a document's
;;; model, and DONE when a document finishes. An AI / test driver reads the
;;; stream (CADGUI-WORKSPACE-EVENTS) to follow a command to completion instead of
;;; screen-scraping, and reads the open REQUESTS (CADGUI-WORKSPACE-PENDING-REQUESTS)
;;; to know which document needs input next.

(defun %cadgui-doc-by-context (workspace sc)
  "The cadgui-doc whose scheduled-context is SC, or NIL."
  (find sc (cadgui-workspace-docs workspace) :key #'cadgui-doc-context :test #'eq))

(defun %cadgui-record-event (workspace event)
  "Push EVENT (a plist-tailed list, e.g. (:done :document :a)) onto WORKSPACE's
event stream. Newest first; CADGUI-WORKSPACE-EVENTS reverses to chronological."
  (push event (cadgui-workspace-event-log workspace))
  event)

(defun %cadgui-doc-entity-count (doc)
  "DOC's drawable-entity count -- the length of its own display list."
  (length (cadgui-doc-display-list doc)))

(defun %cadgui-note-entity-changes (workspace)
  "At a SAFE point (just after SCHEDULER-AWAIT-PARK returns, when the single
runner has yielded so NO context is running), diff each document's current
entity count against the last count recorded for it; for each document whose
model grew, record an (:entity-created :document KEY :count NEW :added DELTA)
event and update the recorded count. This turns a command's model mutation into
a structured event the driver can read without reaching into cador."
  (dolist (doc (cadgui-workspace-docs workspace))
    (let* ((sc  (cadgui-doc-context doc))
           (now (%cadgui-doc-entity-count doc))
           (was (gethash sc (cadgui-workspace-entity-counts workspace) 0)))
      (when (> now was)
        (%cadgui-record-event workspace
                              (list :entity-created :document (cadgui-doc-key doc)
                                    :count now :added (- now was))))
      (setf (gethash sc (cadgui-workspace-entity-counts workspace)) now))))

(defun cadgui-workspace-events (workspace)
  "WORKSPACE's structured event stream in chronological order -- the record of
what each document requested, was answered, drew, and finished, as plain data
for an AI / test driver (cadgui-action-layer slice C)."
  (reverse (cadgui-workspace-event-log workspace)))

(defun %cadgui-answer-event (workspace sc line)
  "The (:answer :document KEY :value LINE) event for delivering LINE to SC."
  (let ((doc (%cadgui-doc-by-context workspace sc)))
    (list :answer :document (and doc (cadgui-doc-key doc)) :value line)))

(defun cadgui-workspace-pending-requests (workspace)
  "The OPEN input requests: for each document currently parked awaiting input, a
(:document KEY :type KIND ...) plist. What an AI / test driver reads to know which
document to answer next AND what kind of value it expects. TYPE is the get-family
KIND the parked read wants -- :point / :string / :keyword / :entity / :integer /
:real / :distance / :angle -- threaded from cador's prompt-api seam via the park
META; it is :input only when the read is not tied to a specific get*.

The plist carries :PROMPT (the read's command-specific prompt text, slice 5)
and :KEYWORDS (its INITGET options, e.g. LINE's Close/Undo) whenever cador
supplied them, so the live driver can show the BricsCAD-shaped prompt at the
command line and a driver can offer the options. When cador marked the read for
a GUI dialog (slice 4b) it ALSO carries :DIALOG (:keyword / :file) and :FILE, so
the driver renders the right modal (QMessageBox / QFileDialog). A read with none
of these stays a bare (:document KEY :type KIND) -- unchanged for existing
drivers and their exact-match assertions."
  (let ((out '()))
    (maphash (lambda (sc awaiting)
               (when awaiting
                 (let ((doc (%cadgui-doc-by-context workspace sc)))
                   (when doc
                     (let* ((desc   (and (consp awaiting) awaiting))
                            (kind   (cond (desc (or (getf desc :kind) :input))
                                          ((keywordp awaiting) awaiting)
                                          (t :input)))
                            (prompt (and desc (getf desc :prompt)))
                            (kwords (and desc (getf desc :keywords)))
                            (dialog (and desc (getf desc :dialog))))
                       (push (append
                              (list :document (cadgui-doc-key doc) :type kind)
                              (when prompt (list :prompt prompt))
                              (when kwords (list :keywords kwords))
                              (when dialog (list :dialog dialog :file (getf desc :file))))
                             out))))))
             (cadgui-workspace-awaiting workspace))
    (nreverse out)))

;;; --- the MULTIPLEXING driver (the live Qt driver thread runs this) --------
;;;
;;; Unlike the batch driver (CADGUI-WORKSPACE-RUN, which serves parks in order
;;; and blocks on a document's read), the multiplexing driver routes BOTH park
;;; notifications AND input arrivals through the scheduler's single driver wait
;;; point (SCHEDULER-NOTIFY-DRIVER), and resumes a parked document DIRECTLY with
;;; the supplied line (the line IS the read's response -- no blocking read on the
;;; driver). So it resumes WHICHEVER document just received input, even if
;;; another document parked first: the user can click in any window, in any
;;; order. A canvas click calls CADGUI-DOC-FEED; the Qt driver thread loops
;;; CADGUI-WORKSPACE-DRIVE-STEP.

(defun cadgui-doc-feed (workspace doc line)
  "Route an input LINE for DOC to the driver (the Qt main thread calls this on a
click). Delivered through the scheduler's single driver wait point, so the
driver resumes DOC even if another document parked earlier (out-of-order input).
Non-blocking."
  (clautolisp.autolisp-runtime:scheduler-notify-driver
   (cadgui-workspace-scheduler workspace)
   (list :input doc line))
  doc)

(defun cadgui-doc-feed-point (workspace doc x y)
  "Feed a world point (X,Y) for DOC through the multiplexing driver."
  (cadgui-doc-feed workspace doc (cadgui-point-line x y)))

(defun cadgui-doc-set-pick-tolerance (workspace doc world-tolerance)
  "Set DOC's pick tolerance (drawing units) to WORLD-TOLERANCE -- the shell
computes PICKBOX pixels / pixels-per-unit for DOC's current view scale and calls
this before feeding a pick, so a human click within a pixel pickbox of an object
selects it (cadgui-entsel-pickbox-and-selection-polish). NIL restores the exact
headless tolerance. Keyed by DOC's cador document key via SET-CADOR-PICK-TOLERANCE,
so it is safe to call from the shell's driver thread even when DOC is not the
engine's active document; DOC's own context thread performs the pick later."
  (clautolisp.cador:set-cador-pick-tolerance
   (cadgui-workspace-host workspace) (cadgui-doc-cador-key doc) world-tolerance)
  doc)

;;; --- the MDI workspace dispatch: the action layer, per document -------------
;;;
;;; The single-session CADGUI-INVOKE-ACTION (actions.lisp) runs an action's fn
;;; against *cadgui-session* -- fine when one document owns the whole process. In
;;; the MDI workspace a command must instead run INSIDE its document's scheduler
;;; context (so its getpoints park on THAT document's canvas and interleave with
;;; its siblings), which only the document's own command loop, fed a line, can do.
;;; So the MDI analogue does not call the fn: it RENDERS the action to AutoLISP
;;; command text (the action's GUI-COMMAND) and feeds it to the target document.
;;; This is THE single state-mutating route for the MDI GUI -- the per-window
;;; command line and the Draw menus both go through here -- and the driveability
;;; guard still enforces that every declared GUI binding names a registered
;;; action. An action with no GUI-COMMAND (a pure query / session-level op like
;;; :entity-count or :new-drawing) is not document-feedable and signals.

(defun cadgui-workspace-invoke-action (workspace doc id &rest args)
  "Invoke document-feedable action ID (with ARGS) against DOC in WORKSPACE -- THE
single MDI dispatch entry point for the GUI. Renders ID to AutoLISP command text
via the action's GUI-COMMAND and feeds it to DOC's command loop through the
multiplexing driver (CADGUI-DOC-FEED), so it runs on DOC's own scheduler context:
its getpoints park on DOC's canvas and interleave with the other documents.
Non-blocking (the driver's DRIVE-STEP consumes the resulting work). Returns the
command text fed. Signals CADGUI-UNKNOWN-ACTION for an unknown id, or
CADGUI-ACTION-NOT-FEEDABLE for an action that is not document-feedable.
Records dispatch into *CADGUI-ACTION-COVERAGE* / *CADGUI-TRANSCRIPT* when bound,
exactly like the single-session CADGUI-INVOKE-ACTION, so coverage and record/replay
hang off this route too."
  (let ((a (gethash id *cadgui-actions*)))
    (unless a (error 'cadgui-unknown-action :id id))
    (let ((renderer (action-gui-command a)))
      (unless renderer (error 'cadgui-action-not-feedable :id id))
      (when *cadgui-action-coverage* (setf (gethash id *cadgui-action-coverage*) t))
      (when *cadgui-transcript* (push (list* :invoke id args) (cdr *cadgui-transcript*)))
      (let ((text (apply renderer args)))
        (cadgui-doc-feed workspace doc text)
        text))))

(defun cadgui-workspace-submit-dialog (workspace doc id values)
  "Submit dialog ID with VALUES (a list, one per field) against DOC in WORKSPACE --
the MDI counterpart of CADGUI-SUBMIT-DIALOG. Dispatches the dialog's action through
the workspace route (CADGUI-WORKSPACE-INVOKE-ACTION), so the geometry is drawn in
DOC's OWN model rather than the single session's. THE route an MDI window's dialog
OK button takes. Signals CADGUI-UNKNOWN-DIALOG for an unknown id, or
CADGUI-ACTION-NOT-FEEDABLE if the dialog's action is not document-feedable."
  (let ((d (gethash id *cadgui-dialogs*)))
    (unless d (error 'cadgui-unknown-dialog :id id))
    (apply #'cadgui-workspace-invoke-action workspace doc (dialog-action d) values)))

(defun cadgui-workspace-launch (workspace doc)
  "Kick DOC's evaluation without waiting (the driver's DRIVE-STEP consumes the
resulting park). Start documents one at a time -- launch, then DRIVE-STEP its
park -- so the single-runner start is not raced."
  (clautolisp.autolisp-runtime:scheduler-start
   (cadgui-workspace-scheduler workspace) (cadgui-doc-context doc))
  doc)

(defun cadgui-workspace-drive-step (workspace &optional (timeout 5))
  "One step of the multiplexing driver loop. Wait for ONE event and act:
  - (:park sc ..)  -- a document parked for input. If it already has QUEUED
                      input, resume it at once with the next line; else mark it
                      AWAITING. Returns :PARK.
  - (:input doc L) -- input L arrived for DOC (CADGUI-DOC-FEED). If DOC is
                      AWAITING, resume it with L; else QUEUE L until it parks.
                      Returns :INPUT.
  - (:done sc ..)  -- a document finished. Returns :DONE.
  - none in TIMEOUT -- returns :TIMEOUT.
Resuming is DIRECT (SCHEDULER-RESUME-CONTEXT): the line is the parked read's
response, no blocking read on the driver thread."
  (let* ((sched (cadgui-workspace-scheduler workspace))
         (ev (clautolisp.autolisp-runtime:scheduler-await-park sched timeout)))
    (when (eq ev :timeout) (return-from cadgui-workspace-drive-step :timeout))
    ;; Diff the models for :entity-created events ONLY on :park / :done, never on
    ;; :input. A :park or :done event IS a context going quiescent, and the single
    ;; runner guarantees every other document is parked/finished too, so no
    ;; context is mutating a model -- a safe point to walk the display lists. An
    ;; :input event, by contrast, is pushed by the Qt thread (CADGUI-DOC-FEED)
    ;; asynchronously, unrelated to any context's state: a context resumed by an
    ;; earlier step (SCHEDULER-RESUME-CONTEXT is non-blocking) may still be
    ;; mid-draw when the :input arrives, so diffing then could walk a display list
    ;; under concurrent mutation. Nothing is lost by waiting: a resume's model
    ;; growth is always caught at that context's own subsequent :park or :done.
    ;; (See [[cadgui-mdi-entity-diff-race]].)
    (when (member (first ev) '(:park :done))
      (%cadgui-note-entity-changes workspace))
    (cond
      ((eq (first ev) :park)
       (let* ((sc (second ev))
              (q (gethash sc (cadgui-workspace-queued workspace))))
         (if q
             ;; input arrived before this park -- deliver it now (an ANSWER)
             (let ((line (first q)))
               (setf (gethash sc (cadgui-workspace-queued workspace)) (rest q))
               (%cadgui-record-event workspace (%cadgui-answer-event workspace sc line))
               (clautolisp.autolisp-runtime:scheduler-resume-context sc line))
             ;; no input yet -- the document is now awaiting (a REQUEST). The
             ;; park's opaque META (fourth element) is cador's read descriptor
             ;; PLIST -- :KIND (get-family kind: :point / :string / :keyword /
             ;; :entity / :integer / :real / :distance / :angle, or :input when
             ;; untied to a get*), :PROMPT, :KEYWORDS, :FILE and :DIALOG (:keyword
             ;; / :file / nil). A bare keyword META (an older caller) means the
             ;; KIND alone. Store the WHOLE descriptor as the awaiting value
             ;; (truthy, so the awaiting checks still hold) so pending-requests can
             ;; surface the dialog disposition + prompt + keywords the driver needs
             ;; to render a modal (slice 4b); the :request event stays the plain
             ;; typed request (its consumers key off :document / :type).
             (let* ((meta (fourth ev))
                    (kind (cond ((consp meta) (or (getf meta :kind) :input))
                                (meta meta)
                                (t :input))))
               (setf (gethash sc (cadgui-workspace-awaiting workspace))
                     (or meta kind))
               (let ((doc (%cadgui-doc-by-context workspace sc)))
                 (when doc
                   (%cadgui-record-event
                    workspace (list :request :document (cadgui-doc-key doc)
                                    :type kind))))))
         :park))
      ((eq (first ev) :input)
       (let* ((doc (second ev)) (line (third ev))
              (sc (cadgui-doc-context doc)))
         (if (gethash sc (cadgui-workspace-awaiting workspace))
             (progn
               (remhash sc (cadgui-workspace-awaiting workspace))
               (%cadgui-record-event workspace (%cadgui-answer-event workspace sc line))
               (clautolisp.autolisp-runtime:scheduler-resume-context sc line))
             (setf (gethash sc (cadgui-workspace-queued workspace))
                   (append (gethash sc (cadgui-workspace-queued workspace)) (list line))))
         :input))
      ((eq (first ev) :done)
       (let ((doc (%cadgui-doc-by-context workspace (second ev))))
         (when doc
           (%cadgui-record-event workspace (list :done :document (cadgui-doc-key doc)))))
       :done)
      (t :unknown))))

(defun cadgui-open-document (workspace key thunk)
  "Open document KEY on WORKSPACE's shared cador host -- a NEW drawing on the one
host -- and return its CADGUI-DOC. Creates this document's own input channel +
cador input stream, a scheduler context, and spawns THUNK (a function of the
host) as its evaluation (born parked; CADGUI-WORKSPACE-START kicks it). Inside
THUNK, getpoint/entsel/ssget park and are served from THIS document's channel,
and (command)/entmake act on THIS document's drawing (the activation hook makes
it current)."
  (let* ((host      (cadgui-workspace-host workspace))
         (cador-key (clautolisp.autolisp-host:host-open-document host (string key)))
         (drawing   (cdr (assoc cador-key (clautolisp.cador:cador-documents host) :test #'equal)))
         (input     (clautolisp.autolisp-runtime:make-park-mailbox))
         (stream    (make-instance 'cadgui-input-stream
                                   :fill-fn (lambda ()
                                              (let ((line (clautolisp.autolisp-runtime:park-mailbox-pop input)))
                                                (if (eq line :eof) nil line)))))
         (ns        (clautolisp.autolisp-runtime:make-document-namespace
                     :name (string key)))
         (ctx       (clautolisp.autolisp-runtime:make-evaluation-context
                     :session (cadgui-workspace-session workspace)
                     :current-document ns
                     :current-namespace ns))
         (sc        (clautolisp.autolisp-runtime:make-scheduled-context
                     :context ctx :document-key cador-key))
         (doc       (%make-cadgui-doc :key key :cador-key cador-key :host host
                                      :drawing drawing :stream stream :context sc :input input)))
    ;; A freshly opened document has nothing picked. The GUI last-pick side
    ;; table is keyed by the (reused) document key, so drop any stale pick left
    ;; under this key by an earlier document -- the MDI peer of the clear
    ;; cadgui-start does for the single-session document.
    (clautolisp.cador:clear-cador-last-pick host cador-key)
    ;; The activation hook keys on the namespace's cador document key.
    (setf (clautolisp.autolisp-runtime:document-namespace-host-document-key ns) cador-key)
    (clautolisp.autolisp-runtime:scheduler-register-context
     (cadgui-workspace-scheduler workspace) sc)
    ;; Seed the entity-change baseline (slice C) so a document opened with
    ;; pre-existing geometry does not report its whole model as newly created.
    (setf (gethash sc (cadgui-workspace-entity-counts workspace))
          (%cadgui-doc-entity-count doc))
    (let ((sched (cadgui-workspace-scheduler workspace)))
      (clautolisp.autolisp-runtime:scheduler-spawn-context
       sched sc
       (lambda ()
         ;; Run the document's evaluation, then notify the driver it finished
         ;; (so the multiplexing driver stops awaiting it). The notify runs
         ;; AFTER the thunk, so a (:done sc) event means the thunk's model
         ;; mutations are complete -- a safe point to read the document's model.
         (unwind-protect (funcall thunk host)
           (clautolisp.autolisp-runtime:scheduler-notify-driver sched (list :done sc))))))
    (push doc (cadgui-workspace-docs workspace))
    doc))

(defun cadgui-workspace-start (workspace doc &optional (timeout 5))
  "Kick DOC's evaluation and block until it parks on its first input request;
return the park notification (serve it later with CADGUI-WORKSPACE-SERVE), or
:TIMEOUT if it finished / never parked. Documents are started ONE AT A TIME --
each runs to its first park before the next starts -- so the single-runner
invariant is never racing a half-started context."
  (clautolisp.autolisp-runtime:scheduler-start
   (cadgui-workspace-scheduler workspace) (cadgui-doc-context doc))
  (clautolisp.autolisp-runtime:scheduler-await-park
   (cadgui-workspace-scheduler workspace) timeout))

(defun cadgui-workspace-serve (workspace note &optional (timeout 5))
  "Serve a held park NOTE: run the parked document's blocked read on the driver
thread -- it reads that document's input channel, so SUPPLY the input first --
and resume it. The document then runs to its NEXT park; this returns that park
notification, or :TIMEOUT when the document finished. This is the step the Qt
driver thread will run in a loop.

The serve WAITS (the T argument) until THIS document has reached its next settle
point before it awaits a park, so the served document has released the shared
host input channel before the driver serves another: lock-step. Without the wait
the await below could instead pop ANOTHER document's park off the shared
driver-mailbox and return it as this document's next park."
  (clautolisp.autolisp-runtime:scheduler-serve-park
   (cadgui-workspace-scheduler workspace) note t)
  (clautolisp.autolisp-runtime:scheduler-await-park
   (cadgui-workspace-scheduler workspace) timeout))

(defun cadgui-workspace-run (workspace &optional (timeout 2))
  "Drive WORKSPACE to quiescence UNATTENDED, with input already available on the
documents' channels (pre-supplied, or supplied by another thread): start every
document and serve parks until no document parks any more. Returns the number of
parks served. This is the batch/scripted driver -- a script or an AI driving
several documents headless; the live Qt shell runs the equivalent serve loop on
its driver thread, with the input arriving from canvas clicks instead."
  (let ((sched (cadgui-workspace-scheduler workspace))
        (served 0)
        (pending '()))
    ;; Start each document (one at a time) to its first park; hold the notes.
    ;; (A document that finishes without parking yields :done, not a :park.)
    (flet ((parkp (ev) (and (consp ev) (eq (first ev) :park))))
      (dolist (doc (reverse (cadgui-workspace-docs workspace)))
        (let ((note (cadgui-workspace-start workspace doc timeout)))
          (when (parkp note) (push note pending))))
      ;; Serve held parks; each resume runs a document to its next park
      ;; (collected) or to completion (:done). Drains when no document parks.
      (loop while pending do
        (let ((note (pop pending)))
          ;; WAIT (the T): the served document reaches its next settle point
          ;; before we await, so the park we then pop is not confused with a
          ;; different document's -- lock-step, same as cadgui-workspace-serve.
          (clautolisp.autolisp-runtime:scheduler-serve-park sched note t)
          (incf served)
          (let ((next (clautolisp.autolisp-runtime:scheduler-await-park sched timeout)))
            (when (parkp next) (push next pending))))))
    served))

(defun cadgui-document-run-command (host string)
  "Evaluate STRING as AutoLISP IN THE CURRENT document context -- so any
getpoint/entsel/ssget it performs parks to the scheduler driver and resumes from
THIS document's input channel -- with HOST bound for the get-family and entmake.
Call it from a document's thunk, running on its own context thread: it is the
interactive per-document eval the live multi-window shell uses (a document's
command loop reads a typed command line and runs it through here). Returns the
value of the last form.

Unlike cadgui-eval-command (which spins a FRESH session with no scheduler, so
its getpoint would read synchronously), this reuses the CURRENT evaluation
context -- the one the scheduler installed -- so the whole get-family parks
cooperatively and the document interleaves with its siblings."
  (multiple-value-bind (source kind name projected)
      (cadgui-translate-input-line string)
    (case kind
      (:empty nil)
      (:unknown (cadgui-report-unknown-command string name) nil)
      (t
       (cadgui-run-command-line
        string
        (lambda ()
          ;; A dash-projected command (\"-QUIT\") keeps its get-family interaction
          ;; on the command line: bind the cador UI projection to :console so no
          ;; parked read is marked for a dialog (slice 4b). A bare command leaves
          ;; the projection at the host default (dialogs honoured per FILEDIA /
          ;; CMDDIA). Bound HERE, on the document's context thread, so every get*
          ;; the command runs inherits it dynamically.
          (let ((clautolisp.cador:*cador-ui-projection* (when projected :console)))
            (let* ((ctx (clautolisp.autolisp-runtime:current-evaluation-context))
                   (dialect (clautolisp.autolisp-reader:autolisp-dialect-strict))
                   (options (clautolisp.autolisp-runtime:derive-reader-options-for-dialect
                             dialect :source-name "<cadgui>"))
                   (forms (clautolisp.autolisp-runtime:read-runtime-from-string source :options options)))
              (clautolisp.autolisp-builtins-core:install-core-builtins)
              (clautolisp.autolisp-runtime:set-runtime-session-host
               (clautolisp.autolisp-runtime:evaluation-context-session ctx) host)
              (clautolisp.autolisp-runtime:autolisp-eval-progn forms ctx)))))))))

(defun cadgui-document-command-loop (host &optional after-command)
  "A document's interactive command loop (its thunk): read a command line from
the document's input (parks), run it as AutoLISP through
CADGUI-DOCUMENT-RUN-COMMAND, repeat until end of input. This is what each live
document window drives -- the user types a command, it runs, its getpoints read
the canvas. Blank lines are skipped. ANY non-string read ends the loop -- :EOF
(end of input) and :EXIT (the document is being closed, CADGUI-CLOSE-DOCUMENT
resumes the parked thread with :exit so it can unwind).

AFTER-COMMAND, when supplied, is a function of no arguments called ON THE
DOCUMENT'S THREAD after each command runs -- the live shell sets it to publish
this document's display-list snapshot and request its window's repaint (done on
the owning thread, so the paint is race-free)."
  (loop
    (let ((line (clautolisp.cador:read-prompt-line host)))
      (unless (stringp line) (return))          ; :EOF / :EXIT / anything non-string
      (when (plusp (length (string-trim '(#\Space #\Tab) line)))
        ;; (quit)/(exit) signal AUTOLISP-TERMINATION, a SERIOUS-CONDITION that
        ;; IGNORE-ERRORS does NOT catch; unhandled it escaped this document thread
        ;; to the live shell's *debugger-hook*, whose (ext:quit) on a non-main
        ;; thread then aborted the whole app (SIGABRT). AutoCAD's (quit)/(exit)
        ;; abort the current routine back to the command prompt -- they do NOT
        ;; close the CAD (that is File > Quit / the QUIT command) -- so swallow it
        ;; and keep this document's loop reading. An ERROR is contained the same
        ;; way (the command failed; stay at the prompt).
        (handler-case (cadgui-document-run-command host line)
          (clautolisp.autolisp-runtime:autolisp-termination () nil)
          (error () nil))
        (when after-command (ignore-errors (funcall after-command)))))))

(defun cadgui-doc-display-list (doc)
  "The display list of DOC's OWN drawing -- what DOC's window renders. Renders
DOC's specific drawing on the shared host, so it is correct even when a DIFFERENT
document is current. Same (:POLYLINE ...) format as cadgui-display-list."
  (clautolisp.cador:cador-scene-display-list (cadgui-doc-host doc) (cadgui-doc-drawing doc)))

(defun cadgui-doc-extents (doc)
  "(XMIN YMIN XMAX YMAX) of DOC's own drawing, or NIL -- DOC's zoom-extents."
  (clautolisp.cador:cador-scene-extents (cadgui-doc-host doc) (cadgui-doc-drawing doc)))

(defun cadgui-doc-selection-geometry (doc)
  "The display-list item(s) of DOC's current pick (the entity last picked by entsel
on the shared host), for the window to overdraw highlighted, or NIL. Same
(:POLYLINE HANDLE LAYER ACI CLOSED POINTS) format as cadgui-selection-geometry --
the MDI peer of that single-session reader (cadgui-interactive-ux-pass1 B3)."
  (let* ((host (cadgui-doc-host doc))
         (entity (clautolisp.cador:cador-last-pick host (cadgui-doc-cador-key doc))))
    (when entity
      (let ((item (clautolisp.cador:cador-entity-scene-item host entity)))
        (and item (list item))))))

(defun cadgui-doc-grip-points (doc)
  "The grips of DOC's current pick as (ROLE X Y) -- ROLE :VERTEX / :MOVE / :RADIUS
-- for the window to draw the grip handles, or NIL. The MDI peer of
cadgui-grip-points (cadgui-interactive-ux-pass1 B3)."
  (let* ((host (cadgui-doc-host doc))
         (entity (clautolisp.cador:cador-last-pick host (cadgui-doc-cador-key doc))))
    (when entity (clautolisp.cador:entity-grip-points entity))))

(defun cadgui-doc-grip-at-point (doc wx wy tolerance)
  "The (ROLE X Y) grip of DOC's current pick within TOLERANCE world units of the
point (WX WY), or NIL. The shell calls this on a mouse press to decide whether
the press grabbed a grip -- start a grip drag that feeds CLAL-GRIPEDIT the grip
point and the drop point on release -- or is an ordinary click
(cadgui-interactive-ux-pass1 B3d)."
  (let* ((host (cadgui-doc-host doc))
         (entity (clautolisp.cador:cador-last-pick host (cadgui-doc-cador-key doc))))
    (when entity
      (clautolisp.cador:grip-at-point entity wx wy tolerance))))

(defun cadgui-doc-pick-at-point (doc wx wy)
  "Pick-first (noun-verb) selection for DOC: the entity under the point (WX WY),
within the document's pick tolerance (set by cadgui-doc-set-pick-tolerance),
becomes the current pick -- so cadgui-doc-grip-points then returns its grips --
and is returned; NIL when nothing is hit (which clears the pick). The shell calls
this on an idle click so a click selects a hovered entity and shows its grips with
no command running (cadgui-interactive-ux-pass1 B3c)."
  (clautolisp.cador:cador-pick-first-entity
   (cadgui-doc-host doc)
   (list (coerce wx 'double-float) (coerce wy 'double-float))
   (cadgui-doc-cador-key doc)))

(defun cadgui-doc-snap-points (doc)
  "DOC's object-snap candidate points as (TYPE X Y) for every model-space entity,
filtered by the current OSMODE, for the window to snap the cursor to while a
point is being picked (cadgui-3 slice 3d). The MDI peer of cadgui-snap-points."
  (clautolisp.cador:cador-scene-snap-points (cadgui-doc-host doc)
                                            (cadgui-doc-drawing doc)))

(defun cadgui-doc-dynmode (doc)
  "DOC's DYNMODE sysvar value -- the dynamic-input bit mask (bit 1 pointer input,
bit 2 dimensional input; 0 disables dynamic input) -- for the canvas's in-canvas
prompt box (cadgui-3 slice 3e). 0 when the sysvar is unavailable."
  (or (ignore-errors
        (clautolisp.autolisp-host:host-getvar (cadgui-doc-host doc) "DYNMODE"))
      0))

(defun cadgui-doc-preview (doc)
  "DOC's pending-element draw preview (its *CADGUI-PREVIEW*), read in DOC's OWN
namespace, as (KIND (X0 Y0) ...) or NIL. The MDI peer of cadgui-preview: the
draw form's (setq *CADGUI-PREVIEW* ...) ran in this document's namespace, so the
MDI driver thread -- whose default context is not a document's -- must read it
through DOC's context, or the ghost never shows (cadgui-interactive-ux-pass1
B1, MDI preview fix)."
  (cadgui-preview (clautolisp.autolisp-runtime:scheduled-context-context
                   (cadgui-doc-context doc))))

(defun cadgui-doc-hover-infer (doc)
  "T when DOC's general DIM command is picking its object and wants the live entity
hover-highlight shown during the pick (its *CADGUI-HOVER-INFER*, read in DOC's OWN
namespace), else NIL. The MDI peer of cadgui-hover-infer: the DIM form's
(setq *CADGUI-HOVER-INFER* ...) ran in this document's namespace, so the MDI driver
thread -- whose default context is not a document's -- must read it through DOC's
context (same reason as cadgui-doc-preview)."
  (cadgui-hover-infer (clautolisp.autolisp-runtime:scheduled-context-context
                       (cadgui-doc-context doc))))

(defun cadgui-doc-infer-dim-type (doc handle)
  "The dimension type the general DIM command infers for DOC's entity named by the
display-list HANDLE -- the MDI peer of cadgui-infer-dim-type, resolved on DOC's own
host so the inference is read against the right document's drawing."
  (cadgui-infer-dim-type (cadgui-doc-host doc) handle))

(defun cadgui-workspace-all-finished-p (workspace)
  "True when every document's evaluation thread has finished -- the shell polls
this to know when a batch of driven work is quiescent."
  (every (lambda (doc)
           (let ((th (clautolisp.autolisp-runtime:scheduled-context-thread
                      (cadgui-doc-context doc))))
             (or (null th) (not (bordeaux-threads:thread-alive-p th)))))
         (cadgui-workspace-docs workspace)))

(defun %cadgui-signal-document-thread (doc)
  "Signal DOC's evaluation thread to unwind: push :EOF to its input channel (so a
blocked read returns end-of-file) and :EXIT to its scheduler context mailbox (so
a thread parked in the scheduler resumes into unwind). Does NOT join. Returns DOC."
  (let ((sc (cadgui-doc-context doc)))
    (ignore-errors (clautolisp.autolisp-runtime:park-mailbox-push
                    (cadgui-doc-input doc) :eof))
    (ignore-errors (clautolisp.autolisp-runtime:park-mailbox-push
                    (clautolisp.autolisp-runtime:scheduled-context-mailbox sc) :exit)))
  doc)

(defparameter *cadgui-shutdown-join-timeout* 5
  "Seconds CADGUI-WORKSPACE-SHUTDOWN waits for a signalled document thread to
unwind before it destroys the thread as a last resort.")

(defun %cadgui-join-document-thread (doc &optional (timeout *cadgui-shutdown-join-timeout*))
  "Join DOC's evaluation thread once it has been signalled, within TIMEOUT
seconds. A correctly wired thread sees its :EOF / :EXIT signal and exits at
once; a thread wedged by the cooperative-scheduler resume race (see
deferred-cadgui-port-onto-master-cador) can be blocked on an input channel its
signal did not reach, so after TIMEOUT the thread is DESTROYED rather than let
shutdown hang forever. A parked read has made no partial mutation, so nothing
half-written is lost. Returns DOC."
  (let ((th (clautolisp.autolisp-runtime:scheduled-context-thread (cadgui-doc-context doc))))
    (when (and th (bordeaux-threads:thread-alive-p th))
      (handler-case
          (bordeaux-threads:with-timeout (timeout)
            (bordeaux-threads:join-thread th))
        (bordeaux-threads:timeout ()
          (ignore-errors (bordeaux-threads:destroy-thread th))
          (ignore-errors
            (bordeaux-threads:with-timeout (timeout)
              (bordeaux-threads:join-thread th)))))))
  doc)

(defun %cadgui-end-document-thread (doc)
  "End DOC's evaluation thread: close its input and resume it with :EXIT so its
command loop unwinds, then join. Shared by close and shutdown."
  (%cadgui-signal-document-thread doc)
  (%cadgui-join-document-thread doc)
  doc)

(defun cadgui-close-document (workspace doc &key save file)
  "Close DOC: end its evaluation thread, close its cador document (SAVE writes it,
to FILE or its own path), and drop it from WORKSPACE. Returns T, or NIL when the
cador document could not be closed (cador keeps at least one open). The dead
scheduler context is left registered -- harmless, it never runs again."
  (%cadgui-end-document-thread doc)
  (if (clautolisp.autolisp-host:host-close-document
       (cadgui-workspace-host workspace) (cadgui-doc-cador-key doc) :save save :file file)
      (progn
        (setf (cadgui-workspace-docs workspace)
              (remove doc (cadgui-workspace-docs workspace)))
        t)
      nil))

(defun cadgui-workspace-document-keys (workspace)
  "The caller keys of WORKSPACE's open documents, in the order they were opened."
  (mapcar #'cadgui-doc-key (reverse (cadgui-workspace-docs workspace))))

(defun cadgui-workspace-active-document (workspace)
  "The cadgui-doc whose cador document is currently active on the shared host, or
NIL -- which window the GUI should show as focused."
  (let ((key (clautolisp.cador:cador-active-document-key (cadgui-workspace-host workspace))))
    (and key (find key (cadgui-workspace-docs workspace)
                   :key #'cadgui-doc-cador-key :test #'equal))))

(defun cadgui-workspace-idle-p (workspace)
  "True when NO live document context is currently running on WORKSPACE's
scheduler -- the safe point at which a driver may open or close a document
(mutating the context list / spawning or ending a thread). A context left as the
scheduler's RUNNING one but whose thread has already finished (a document that
ran to completion -- the scheduler clears RUNNING on park, not on return) counts
as idle. A GUI driver gates runtime open/close on this."
  (let ((rc (clautolisp.autolisp-runtime:scheduler-current-context
             (cadgui-workspace-scheduler workspace))))
    (or (null rc)
        (let ((th (clautolisp.autolisp-runtime:scheduled-context-thread rc)))
          (or (null th) (not (bordeaux-threads:thread-alive-p th)))))))

(defun cadgui-document-state (doc &optional workspace)
  "A structured snapshot of DOC: its key, its drawable entity count, its :VIEW
(model-space extents), and whether its evaluation thread is still alive. Plain
data (a plist) for an AI / test driver (action-layer get-state). With WORKSPACE,
also reports :AWAITING -- whether
DOC is currently parked awaiting input (an open request the driver must answer) --
and :AWAITING-TYPE, the get-family KIND that request expects (:point / :string /
:keyword / :entity / :integer / :real / :distance / :angle, or :input), or NIL
when DOC is not awaiting."
  (append
   (list :key (cadgui-doc-key doc)
         :entities (length (cadgui-doc-display-list doc))
         ;; :view -- the document's model-space extents (XMIN YMIN XMAX YMAX) as
         ;; double-floats, or NIL when empty; what a zoom-extents / an AI driver
         ;; reads as the current drawing bounds. Per-document (measured on DOC's
         ;; own drawing, no need to make it current).
         :view (cadgui-doc-extents doc)
         :alive (let ((th (clautolisp.autolisp-runtime:scheduled-context-thread
                           (cadgui-doc-context doc))))
                  (and th (bordeaux-threads:thread-alive-p th) t)))
   (when workspace
     (let ((awaiting (gethash (cadgui-doc-context doc)
                              (cadgui-workspace-awaiting workspace))))
       (list :awaiting (and awaiting t)
             ;; AWAITING is cador's read descriptor plist (slice 4b) or, for an
             ;; older bare-keyword park, the kind itself.
             :awaiting-type (cond ((consp awaiting) (getf awaiting :kind))
                                  ((keywordp awaiting) awaiting)))))))

(defun cadgui-workspace-selection (workspace)
  "The handle id of the ACTIVE document's current pick (the entsel selection /
highlight), or NIL when nothing is picked. cador tracks last-pick per the active
document session, so this reflects WORKSPACE's active document (:active). Plain
data for an AI / test driver (action-layer get-state)."
  (let ((host (cadgui-workspace-host workspace)))
    (ignore-errors
     (let ((e (clautolisp.cador:cador-last-pick host)))
       (and e (list (clautolisp.cador:entity-handle-id e)))))))

(defun cadgui-workspace-sysvars (workspace)
  "The host's system variables as a sorted list of (NAME VALUE) pairs -- the full
sysvar table as plain data for an AI / test driver (action-layer get-state). NAME
is the sysvar's string name; VALUE is its current value."
  (let ((host (cadgui-workspace-host workspace))
        (out '()))
    (maphash (lambda (name cell)
               (push (list name (clautolisp.cador:sysvar-cell-value cell)) out))
             (clautolisp.cador:cador-sysvars host))
    (sort out #'string< :key #'first)))

(defun cadgui-workspace-state (workspace)
  "A structured snapshot of WORKSPACE for an AI / test driver -- the action
layer's GET-STATE (cadgui-action-layer slice B): the ACTIVE document key, each
open document's state (CADGUI-DOCUMENT-STATE), and the registered ACTION ids.
I.e. what is open, which is current, what each holds, and what can be invoked --
as plain data, no screen-scraping.

Also reports :SELECTION (the active document's current pick handle, or NIL),
:SYSVARS (the full system-variable table as (NAME VALUE) pairs), and :DIALOGS
(the available typed parameter forms -- id, title, action, fields -- that an AI /
test driver can fill and submit through CADGUI-SUBMIT-DIALOG).

Includes the structured-interaction surface (slice C): :REQUESTS, the open input
requests (which documents are parked awaiting input), and :EVENTS, the structured
event stream (requests, answers, entity-creations, completions) in chronological
order."
  (list :active (let ((d (cadgui-workspace-active-document workspace)))
                  (and d (cadgui-doc-key d)))
        :documents (mapcar (lambda (doc) (cadgui-document-state doc workspace))
                           (reverse (cadgui-workspace-docs workspace)))
        :actions (cadgui-list-actions)
        ;; :dialogs -- the available typed parameter forms (id + title + action +
        ;; fields), the "open dialogs + fields/values" introspection the design
        ;; calls for, as plain data an AI / test driver can fill and submit
        ;; (cadgui-submit-dialog) without the Qt UI.
        :dialogs (mapcar #'cadgui-describe-dialog (cadgui-list-dialogs))
        :selection (cadgui-workspace-selection workspace)
        :sysvars (cadgui-workspace-sysvars workspace)
        :requests (cadgui-workspace-pending-requests workspace)
        :events (cadgui-workspace-events workspace)))

(defun cadgui-workspace-shutdown (workspace)
  "Stop every document thread (end input, resume with :EXIT, join). Safe to call
on a partially-run workspace.

Signals ALL documents before joining ANY: a document thread resumed by the
cooperative scheduler may be blocked reading a DIFFERENT document's input
channel (the host prompt-stream is a single shared slot the activation hook
swaps, and master's scheduler resumes a served context asynchronously, so a
thread can still be resolving its read against the previously-active document's
stream when the next document activates). Joining one document at a time would
then deadlock -- the thread is waiting on a mailbox that only a later
document's signal fills. Two passes -- signal every mailbox, then join -- make
shutdown robust to that cross-wiring. (Reconciling the resume race itself is
tracked in deferred-cadgui-port-onto-master-cador.)"
  (dolist (doc (cadgui-workspace-docs workspace))
    (%cadgui-signal-document-thread doc))
  (dolist (doc (cadgui-workspace-docs workspace))
    (%cadgui-join-document-thread doc))
  workspace)
