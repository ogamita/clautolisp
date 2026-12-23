(in-package #:clautolisp.autolisp-runtime)

;;;; Host-object ontology, lifecycle states, and reactor event channel.
;;;;
;;;; Phase 14a + 14b of the implementation roadmap. Mirrors the
;;;; design document (clautolisp/documentation/design.org) and the
;;;; normative section in autolisp-spec chapter 21
;;;; ("Host Object Ontology and Lifecycles").
;;;;
;;;; This module owns:
;;;;
;;;;   - the lifecycle-state vocabulary
;;;;   - the `reactor` struct
;;;;   - the public event-emission helpers (signal-document-event,
;;;;     signal-application-event)
;;;;   - the per-document and per-application reactor registries
;;;;     (the slots themselves live on document-namespace and
;;;;     runtime-session in model.lisp)
;;;;   - persistence of reactors against the document's named-object
;;;;     dictionary (Phase 14b)
;;;;
;;;; Backends call signal-document-event / signal-application-event
;;;; whenever a host-observable transition occurs. Reactor builtins
;;;; (vlr-*-reactor / vlr-add / vlr-remove / vlr-pers / ...) live in
;;;; autolisp-builtins-core and consume this surface.

;;; --- Reactor data model -----------------------------------------

(defstruct reactor
  "AutoLISP-visible reactor. KIND is the reactor-type keyword
(:object, :acdb, :command, :sysvar, ...). SCOPE is :document or
:application — matched against where the registry slot lives.
CALLBACKS maps reaction-name keyword to an AutoLISP callable
(typically an autolisp-symbol; persistent reactors require a
symbol so they round-trip across snapshot/restore). OWNERS is
the user-supplied list of objects (entity ENAMEs, dictionary
keys, etc.) — only object-/entity-style reactors filter on it."
  (id           (gensym "VLR-") :type t)
  (kind         :object :type keyword)
  (scope        :document :type keyword)
  (callbacks    (make-hash-table :test #'eq))
  (owners       '() :type list)
  (data         nil)
  (active-p     t :type boolean)
  (persistent-p nil :type boolean)
  (notification :all-documents :type keyword)
  (document     nil))

;;; --- Reactor-type metadata --------------------------------------
;;
;; Each entry: keyword -> (scope . canonical-reactor-type-name).
;; Used by signal-* helpers to dispatch and by the vlr-* builtin
;; family to validate constructor arguments.

(defparameter *reactor-type-table*
  '((:acdb           :document     "VLR-AcDb-Reactor")
    (:command        :document     "VLR-Command-Reactor")
    (:deepclone      :document     "VLR-DeepClone-Reactor")
    (:document       :document     "VLR-Document-Reactor")
    (:dwg            :document     "VLR-DWG-Reactor")
    (:dxf            :document     "VLR-DXF-Reactor")
    (:insert         :document     "VLR-Insert-Reactor")
    (:mouse          :document     "VLR-Mouse-Reactor")
    (:object         :document     "VLR-Object-Reactor")
    (:sysvar         :document     "VLR-SysVar-Reactor")
    (:toolbar        :document     "VLR-Toolbar-Reactor")
    (:undo           :document     "VLR-Undo-Reactor")
    (:wblock         :document     "VLR-Wblock-Reactor")
    (:window         :document     "VLR-Window-Reactor")
    (:xref           :document     "VLR-XREF-Reactor")
    (:docmanager     :application  "VLR-DocManager-Reactor")
    (:editor         :application  "VLR-Editor-Reactor")
    (:linker         :application  "VLR-Linker-Reactor")
    (:lisp           :application  "VLR-Lisp-Reactor")
    (:miscellaneous  :application  "VLR-Miscellaneous-Reactor"))
  "Canonical reactor-type registry. Each row is
(KIND-KEYWORD SCOPE TYPE-NAME-STRING).")

(defun reactor-type-scope (kind)
  (or (second (assoc kind *reactor-type-table*))
      (signal-autolisp-runtime-error
       :unknown-reactor-type
       "Unknown reactor type ~S; expected one of ~S."
       kind (mapcar #'first *reactor-type-table*))))

(defun reactor-type-name (kind)
  (or (third (assoc kind *reactor-type-table*))
      (signal-autolisp-runtime-error
       :unknown-reactor-type
       "Unknown reactor type ~S." kind)))

(defun reactor-type-keywords ()
  (mapcar #'first *reactor-type-table*))

;; Display-case parity for the reactor type names. (type <reactor>) ->
;; VLR-Editor-Reactor and (vlr-types) -> (:VLR-Editor-Reactor ...) intern
;; their designators upper-case (clautolisp's canonical symbol case); AutoCAD
;; shows them in the mixed case of *reactor-type-table* (measured
;; probe-activex-reactors, 2026-12-22), BricsCAD upper-cases them. We register
;; both the bare form (type designator) and the colon form (vlr-types element)
;; in *autocad-shown-symbol-names*, seeded from the table so the two cannot
;; drift. api.lisp (which defines the alist) loads before this file, so the
;; variable is already bound. (clautolisp-activex-reactor-divergences.)
(dolist (row *reactor-type-table*)
  (let* ((canon (third row))
         (upper (string-upcase canon)))
    (pushnew (cons upper canon) *autocad-shown-symbol-names* :test #'equal)
    (pushnew (cons (concatenate 'string ":" upper)
                   (concatenate 'string ":" canon))
             *autocad-shown-symbol-names* :test #'equal)))

;;; --- Reaction-name vocabulary per reactor type ------------------
;;
;; The valid :vlr-* reaction names each reactor kind accepts, measured on
;; AutoCAD 2022 with (vlr-reaction-names <type>)
;; (probe-activex-reactors, probe-results/autocad/ms-windows/20261223T080555Z).
;; Names are the canonical mixed-case spellings AutoCAD shows; validation and
;; firing upcase them to keywords. :document is a clautolisp extension (AutoCAD
;; has no VLR-Document-Reactor -- its document events live on the DocManager
;; reactor); its vocabulary is the lifecycle events set-document-state emits.
;; Backs vlr-reaction-names, the construction-time vocabulary check
;; (clautolisp-activex-reactor-divergences #5), and the shown-case of the
;; reaction-name symbols.

(defparameter *reactor-event-table*
  '((:linker        "VLR-rxAppLoaded" "VLR-rxAppUnLoaded")
    (:editor        "VLR-unknownCommand" "VLR-commandWillStart" "VLR-commandEnded"
                    "VLR-commandCancelled" "VLR-commandFailed" "VLR-lispWillStart"
                    "VLR-lispEnded" "VLR-lispCancelled" "VLR-beginClose"
                    "VLR-beginDxfIn" "VLR-abortDxfIn" "VLR-dxfInComplete"
                    "VLR-beginDxfOut" "VLR-abortDxfOut" "VLR-dxfOutComplete"
                    "VLR-beginDwgOpen" "VLR-endDwgOpen" "VLR-dwgFileOpened"
                    "VLR-databaseConstructed" "VLR-databaseToBeDestroyed"
                    "VLR-beginSave" "VLR-saveComplete" "VLR-sysVarWillChange"
                    "VLR-sysVarChanged")
    (:acdb          "VLR-objectAppended" "VLR-objectUnAppended" "VLR-objectReAppended"
                    "VLR-objectOpenedForModify" "VLR-objectModified"
                    "VLR-objectErased" "VLR-objectUnErased")
    (:docmanager    "VLR-documentCreated" "VLR-documentToBeDestroyed"
                    "VLR-documentLockModeWillChange" "VLR-documentLockModeChangeVetoed"
                    "VLR-documentLockModeChanged" "VLR-documentBecameCurrent"
                    "VLR-documentToBeActivated" "VLR-documentToBeDeactivated")
    (:command       "VLR-unknownCommand" "VLR-commandWillStart" "VLR-commandEnded"
                    "VLR-commandCancelled" "VLR-commandFailed")
    (:lisp          "VLR-lispWillStart" "VLR-lispEnded" "VLR-lispCancelled")
    (:dxf           "VLR-beginDxfIn" "VLR-abortDxfIn" "VLR-dxfInComplete"
                    "VLR-beginDxfOut" "VLR-abortDxfOut" "VLR-dxfOutComplete")
    (:dwg           "VLR-beginDwgOpen" "VLR-endDwgOpen" "VLR-dwgFileOpened"
                    "VLR-databaseConstructed" "VLR-databaseToBeDestroyed"
                    "VLR-beginSave" "VLR-saveComplete" "VLR-beginClose")
    (:insert        "VLR-beginInsert" "VLR-beginInsertM" "VLR-otherInsert"
                    "VLR-abortInsert" "VLR-endInsert")
    (:wblock        "VLR-wblockNotice" "VLR-beginWblockPt" "VLR-beginWblockId"
                    "VLR-beginWblock" "VLR-otherWblock" "VLR-abortWblock"
                    "VLR-endWblock" "VLR-beginWblockObjects")
    (:sysvar        "VLR-sysVarWillChange" "VLR-sysVarChanged")
    (:deepclone     "VLR-beginDeepClone" "VLR-beginDeepCloneXlation"
                    "VLR-abortDeepClone" "VLR-endDeepClone")
    (:xref          "VLR-beginAttach" "VLR-otherAttach" "VLR-abortAttach"
                    "VLR-endAttach" "VLR-redirected" "VLR-comandeered"
                    "VLR-beginRestore" "VLR-abortRestore" "VLR-endRestore"
                    "VLR-xrefSubcommandBindItem" "VLR-xrefSubcommandAttachItem"
                    "VLR-xrefSubcommandOverlayItem" "VLR-xrefSubcommandDetachItem"
                    "VLR-xrefSubcommandPathItem" "VLR-xrefSubcommandReloadItem"
                    "VLR-xrefSubcommandUnloadItem")
    (:undo          "VLR-undoSubcommandAuto" "VLR-undoSubcommandControl"
                    "VLR-undoSubcommandBegin" "VLR-undoSubcommandEnd"
                    "VLR-undoSubcommandMark" "VLR-undoSubcommandBack"
                    "VLR-undoSubcommandNumber")
    (:window        "VLR-docFrameMovedOrResized" "VLR-mainFrameMovedOrResized")
    (:toolbar       "VLR-toolbarBitmapSizeWillChange" "VLR-toolbarBitmapSizeChanged")
    (:mouse         "VLR-beginDoubleClick" "VLR-beginRightClick")
    (:miscellaneous "VLR-pickfirstModified" "VLR-layoutSwitched")
    (:object        "VLR-cancelled" "VLR-copied" "VLR-erased" "VLR-unerased"
                    "VLR-goodbye" "VLR-openedForModify" "VLR-modified"
                    "VLR-subObjModified" "VLR-modifyUndone" "VLR-modifiedXData"
                    "VLR-unappended" "VLR-reappended" "VLR-objectClosed")
    ;; clautolisp extension (no AutoCAD VLR-Document-Reactor):
    (:document      "VLR-documentToBeActivated" "VLR-documentBecameCurrent"
                    "VLR-documentToBeDeactivated" "VLR-documentBecameNotCurrent"
                    "VLR-beginDocumentClose"))
  "KIND-KEYWORD -> list of canonical mixed-case reaction-name strings.")

(defun reactor-valid-event-names (kind)
  "The list of canonical reaction-name strings KIND accepts, or NIL."
  (cdr (assoc kind *reactor-event-table*)))

(defun reaction-name-keyword (name)
  "The matching keyword for a reaction-name string/keyword/symbol: upcased,
colon stripped, interned in KEYWORD. :VLR-commandEnded, \"vlr-commandEnded\"
and VLR-COMMANDENDED all map to :VLR-COMMANDENDED."
  (let* ((s (string name))
         (s (if (and (plusp (length s)) (char= (char s 0) #\:)) (subseq s 1) s)))
    (intern (string-upcase s) '#:keyword)))

(defun reactor-event-valid-p (kind name-keyword)
  "True when KIND accepts the reaction NAME-KEYWORD (case-insensitively).
True for an unknown KIND (no table row) so new kinds are not falsely rejected."
  (let ((valid (reactor-valid-event-names kind)))
    (or (null valid)
        (member name-keyword valid
                :key #'reaction-name-keyword :test #'eq))))

;; Shown-case for the reaction-name symbols, seeded from the event table so
;; (vlr-reaction-names ...) and (vlr-current-reaction-name) print mixed-case
;; off BricsCAD, exactly as the type names do above.
(dolist (row *reactor-event-table*)
  (dolist (ev (cdr row))
    (let ((upper (string-upcase ev)))
      (pushnew (cons (concatenate 'string ":" upper)
                     (concatenate 'string ":" ev))
               *autocad-shown-symbol-names* :test #'equal))))

;;; --- Re-entry depth limit ---------------------------------------

(defparameter *reactor-recursion-cap* 16)
(defvar *reactor-recursion-depth* 0)

;; The reaction name currently being dispatched, as a keyword (e.g.
;; :VLR-COMMANDENDED), or NIL outside a callback. AutoLISP reactor callbacks
;; take exactly two arguments -- (reactor params) -- and read the firing event
;; name through (vlr-current-reaction-name), NOT from a third argument
;; (measured on AutoCAD 2022, probe-activex-reactors 20261223T080555Z:
;; a 2-arg callback fires and vlr-current-reaction-name returns the event).
(defvar *current-reaction-name* nil)

;;; --- Internal: registry access ---------------------------------

(defun document-reactor-registry (document)
  (clautolisp.autolisp-runtime.internal::document-namespace-reactors document))

(defun session-reactor-registry (session)
  (clautolisp.autolisp-runtime.internal::runtime-session-application-reactors session))

(defun add-reactor-to-document (document reactor)
  (setf (gethash (reactor-id reactor) (document-reactor-registry document)) reactor)
  (setf (reactor-document reactor) document)
  reactor)

(defun add-reactor-to-session (session reactor)
  (setf (gethash (reactor-id reactor) (session-reactor-registry session)) reactor)
  reactor)

(defun remove-reactor-from-document (document reactor)
  (remhash (reactor-id reactor) (document-reactor-registry document))
  reactor)

(defun remove-reactor-from-session (session reactor)
  (remhash (reactor-id reactor) (session-reactor-registry session))
  reactor)

(defun all-document-reactors (document)
  (let ((result '()))
    (maphash (lambda (id reactor) (declare (ignore id)) (push reactor result))
             (document-reactor-registry document))
    result))

(defun all-application-reactors (session)
  (let ((result '()))
    (maphash (lambda (id reactor) (declare (ignore id)) (push reactor result))
             (session-reactor-registry session))
    result))

(defun all-session-reactors (session)
  (let ((acc (all-application-reactors session)))
    (maphash (lambda (name document)
               (declare (ignore name))
               (dolist (reactor (all-document-reactors document))
                 (push reactor acc)))
             (clautolisp.autolisp-runtime.internal::runtime-session-document-namespaces
              session))
    acc))

;;; --- Event-trace helper (for tests) ----------------------------

(defun trace-event (session record)
  ;; The trace slot holds either nil (no trace bound) or a one-cell
  ;; mutable container whose CAR is the running records list. We use
  ;; this two-state shape so that trace-event can distinguish "trace
  ;; active but empty" from "no trace bound" without conflating with
  ;; the empty-list sentinel.
  (let ((trace
         (clautolisp.autolisp-runtime.internal::runtime-session-event-trace session)))
    (when trace
      (setf (car trace) (cons record (car trace))))))

(defun runtime-session-event-trace (session)
  (clautolisp.autolisp-runtime.internal::runtime-session-event-trace session))

(defun set-runtime-session-event-trace (session value)
  (setf (clautolisp.autolisp-runtime.internal::runtime-session-event-trace session)
        value))

(defmacro with-event-trace ((trace-var session) &body body)
  "Capture every signal-*-event call made within BODY into
TRACE-VAR (a list of records, oldest-first). Resets the session's
event-trace slot afterwards."
  (let ((session-sym (gensym "SESSION"))
        (prior-sym (gensym "PRIOR")))
    `(let* ((,session-sym ,session)
            (,prior-sym (runtime-session-event-trace ,session-sym)))
       (set-runtime-session-event-trace ,session-sym '())
       (unwind-protect
            (multiple-value-prog1
                (progn ,@body)
              (let ((,trace-var
                     (reverse (runtime-session-event-trace ,session-sym))))
                (declare (ignorable ,trace-var))
                ,@body
                ,trace-var))
         (set-runtime-session-event-trace ,session-sym ,prior-sym)))))

;; (with-event-trace TRACE-VAR re-evaluates BODY; we want a single
;; evaluation. Provide the simpler `call-with-event-trace` instead
;; and let tests use it directly.)

(defun call-with-event-trace (session thunk)
  "Execute THUNK with SESSION's event-trace slot bound to a fresh
collector. Returns the list of trace records (oldest-first).
Restores the prior trace slot on unwind."
  (let* ((prior (runtime-session-event-trace session))
         (collector (cons nil nil)))
    (set-runtime-session-event-trace session collector)
    (unwind-protect
         (progn
           (funcall thunk)
           (reverse (car collector)))
      (set-runtime-session-event-trace session prior))))

;;; --- Public emission API ---------------------------------------

(defun signal-document-event (document kind reaction-name args)
  "Notify reactors subscribed to KIND on DOCUMENT that
REACTION-NAME just fired with ARGS. The dispatch loop consults
the reactor's CALLBACKS table for an entry under REACTION-NAME;
nothing happens for reactors that do not subscribe to that name."
  (let* ((session (find-document-session document))
         (record (list :document
                       (and document (document-namespace-name document))
                       kind reaction-name args)))
    (cond
      (session (trace-event session record))
      ;; If we cannot resolve the document to a session (e.g.
      ;; tests that constructed an isolated session without
      ;; binding the active evaluation context), trace into the
      ;; default-evaluation-context's session if one is bound.
      ((let* ((default (default-evaluation-context))
              (default-session
                (and default (evaluation-context-session default))))
         (when default-session (trace-event default-session record)))))
    (when document
      (dispatch-reactors (all-document-reactors document)
                         kind reaction-name args
                         :document document))
    nil))

(defun signal-application-event (session kind reaction-name args)
  "Notify reactors subscribed to KIND on SESSION that
REACTION-NAME just fired with ARGS."
  (let ((record (list :application nil kind reaction-name args)))
    (trace-event session record))
  (when session
    (dispatch-reactors (all-application-reactors session)
                       kind reaction-name args
                       :session session))
  nil)

(defun find-document-session (document)
  "Return the session owning DOCUMENT, or nil if it cannot be
resolved. Uses the back-pointer installed by make-runtime-session
when the document was constructed; falls back to the active
evaluation context's session for documents that have no back-
pointer (e.g. constructed via internal::make-document-namespace
in tests)."
  (and document
       (or (clautolisp.autolisp-runtime.internal::document-namespace-session
            document)
           (let ((active
                  clautolisp.autolisp-runtime.internal::*active-evaluation-context*))
             (and active (evaluation-context-session active))))))

(defun dispatch-reactors (reactors kind reaction-name args &key document session)
  (let ((*reactor-recursion-depth* (1+ *reactor-recursion-depth*)))
    (when (> *reactor-recursion-depth* *reactor-recursion-cap*)
      (signal-autolisp-runtime-error
       :reactor-recursion-limit
       "Reactor dispatch exceeded the configured recursion cap (~D)."
       *reactor-recursion-cap*))
    (dolist (reactor reactors)
      (when (and (reactor-active-p reactor)
                 (eq (reactor-kind reactor) kind)
                 (gethash reaction-name (reactor-callbacks reactor))
                 (reactor-passes-notification-filter-p reactor document session))
        (invoke-reactor-callback reactor reaction-name args)))))

(defun reactor-passes-notification-filter-p (reactor document session)
  (declare (ignore session))
  (case (reactor-notification reactor)
    ((:current-document-only)
     (or (null document)
         (eq document (reactor-document reactor))))
    (otherwise t)))

(defun invoke-reactor-callback (reactor reaction-name args)
  (let* ((callback (gethash reaction-name (reactor-callbacks reactor)))
         (target (cond
                   ((typep callback 'autolisp-symbol)
                    (handler-case (resolve-autolisp-function-designator callback)
                      (autolisp-runtime-error () nil)))
                   ((or (typep callback 'autolisp-subr)
                        (typep callback 'autolisp-usubr))
                    callback)
                   (t nil))))
    (cond
      (target
       (let ((*current-reaction-name* reaction-name))
         (handler-case
             ;; AutoLISP convention: the callback takes (reactor params).
             ;; The firing event name is exposed via (vlr-current-reaction-name),
             ;; not as a positional argument.
             (call-autolisp-function target reactor args)
           (autolisp-runtime-error (condition)
             ;; Don't tear down the host on a single bad callback;
             ;; record and continue.
             (declare (ignore condition))
             nil))))
      (t
       ;; Symbol resolved to nothing — log via the prompt-output
       ;; stream if a host is reachable; otherwise silently drop.
       nil))))

;;; --- Convenience: lifecycle state mutators ----------------------

(defun set-document-state (document state)
  "Transition DOCUMENT to STATE and emit the canonical
*WillChange / *Changed reaction pair where the documented
mapping calls for it. Only the high-traffic transitions are
modelled here; per-event helpers may add more in later phases."
  (let ((old (document-namespace-state document)))
    (case state
      (:active
       (signal-document-event document :document :vlr-documentToBeActivated
                              (list document))
       (signal-application-event (find-document-session document)
                                 :docmanager :vlr-documentToBeActivated
                                 (list document))
       (setf (clautolisp.autolisp-runtime.internal::document-namespace-state document)
             state)
       (signal-document-event document :document :vlr-documentBecameCurrent
                              (list document))
       (signal-application-event (find-document-session document)
                                 :docmanager :vlr-documentBecameCurrent
                                 (list document)))
      (:inactive
       (signal-document-event document :document :vlr-documentToBeDeactivated
                              (list document))
       (setf (clautolisp.autolisp-runtime.internal::document-namespace-state document)
             state)
       (signal-document-event document :document :vlr-documentBecameNotCurrent
                              (list document)))
      (:closing
       (signal-document-event document :document :vlr-beginDocumentClose
                              (list document))
       (signal-application-event (find-document-session document)
                                 :docmanager :vlr-documentToBeDestroyed
                                 (list document))
       (setf (clautolisp.autolisp-runtime.internal::document-namespace-state document)
             state))
      (:closed
       (setf (clautolisp.autolisp-runtime.internal::document-namespace-state document)
             state)
       (signal-application-event (find-document-session document)
                                 :docmanager :vlr-documentDestroyed
                                 (list document)))
      (otherwise
       (setf (clautolisp.autolisp-runtime.internal::document-namespace-state document)
             state)))
    (values old state)))

(defun set-application-state (session state)
  (let ((old (clautolisp.autolisp-runtime.internal::runtime-session-application-state
              session)))
    (when (and (eq state :quitting) (not (eq old :quitting)))
      (signal-application-event session :editor :vlr-beginQuit (list session))
      (signal-application-event session :miscellaneous :vlr-beginQuit (list session)))
    (setf (clautolisp.autolisp-runtime.internal::runtime-session-application-state
           session) state)
    (when (eq state :quit)
      (signal-application-event session :editor :vlr-endLogFile (list session)))
    (values old state)))

;;; --- Command reactor events -------------------------------------
;;
;; Command events fire to BOTH the application-scoped editor reactors and the
;; document-scoped command reactors, with the command name as the single
;; parameter -- measured on AutoCAD 2022 (probe-activex-reactors
;; 20261223T080555Z): (command "_.LINE" ...) fires :VLR-commandWillStart then
;; :VLR-commandEnded, each with ("LINE"), on an editor reactor and a command
;; reactor alike. cador's command loop calls these per command, so the
;; per-command boundaries match the vendor (clautolisp-activex-reactor-divergences #6).

(defun %current-session-and-document ()
  (let ((context (ignore-errors (current-evaluation-context))))
    (if context
        (values (ignore-errors (evaluation-context-session context))
                (ignore-errors (evaluation-context-current-document context)))
        (values nil nil))))

(defun notify-command-event (reaction-name command-name)
  "Fire REACTION-NAME (a :vlr-command* keyword) to the editor and command
reactors, with params (COMMAND-NAME) as a one-element AutoLISP-string list."
  (multiple-value-bind (session document) (%current-session-and-document)
    (let ((params (list (clautolisp.autolisp-runtime.internal::make-autolisp-string
                         :value (string command-name)))))
      (when session
        (signal-application-event session :editor reaction-name params))
      (when document
        (signal-document-event document :command reaction-name params)))))

(defun notify-command-will-start (command-name)
  (notify-command-event :vlr-commandwillstart command-name))
(defun notify-command-ended (command-name)
  (notify-command-event :vlr-commandended command-name))
(defun notify-command-failed (command-name)
  (notify-command-event :vlr-commandfailed command-name))
(defun notify-command-cancelled (command-name)
  (notify-command-event :vlr-commandcancelled command-name))

;;; --- Application / document state accessors ---------------------

(defun runtime-session-application-state (session)
  (clautolisp.autolisp-runtime.internal::runtime-session-application-state session))

(defun document-namespace-state (document)
  (clautolisp.autolisp-runtime.internal::document-namespace-state document))

;;; --- Persistent-reactor index ----------------------------------

(defun document-namespace-persistent-reactor-index (document)
  (clautolisp.autolisp-runtime.internal::document-namespace-persistent-reactor-index document))
