(in-package #:clautolisp.cador)

;;;; cador data carriers and the cador class.
;;;;
;;;; Phase 9 introduced these structures; Phase 17a extracted the
;;;; *drawing-resident* carriers — ENTITY-HANDLE, SYMBOL-TABLE-RECORD,
;;;; DICTIONARY, SYSVAR-CELL — and the drawing database itself into
;;;; clautolisp.drawing. They are imported back here (and re-exported
;;;; from this package) so older callers and tests are unaffected.
;;;;
;;;; What remains in this file are the *session / host* carriers that
;;;; are not part of a drawing — PICKSET and CADOR-COM-OBJECT — and the
;;;; CADOR class (once MOCK-HOST). cador now holds an ACTIVE-DRAWING and delegates
;;;; its entity / table / sysvar surface to it; the historical
;;;; accessors (cador-entities, cador-tables, cador-sysvars,
;;;; cador-creation-order, cador-next-handle-counter,
;;;; cador-named-object-dictionary) are preserved below as thin
;;;; functions that forward to the active drawing.

;;; --- Selection set (session state) ------------------------------

(defstruct pickset
  "Bag of entity-handles preserving insertion order."
  (id      (gensym "SS-") :type t)
  (members nil :type list))

;;; --- COM object (session state) ---------------------------------

(defstruct cador-com-object
  "In-memory COM-object record for cador. PROGID is the
ProgID string the object was created from. PROPERTIES is a
case-insensitive hash-table from name string to current value
(populated initially from the *com-progids* template, mutated by
vlax-put-property). METHODS is a case-insensitive hash-table from
name string to a (lambda (host object args) -> value) closure
that implements the method. RELEASED-P is set by
vlax-release-object."
  (id          (gensym "COM-") :type t)
  (progid      "" :type string)
  (properties  (make-hash-table :test #'equalp))
  (methods     (make-hash-table :test #'equalp))
  (released-p  nil :type boolean)
  ;; When this COM object is the ActiveX wrapper of a drawing entity
  ;; (vlax-ename->vla-object), BACKING-ENAME is that entity's hex-handle
  ;; string; NIL for ordinary application/document/collection objects.
  (backing-ename nil)
  ;; When this COM object is an ActiveX collection (Documents, ModelSpace,
  ;; …), COLLECTION-P is T and COLLECTION-MEMBERS is the ordered list of
  ;; its member VLA-objects, iterated by vlax-for / vlax-map-collection.
  (collection-p nil)
  (collection-members '())
  ;; Live collections are backed by the drawing database instead of a
  ;; static member list: COLLECTION-KIND is NIL (static), :BLOCKS
  ;; (the document's block-definition collection), :LAYERS (the layer
  ;; table), or (:BLOCK-ENTITIES . NAME) (the entities owned by block
  ;; NAME — *Model_Space / *Paper_Space / a user block). Their members
  ;; and Count are recomputed from the drawing on each access, so
  ;; entmake / DXF loads / Add / Delete are always reflected.
  (collection-kind nil)
  ;; The document this object belongs to (a document KEY), :APPLICATION for
  ;; the application-level objects (Application, Documents, Preferences), or
  ;; NIL before registration. Every access to the object runs with that
  ;; document's drawing current (multi-document slice 5).
  (document-key nil))

;;; --- cador ---------------------------------------------------

;;; --- the template a new drawing is created from --------------------
;;;
;;; The names live HERE, in the earliest file that needs them, because the
;;; startup document below is built in an :initform -- before any sysvar table
;;; exists, so before user code could setvar anything. sysvars.lisp (which loads
;;; later) reuses these constants; one definition, not the same string twice.
;;;
;;; Two knobs, one meaning (pjb, 2026-09-26 -- "il doit y avoir une sysvar pour
;;; specifier un template non?"):
;;;   * the SYSVAR governs documents opened during the session;
;;;   * the ENVIRONMENT VARIABLE of the same name governs the STARTUP document,
;;;     which is created before a session can run at all.
;;; Both empty means what clautolisp has always done: an empty drawing.

(defparameter +new-drawing-template-sysvar+ "CLAUTOLISPNEWDRAWINGTEMPLATE"
  "Name of the clautolisp new-drawing-template system / environment variable:
the drawing a NEW document is created from. Empty (the default) keeps a new
document empty.")

(defparameter +templatepath-sysvar+ "TEMPLATEPATH"
  "Name of BricsCAD's Templates-FOLDER system variable, used to resolve a
relative CLAUTOLISPNEWDRAWINGTEMPLATE.")

(defun %environment-template-pathname ()
  "The template named by $CLAUTOLISPNEWDRAWINGTEMPLATE, resolved against
$TEMPLATEPATH when relative, or NIL when unset or unreadable. Used for the
STARTUP document only; a warning here would precede any output the user asked
for, so an unreadable value is silently an empty drawing and the session's first
document creation reports it."
  (let ((name (uiop:getenv +new-drawing-template-sysvar+)))
    (when (and name (plusp (length (string-trim '(#\Space #\Tab) name))))
      (let* ((name (string-trim '(#\Space #\Tab) name))
             (folder (uiop:getenv +templatepath-sysvar+))
             (candidates
               (remove nil
                       (list (when (and folder (plusp (length folder)))
                               (ignore-errors
                                (merge-pathnames
                                 name (uiop:ensure-directory-pathname folder))))
                             (ignore-errors (pathname name))))))
        (find-if (lambda (candidate) (ignore-errors (probe-file candidate)))
                 candidates)))))

(defun %startup-drawing (&optional (template (ignore-errors
                                              (%environment-template-pathname))))
  "The SEEDED startup document a product cador/cadtui/cadgui host opens with --
built when MAKE-CADOR is called with :SEED-DRAWING-P T (as the product does; see
MAKE-CADOR). From TEMPLATE -- by default whatever $CLAUTOLISPNEWDRAWINGTEMPLATE
names, when that is readable -- else the bundled standard template. Either way
MAKE-DRAWING-FROM-TEMPLATE is used, so the startup document starts empty of
entities yet carries a real drawing's structure, which a DWG round trip needs
(dwg-round-trip-loses-entities); the bare MAKE-DRAWING shell clautolisp
historically started with lost every entity on a DWG save. Only the nihil host
starts with an empty document now. TEMPLATE is an argument so the choice can be
tested without setting an environment variable."
  (if template
      (clautolisp.drawing:make-drawing-from-template :name "Drawing1.dwg"
                                                     :template template)
      (clautolisp.drawing:make-drawing-from-template :name "Drawing1.dwg")))

(defclass cador (host)
  ((active-drawing           :initform (clautolisp.drawing:make-drawing :name "Drawing1.dwg")
                             :accessor cador-active-drawing
                             :documentation "The drawing the host's
AutoLISP entity / table / sysvar surface currently operates on. A
CLAUTOLISP.DRAWING:DRAWING. Phase 17a holds exactly one; Phase 17f
will grow a set of open drawings with this as the active pointer.")
   (vla-objects              :initform (make-hash-table :test #'eq)
                             :reader   cador-vla-objects)
   (session-command-aliases  :initform :specified
                             :accessor cador-session-command-aliases
                             :documentation "The keyboard command
aliases CLAL-LOAD-PGP installed in this session, or :SPECIFIED for the
specified table of the session's locale and product (command-aliases.lisp).")
   (prompt-stream            :initform nil
                             :accessor cador-prompt-stream
                             :documentation "Optional input stream
that getstring / getreal / getpoint / etc. consume in headless
mode. Set by tests and the CLI's --mock-input flag.")
   (prompt-output            :initform (make-string-output-stream)
                             :accessor cador-prompt-output
                             :documentation "Sink that the prompt
builtin and the get* prompts write to. Tests inspect it.")
   (command-log              :initform '()
                             :accessor cador-command-log
                             :documentation "Reverse-order list of
recorded (command ...) token sequences — each element is the
normalized token-string list one HOST-COMMAND call received. Every
call is recorded (and echoed to PROMPT-OUTPUT per CMDECHO); the
model-only drawing commands the engine knows (LINE, CIRCLE, TEXT,
DONUT, SOLID — see command-api.lisp) are additionally EXECUTED
against the drawing. Read oldest-first through HOST-COMMAND-LOG /
the CLAL-COMMAND-LOG extension.")
   (display-log              :initform '()
                             :accessor cador-display-log
                             :documentation "Reverse-order list of
recorded transient-graphics calls (grdraw / grtext / grvecs /
grclear / redraw). Tests inspect this; production code does not.")
   (com-objects              :initform (make-hash-table :test #'equal)
                             :reader   cador-com-objects
                             :documentation "Hash-table mapping a
unique COM-object id (string) to a CADOR-COM-OBJECT struct. The
AutoLISP-visible VLA-object wraps that id.")
   (next-com-counter         :initform 0
                             :accessor cador-next-com-counter
                             :documentation "Allocator state for
COM-object ids.")
   (acad-application-id      :initform nil
                             :accessor cador-acad-application-id
                             :documentation "COM-object id of the
singleton AutoCAD.Application returned by (vlax-get-acad-object),
or NIL before the first call. Lazily created together with its
ActiveDocument so the vla-get-activedocument chain resolves.")
   (pending-input            :initform '()
                             :accessor cador-pending-input
                             :documentation "The COMMAND tokens a LISP
command (registered with vlax-add-cmd) has not consumed yet: its get*,
entsel and ssget calls take their input from here first, as the vendors
feed a LISP command the rest of the (command ...) arguments.")
   (registered-commands      :initform '()
                             :accessor cador-registered-commands
                             :documentation "Reverse-order list of
(global-name local-name . function) registered by vlax-add-cmd, and the
queue fed by vlax-queueexpr. Headless has no interactive command line, so
this records registrations/queued expressions for introspection.")
   (document-sessions        :initform (make-hash-table :test #'equal)
                             :reader   cador-document-sessions
                             :documentation "Document KEY -> DOC-SESSION: the
per-document session state (picksets, pickfirst, iterators, initget, ldata,
open entmake runs, the ename cache, the COM identity maps). Multi-document
slice 2: they were host-global, shared by every drawing.")
   (document-com-ids         :initform (make-hash-table :test #'equal)
                             :reader   cador-document-com-ids
                             :documentation "Document KEY -> COM id of its
AutoCAD.Document object (identity-stable, one per open document).")
   (untitled-counter         :initform 1
                             :accessor cador-untitled-counter
                             :documentation "The number of the last untitled
drawing name handed out (Drawing1.dwg is the startup drawing's): AutoCAD numbers
them for the whole session, so the next NEW after Drawing1 is Drawing2 even once
Drawing1 has been saved under another name.")
   (documents                :initform '()
                             :accessor cador-documents
                             :documentation "Open documents as an ORDERED
alist (KEY . DRAWING), KEY a string. cador-2 slice 1: the host holds a SET of
open drawings; ACTIVE-DRAWING stays the pointer to the current one and every
delegation shim reads it, so single-document behaviour is unchanged. Seeded by
INITIALIZE-INSTANCE :after with the initial ACTIVE-DRAWING as the first (and
current) document. Managed through HOST-OPEN/CLOSE/ACTIVATE-DOCUMENT.")
   (active-document-key      :initform nil
                             :accessor cador-active-document-key
                             :documentation "The KEY (in DOCUMENTS) of the
current document — the one ACTIVE-DRAWING points at. HOST-ACTIVATE-DOCUMENT
swaps both together.")
   (exit-requested           :initform nil
                             :accessor cador-exit-requested
                             :documentation "NIL, or the SAVE disposition
(:nosave / :save / :prompt) of a pending HOST-REQUEST-EXIT — set by the default
HOST-REQUEST-EXIT method so batch / headless hosts can observe that QUIT / EXIT
fired without the process terminating. Interactive hosts additionally act on it
through CADOR-EXIT-HOOK / *CADOR-EXIT-HOOK*.")
   (exit-hook                :initform nil
                             :accessor cador-exit-hook
                             :documentation "NIL, or a function (HOST SAVE) an
interactive host installs so HOST-REQUEST-EXIT performs the termination it is
asked for (e.g. post a quit to the UI thread). Preferred over the *CADOR-EXIT-HOOK*
special because, living on the SHARED host object, it is seen reliably from every
document thread (a thread-local special binding would not be)."))
  (:default-initargs :name "cador")
  (:documentation "In-memory deterministic CAD-database substitute
backend for clautolisp. Holds an active CLAUTOLISP.DRAWING:DRAWING
(the drawing database) plus the session-level state — picksets,
COM objects, prompt streams, transient-graphics log, iterators —
that is not part of a drawing."))

;;; --- Per-document session state (multi-document slice 2) ---------
;;;
;;; What AutoCAD keeps per document besides the drawing database: the
;;; selection sets and the pickfirst set, the tblnext / dictnext iterators,
;;; the pending INITGET, the vlax-ldata, the open entmake runs (complex entity,
;;; block definition), the ename identity cache and the COM identity maps.
;;; The accessors keep their names and read the ACTIVE document's record, so
;;; every caller follows the current document unchanged.

(defstruct doc-session
  (read-only nil)
  (picksets (make-hash-table :test #'eq))
  (pickfirst nil)
  ;; The PREVIOUS selection set -- the most recent set ssget / command selection
  ;; built, returned by (ssget "_P"). A PICKSET or NIL. Not consumed on read.
  (previous-pickset nil)
  ;; The entity most recently picked by an interactive HOST-ENTSEL -- the GUI
  ;; selection highlight reads it. NIL when nothing is picked.
  (last-pick nil)
  ;; The pick tolerance (drawing units) a GUI click may lie from an object's
  ;; outline -- the shell sets it to PICKBOX-pixels * world-units-per-pixel for
  ;; this document's current view scale. NIL means "no shell": fall back to the
  ;; exact *PICK-TOLERANCE*, so a driven/headless pick is unchanged. Per
  ;; document because the view scale (zoom) is per window.
  (pick-tolerance nil)
  (tblnext-iterators (make-hash-table :test #'eq))
  (dictnext-iterators (make-hash-table :test #'equal))
  (pending-initget nil)
  (live-collection-ids (make-hash-table :test #'equalp))
  (entity-vla-map (make-hash-table :test #'equal))
  (ldata-store (make-hash-table :test #'equal))
  (open-complex-handle nil)
  (open-block-definition nil)
  ;; command-block-editor.lisp: the BEDIT / REFEDIT edit session, or NIL.
  ;; (NAME SNAPSHOT) -- NAME is the block being edited, SNAPSHOT the data
  ;; lists of its members at BEDIT time (for BCLOSE Discard).
  (block-edit-session nil)
  ;; command-dynamic-block.lisp: block name -> dynamic-block descriptor
  ;; (a plist :parameters / :actions / :effective-name). A block with a
  ;; descriptor is a dynamic block (vlax IsDynamicBlock); an anonymous *U
  ;; representation's :effective-name is its dynamic parent.
  (dynamic-blocks (make-hash-table :test #'equalp))
  ;; command-api.lisp -LAYER stAte: named layer-state snapshots. NAME -> an alist
  ;; (LAYER-NAME . ((GROUP . VALUE) ...)) of each layer record's restorable groups
  ;; captured at Save time; -LAYER stAte Restore applies them back.
  (layer-states (make-hash-table :test #'equalp))
  ;; command-dimension.lisp: dimension associativity (deferred-cadgui-dimension-
  ;; associativity). DIMENSION-HANDLE -> (:kind KIND :defining (DEFINING-HANDLE ...)),
  ;; recorded at creation when DIMASSOC = 2, so DIMREGEN recomputes a dimension from its
  ;; live defining geometry rather than its own stored defpoints. Session-scoped (not yet
  ;; persisted to DWG as an AcDbDimAssoc object).
  (dimension-associations (make-hash-table :test #'equalp))
  ;; command-layout.lisp: the drawing's layouts, an ordered list of plists
  ;; (:name NAME :tab-order N :block BLOCK-NAME). NIL until a LAYOUT command
  ;; populates it, so a drawing that never touches LAYOUT keeps the historical
  ;; Model + Layout1 defaults (see %layout-records).
  (layouts nil)
  ;; command-layout.lisp MSPACE / PSPACE: when a paper-space layout is current
  ;; (TILEMODE 0), T means paper space is the active space (PSPACE, CVPORT 1) and
  ;; NIL means model space is active through a floating viewport (MSPACE). Ignored
  ;; when TILEMODE is 1 (the Model tab). Defaults to T so entering a layout starts
  ;; in paper space, matching the measured CVPORT-1 default.
  (paper-space-active t)
  ;; command-layout.lisp MVIEW: the next AcDbViewport number (group 69) to assign to a
  ;; floating viewport created in a layout. A fresh layout already holds the paper sheet
  ;; (viewport 1) and one auto-created floating viewport (viewport 2); an MVIEW-created
  ;; viewport therefore takes the next number, 3. Measured on BricsCAD V26 (thalassa
  ;; probe 2026-12-23): MVIEW on a fresh Layout1 produced viewport 69=3.
  (next-floating-viewport-id 3)
  (ename-cache (make-hash-table :test #'equal))
  (ename-cache-drawing nil)
  ;; D1 §10: how many times the document's lock is held (a checked no-op).
  (lock-count 0)
  ;; The shape files LOAD (the command) loaded into this drawing.
  (shape-files '())
  ;; The tiled (model space) viewports, the current one first: a list of
  ;; (ID LLX LLY URX URY). NIL until first asked: viewports.lisp.
  (model-viewports nil)
  ;; -VPORTS Toggle: the layout the first Toggle maximised, or NIL.
  (viewport-toggle nil)
  ;; -VPORTS Save / Restore: name -> the saved layout, (vports) order.
  (viewport-configurations (make-hash-table :test #'equalp))
  ;; command-log.lisp: the document's LOGFILENAME (kept until LOGFILEPATH
  ;; changes) and its open log stream, or NIL.
  (log-name nil)
  (log-stream nil)
  ;; (DRAWING . name -> handle): the BLOCK entity handles of the blocks whose
  ;; header carries none (*Model_Space ...), for that drawing (entity-api).
  (block-entity-handles nil)
  ;; (DRAWING . owner handle -> its extension dictionary's handle): the
  ;; measured ones a fresh drawing has (dictionary-api).
  (extension-dictionaries nil)
  ;; undo.lisp: the document's undo history (an UNDO-STATE), made on first use.
  (undo nil))

(defun cador-document-session (host &optional (key (cador-active-document-key host)))
  "The DOC-SESSION of document KEY (default: the current one), made on first use."
  (let ((table (cador-document-sessions host))
        (key (or key "")))
    (or (gethash key table)
        (setf (gethash key table) (make-doc-session)))))

(defmacro %define-document-session-accessor (name slot)
  `(progn
     (defun ,name (host) (,slot (cador-document-session host)))
     (defun (setf ,name) (new host) (setf (,slot (cador-document-session host)) new))))

(%define-document-session-accessor cador-picksets doc-session-picksets)
(%define-document-session-accessor cador-pickfirst doc-session-pickfirst)
(%define-document-session-accessor cador-previous-pickset doc-session-previous-pickset)
(%define-document-session-accessor cador-last-pick doc-session-last-pick)
(%define-document-session-accessor cador-pick-tolerance doc-session-pick-tolerance)

(defun set-cador-pick-tolerance (host key tolerance)
  "Set the pick tolerance (drawing units, or NIL for the exact headless value)
of document KEY. Keyed -- unlike (setf CADOR-PICK-TOLERANCE), which targets the
ACTIVE document -- so it is safe to call from a thread on which KEY is not the
active document: the cadgui shell runs on its driver thread and sets the
tolerance from the view scale for the document it is about to feed a pick to,
whose own context thread performs the pick later."
  (setf (doc-session-pick-tolerance (cador-document-session host key)) tolerance))
(%define-document-session-accessor cador-tblnext-iterators doc-session-tblnext-iterators)
(%define-document-session-accessor cador-dictnext-iterators doc-session-dictnext-iterators)
(%define-document-session-accessor cador-pending-initget doc-session-pending-initget)
(%define-document-session-accessor cador-live-collection-ids doc-session-live-collection-ids)
(%define-document-session-accessor cador-entity-vla-map doc-session-entity-vla-map)
(%define-document-session-accessor cador-ldata-store doc-session-ldata-store)
(%define-document-session-accessor cador-layer-states doc-session-layer-states)
(%define-document-session-accessor cador-dimension-associations doc-session-dimension-associations)

(defvar *cador-object-modified-hook* nil
  "A function (HOST HANDLES) run after one or more objects are modified in place -- moved,
rotated, scaled, stretched, or entmod'd -- so associative dimensions can recompute without
an explicit DIMREGEN. HANDLES is a list of entity handle-ids. Bound by the dimension module
(command-dimension.lisp) at load; NIL when that module is absent, so the mutation sites stay
decoupled from it.")

(defvar *cador-deferred-modified-box* nil
  "When non-NIL, a one-element mutable box (list) whose car accumulates the handle-ids of
objects modified in place inside a WITH-DEFERRED-OBJECT-MODIFICATIONS region. The region
runs *cador-object-modified-hook* ONCE, on the de-duplicated set, AFTER the surrounding
mutation (a command or an entmod) has fully committed -- so a dimension's *D block rebuild
is a standalone post-commit operation and cannot corrupt the drawing mid-transform. NIL
outside any region, where cador-notify-objects-modified runs the hook synchronously (the
point-picking families, whose regen mutates in place and is safe either way).")

(defun cador-notify-objects-modified (host handles)
  "Note HANDLES -- a handle-id or list of them -- as objects modified in place, so
associative dimensions recompute. Inside a WITH-DEFERRED-OBJECT-MODIFICATIONS region the
handles are queued for the post-commit flush; otherwise *cador-object-modified-hook* (if
bound) runs synchronously. No-op when no handles are given."
  (let ((list (remove nil (if (listp handles) handles (list handles)))))
    (when list
      (if *cador-deferred-modified-box*
          (setf (car *cador-deferred-modified-box*)
                (nconc (car *cador-deferred-modified-box*) (copy-list list)))
          (when *cador-object-modified-hook*
            (funcall *cador-object-modified-hook* host list))))))

(defun cador-notify-entities-modified (host entities)
  "cador-notify-objects-modified for a list of ENTITY objects just modified in place (the
transform commands MOVE / ROTATE / SCALE / STRETCH / ALIGN / CHANGE / LENGTHEN), so
associative dimensions recompute."
  (cador-notify-objects-modified
   host (mapcar (lambda (e) (ignore-errors (clautolisp.drawing:entity-handle-id e))) entities)))

(defun cador-run-deferred-object-modifications (host thunk)
  "Call THUNK with object-modified notifications DEFERRED: every handle noted by
cador-notify-objects-modified during THUNK is collected, and *cador-object-modified-hook* is
run ONCE on the de-duplicated set AFTER THUNK returns and the deferral binding is gone -- so
the hook's own entity mutations (a dimension's *D block erase / re-add) run as a standalone
post-commit operation, never nested inside the surrounding transform / entmod. Re-entrant: a
nested call accumulates into the outer region's box and lets the outer region flush. Returns
THUNK's values."
  (if *cador-deferred-modified-box*
      (funcall thunk)                   ; nested region: the outer region owns the flush
      (let ((box (list nil)))
        (multiple-value-prog1
            (let ((*cador-deferred-modified-box* box))
              (funcall thunk))
          ;; Flush with the box binding already popped, so a notify emitted by the hook's
          ;; own regen is handled synchronously (and suppressed by the hook's re-entrancy
          ;; guard), not re-queued into a box nobody will drain.
          (let ((handles (remove-duplicates (car box) :test #'equal)))
            (when (and handles *cador-object-modified-hook*)
              (funcall *cador-object-modified-hook* host handles)))))))

(defmacro with-deferred-object-modifications ((host) &body body)
  "Run BODY with object-modified notifications deferred to a single post-commit flush.
See cador-run-deferred-object-modifications."
  `(cador-run-deferred-object-modifications ,host (lambda () ,@body)))

(%define-document-session-accessor cador-open-complex-handle doc-session-open-complex-handle)
(%define-document-session-accessor cador-open-block-definition doc-session-open-block-definition)
(%define-document-session-accessor cador-block-edit-session doc-session-block-edit-session)
(%define-document-session-accessor cador-dynamic-blocks doc-session-dynamic-blocks)
(%define-document-session-accessor cador-layouts doc-session-layouts)
(%define-document-session-accessor cador-paper-space-active doc-session-paper-space-active)
(%define-document-session-accessor cador-next-floating-viewport-id doc-session-next-floating-viewport-id)
(%define-document-session-accessor %cador-block-entity-handle-cell doc-session-block-entity-handles)
(%define-document-session-accessor %cador-extension-dictionary-cell doc-session-extension-dictionaries)
(%define-document-session-accessor cador-ename-cache doc-session-ename-cache)
(%define-document-session-accessor cador-ename-cache-drawing doc-session-ename-cache-drawing)
(%define-document-session-accessor %cador-lock-count doc-session-lock-count)
(%define-document-session-accessor cador-shape-files doc-session-shape-files)
(%define-document-session-accessor %cador-model-viewports doc-session-model-viewports)
(%define-document-session-accessor %cador-viewport-toggle doc-session-viewport-toggle)
(%define-document-session-accessor %cador-viewport-configurations doc-session-viewport-configurations)

;;; --- Layout table ------------------------------------------------
;;;
;;; The drawing's layouts are an ordered list of plists (:name NAME :tab-order N
;;; :block BLOCK-NAME) in the document session's LAYOUTS slot. It is NIL until a
;;; LAYOUT command populates it (command-layout.lisp); until then %layout-records
;;; returns the historical Model + Layout1 defaults, so a drawing that never runs
;;; LAYOUT behaves exactly as before. The readers in vlax-api / entity-api consult
;;; these helpers (defined here, loaded first, so both see them).

(defun %default-layout-records ()
  "The historical two-layout defaults: Model (tab 0, *Model_Space) and Layout1 (tab 1,
*Paper_Space)."
  (list (list :name "Model"   :tab-order 0 :block "*Model_Space")
        (list :name "Layout1" :tab-order 1 :block "*Paper_Space")))

(defun %layout-records (host)
  "The drawing's layout records (ordered plists (:name :tab-order :block)), defaulting to
%default-layout-records when the table is empty."
  (or (cador-layouts host) (%default-layout-records)))

(defun %layout-record-for-block (host block-name)
  "The layout record whose :block is BLOCK-NAME, or NIL."
  (and (stringp block-name)
       (find block-name (%layout-records host)
             :key (lambda (r) (getf r :block)) :test #'string-equal)))

(defun %layout-record-for-name (host name)
  "The layout record whose :name is NAME, or NIL."
  (and (stringp name)
       (find name (%layout-records host)
             :key (lambda (r) (getf r :name)) :test #'string-equal)))

(defun %paper-space-block-name-p (name)
  "True when NAME is a paper-space block record name: *Paper_Space or *Paper_Space<digits>."
  (and (stringp name)
       (let ((prefix "*Paper_Space"))
         (and (>= (length name) (length prefix))
              (string-equal (subseq name 0 (length prefix)) prefix)
              (every #'digit-char-p (subseq name (length prefix)))))))

(defun %layout-paper-records (host)
  "The drawing's PAPER layout records (every record whose :block is not *Model_Space),
sorted by :tab-order."
  (sort (remove "*Model_Space" (copy-list (%layout-records host))
                :key (lambda (r) (getf r :block)) :test #'string-equal)
        #'< :key (lambda (r) (or (getf r :tab-order) 0))))

(defun %next-paper-space-block-name (host)
  "A fresh paper-space block-record name not yet used by any layout record: *Paper_Space,
then *Paper_Space0, *Paper_Space1, ... (the vendors' naming)."
  (let ((used (mapcar (lambda (r) (getf r :block)) (%layout-records host))))
    (if (not (member "*Paper_Space" used :test #'string-equal))
        "*Paper_Space"
        (loop for n from 0
              for candidate = (format nil "*Paper_Space~D" n)
              unless (member candidate used :test #'string-equal)
                return candidate))))

(defun %next-layout-tab-order (host)
  "One past the highest :tab-order in the layout table (so a new layout goes last)."
  (1+ (reduce #'max (%layout-records host)
              :key (lambda (r) (or (getf r :tab-order) 0)) :initial-value 0)))

(defun %layout-ctab (host)
  "The current layout name (the CTAB system variable), defaulting to \"Model\"."
  (let ((cell (ignore-errors (cador-sysvar host "CTAB"))))
    (or (and cell (stringp (sysvar-cell-value cell)) (sysvar-cell-value cell))
        "Model")))

(defun %current-paper-space-block (host)
  "The current layout's paper-space block name when a paper-space layout is current
\(TILEMODE 0), else NIL. Unlike %current-space-block this ignores the PSPACE/MSPACE active
sub-state -- a layout's paper sheet (where MVIEW places floating viewports) exists whichever
space is active."
  (when (zerop (cador-tilemode host))
    (let ((record (%layout-record-for-name host (%layout-ctab host))))
      (when record
        (let ((block (getf record :block)))
          (and (stringp block)
               (not (string-equal block "*Model_Space"))
               block))))))

(defun %current-space-block (host)
  "The block new entities are created in for the current space, or NIL for model space.
When a paper-space layout is current (TILEMODE 0) and paper space is the active space
(PSPACE), new entities go into that layout's paper-space block; in every other case -- the
Model tab, or model space active through a floating viewport (MSPACE) -- the answer is NIL
(model space). This is the active-space re-targeting MSPACE / PSPACE rely on."
  (when (and (zerop (cador-tilemode host))
             (cador-paper-space-active host))
    (%current-paper-space-block host)))

;;; --- Active-drawing delegation ----------------------------------
;;;
;;; Before Phase 17a these were slots on MOCK-HOST, now CADOR. They now forward
;;; to the active drawing so every existing caller (entity-api,
;;; table-api, sysvar-api, api, and the test suite) keeps working
;;; unchanged. The names are deliberately preserved.

(defun cador-entities (host)
  "The active drawing's entity table (hex-handle string -> ENTITY-HANDLE)."
  (drawing-entities (cador-active-drawing host)))

(defun cador-tables (host)
  "The active drawing's symbol tables (kind keyword -> name -> record)."
  (drawing-tables (cador-active-drawing host)))

(defun cador-sysvars (host)
  "The active drawing's header variables (name string -> SYSVAR-CELL)."
  (drawing-header-variables (cador-active-drawing host)))

(defun cador-creation-order (host)
  "The active drawing's reverse-order handle list."
  (drawing-creation-order (cador-active-drawing host)))

(defun (setf cador-creation-order) (new host)
  (setf (drawing-creation-order (cador-active-drawing host)) new))

(defun cador-next-handle-counter (host)
  "The active drawing's handle allocator state (HANDSEED)."
  (drawing-handle-seed (cador-active-drawing host)))

(defun (setf cador-next-handle-counter) (new host)
  (setf (drawing-handle-seed (cador-active-drawing host)) new))

(defun cador-named-object-dictionary (host)
  "The active drawing's root named-object dictionary."
  (drawing-named-object-dictionary (cador-active-drawing host)))

(defun (setf cador-named-object-dictionary) (new host)
  (setf (drawing-named-object-dictionary (cador-active-drawing host)) new))

(defvar *cador-command-nesting* 0
  "How many engine commands are running: a command run from inside another
(a LISP command's own COMMAND calls) is part of the outer command's undo
step, so only nesting 0 records one (undo.lisp).")

(defvar *cador-in-lisp-command* nil
  "True while COMMAND runs a LISP command registered with vlax-add-cmd:
CMDACTIVE reads 1 then (bricscad-dialect-sysvar-parity, Phase 3).")
