(in-package #:clautolisp.autolisp-host)

;;;; Host Abstraction Layer (HAL).
;;;;
;;;; Phase 8 of the implementation roadmap (see
;;;; clautolisp/documentation/implementation-roadmap.org).
;;;;
;;;; The HAL decouples *what* AutoLISP host-facing builtins do from
;;;; *where* their effects land. Each operation is defined as a
;;;; generic function on a single `host` object; backends supply
;;;; methods.
;;;;
;;;; Three backends are planned:
;;;;
;;;;   - NullHost  (this file) — every operation signals a structured
;;;;                              :host-not-supported runtime error.
;;;;                              Default for programs that exercise
;;;;                              only the language-level surface.
;;;;   - cador  (Phase 9)   — in-memory deterministic CAD
;;;;                              substrate.
;;;;   - LiveHost  (Phase 16)  — bridge to a live BricsCAD or
;;;;                              AutoCAD process.
;;;;
;;;; The dialect descriptor (clautolisp.autolisp-reader:autolisp-dialect)
;;;; controls language semantics and is *orthogonal* to the host
;;;; backend choice. A given runtime-session carries one of each.

(defclass host ()
  ((name :initarg :name
         :reader  host-name
         :initform "host"
         :type    string
         :documentation "Short identifying name printed in
diagnostics. Backends should override with a vendor-specific name."))
  (:documentation "Abstract base class for every clautolisp host
backend. Methods on `host` provide the AutoLISP host surface
(entities, selection sets, tables, sysvars, command dispatch,
graphics, interactive prompts). Subclasses are responsible for
specialising every method they support; the rest fall through to
the NULL-HOST default and signal :host-not-supported."))

(defun hostp (object)
  (typep object 'host))

;;; --- Standard helper for unsupported operations -------------------

(defun signal-host-not-supported (host operation)
  "Raise the standard runtime error for a host backend that does
not implement OPERATION: OPERATION-NOT-SUPPORTED-BY-THIS-HOST, code
:HOST-NOT-SUPPORTED -- a design boundary (D1 §15)."
  (signal-autolisp-runtime-error
   :host-not-supported
   "Host backend ~A does not support ~A."
   (host-name host)
   operation))

;;; The canonical raisers of the other three HOST-ERROR subclasses (D1 §15).
;;; Raise through these, not with a bare code, so the message stays uniform.

(defun signal-unavailable-in-headless (host operation)
  "OPERATION needs a display or a pointer HOST does not have in this
configuration: UNAVAILABLE-IN-HEADLESS-CONTEXT, code
:HOST-UNAVAILABLE-HEADLESS -- a design boundary, not a gap."
  (signal-autolisp-runtime-error
   :host-unavailable-headless
   "Host backend ~A cannot perform ~A without a display or pointer."
   (host-name host)
   operation))

(defun signal-not-yet-implemented (host operation)
  "OPERATION is a real gap HOST intends to fill:
OPERATION-NOT-YET-IMPLEMENTED, code :HOST-NOT-YET-IMPLEMENTED. A probe
marks it pending, not failing."
  (signal-autolisp-runtime-error
   :host-not-yet-implemented
   "Host backend ~A does not implement ~A yet."
   (host-name host)
   operation))

(defun signal-backend-error (host operation reason)
  "HOST's backend was asked correctly for OPERATION and refused or
failed, for REASON (a string or a condition): BACKEND-ERROR, code
:HOST-BACKEND-ERROR."
  (signal-autolisp-runtime-error
   :host-backend-error
   "Host backend ~A failed ~A: ~A"
   (host-name host)
   operation
   reason))

;;; --- Generic-function declarations ---------------------------------
;;;
;;; The signatures below are stable Phase-8 contract. New host
;;; surface added in later phases extends this list; existing
;;; signatures must not change without a documented migration in
;;; the implementation roadmap.

;; Session and document management (D1 Group 1 — cador-multidocument-host).
;; A host holds zero or more open documents; each carries its own drawing
;; database. These operations open/close/enumerate them and switch which one
;; is CURRENT (the one the entity/table/sysvar surface then operates on). A
;; single-document host is the degenerate case: one document, always current.
(defgeneric host-open-document (host &optional name)
  (:documentation "Open a new, empty document (optionally named NAME) and
return an opaque document KEY identifying it. Does not change the current
document."))
(defgeneric host-open-document-from-file (host path &key format read-only)
  (:documentation "Read the drawing file at PATH (FORMAT, or sniffed: DXF / DWG)
into a new open document and return its KEY, without making it current (D1
§3). READ-ONLY marks the document read-only (Save refuses it). A file that
cannot be read signals BACKEND-ERROR."))
(defgeneric host-document-of (host handle)
  (:documentation "The KEY of the open document HANDLE belongs to -- an entity
name or a COM object -- or NIL when HANDLE carries no document (D1 §3)."))
(defgeneric host-sysvar-scope (host name)
  (:documentation "The scope tier of system variable NAME: :DRAWING (saved in
the drawing, one value per document), :REGISTRY (the application's, persisted
in the profile) or :NOT-SAVED (the session's); NIL when the host does not
know NAME (D1 §4, C4)."))
(defgeneric host-lock-document (host key)
  (:documentation "Take document KEY's lock and return a lock token (D1 §10).
Locks nest. On cador a checked no-op: nothing is excluded (one runner), but
application-context code that modifies a document other than the current one
without holding its lock is signalled -- the bug a real product would show."))
(defgeneric host-unlock-document (host key token)
  (:documentation "Release document KEY's lock taken as TOKEN; T. Releasing a
lock that is not held signals BACKEND-ERROR (D1 §10)."))
(defgeneric host-close-document (host key &key save file)
  (:documentation "Close the document identified by KEY. Returns T if a
document was closed, NIL if KEY was unknown. Closing the current document is
the host's decision to define (cador refuses to leave itself with none)."))
(defgeneric host-activate-document (host key)
  (:documentation "Make the document identified by KEY the CURRENT document —
subsequent entity/table/sysvar operations act on it. Returns KEY. Signals if
KEY is unknown."))
(defgeneric host-current-document (host)
  (:documentation "Return the KEY of the current document, or NIL if the host
has none open."))
(defgeneric host-document-list (host)
  (:documentation "Return the list of open document KEYs, in the order they
were opened (current or not)."))
(defgeneric host-viewports (host)
  (:documentation "The viewports of the current layout, as (VPORTS) returns
them: a list of (ID (LLX LLY) (URX URY)), the current viewport first -- model
space (TILEMODE 1): the tiled viewports, corners in [0,1] of the screen;
paper space (TILEMODE 0): viewport 1 (the sheet) then the floating ones, in
paper units."))
(defgeneric host-sheet-view (host)
  (:documentation "How the sheet shows the model through the viewport that is current, or was the last to be: a list
(TARGET DIRECTION TWIST PLACE CENTRE SCALE). PLACE is what the middle of the viewport shows, across and up from the target,
CENTRE is that middle on the sheet. NIL in the Model tab and for a sheet without viewports."))
(defgeneric host-open-startup-drawing (host path)
  (:documentation "Make the drawing file at PATH the host's FIRST document, in
place of the untitled startup drawing -- the drawing argument of the command
line (clautolisp --dwg FILE, as acad.exe FILE / accoreconsole /i FILE). Called
before any LISP session is linked to HOST. Returns the document KEY; signals
when the file cannot be read."))

;; Entity API (autolisp-spec ch.16)
(defgeneric host-entget    (host ename &optional applist) (:documentation "Return the DXF group-code list for ENAME, or nil. With APPLIST (a list of registered application names, or the wildcard \"*\"), the matching xdata is appended as a trailing (-3 ...) cell; without it the xdata is suppressed."))
(defgeneric host-entmod    (host group-code-list)     (:documentation "Apply changes to an existing entity from a DXF group-code list."))
(defgeneric host-entmake   (host group-code-list)     (:documentation "Create a new graphical entity from a DXF group-code list."))
(defgeneric host-entmakex  (host group-code-list)     (:documentation "Create a non-graphical entity (XRECORD etc.) from a DXF list."))
(defgeneric host-entdel    (host ename)               (:documentation "Delete or undelete an entity by ENAME."))
(defgeneric host-entity-erased-p (host ename)
  (:documentation "True when ENAME names an entity HOST-ENTDEL erased.")
  (:method (host ename) (declare (ignore host ename)) nil))
;; The generic properties of an object (GETPROPERTYVALUE ...)
(defgeneric host-object-properties (host ename)
  (:documentation "(values PROPERTIES KNOWN-P): the generic properties of the object ENAME, a sorted list of (NAME READ-ONLY-P), NAME a CL string; KNOWN-P is NIL when ENAME names no live object.")
  (:method (host ename) (declare (ignore ename)) (signal-host-not-supported host 'listallproperties)))
(defgeneric host-object-property (host ename name)
  (:documentation "(values VALUE ACCESS): the generic property NAME (a CL string, any case) of the object ENAME; ACCESS is :RW, :RO, or NIL when it has no such property.")
  (:method (host ename name) (declare (ignore ename name)) (signal-host-not-supported host 'getpropertyvalue)))
(defgeneric host-put-object-property (host ename name value)
  (:documentation "Set the generic property NAME of the object ENAME to VALUE. True when done, NIL when there is no such property, it is read-only, or it does not take VALUE.")
  (:method (host ename name value) (declare (ignore ename name value)) (signal-host-not-supported host 'setpropertyvalue)))
(defgeneric host-layout-viewport (host number)
  (:documentation "The ENAME of the viewport NUMBER (its CVPORT) of the current paper layout, or NIL.")
  (:method (host number) (declare (ignore number)) (signal-host-not-supported host 'vl-vplayer)))
(defgeneric host-layer-state (host operation &rest arguments)
  (:documentation "What LAYERSTATE-... and VL-LAYERSTATES-... do. OPERATION and its ARGUMENTS, CL values: :NAMES hidden-too, :HAS name, :SAVE name mask viewport replace, :RESTORE name mask viewport flags, :RESTORE-AS-SAVED name viewport flags (by the mask of the state), :DELETE name, :RENAME name new, :MASK name, :PUT-MASK name mask, :DESCRIPTION name, :PUT-DESCRIPTION name text, :LAST, :LAYERS name, :REMOVE-LAYERS name layers, :ADD-LAYERS name layers, :COMPARE name, :EXPORT name path, :IMPORT path, :IMPORT-FROM-DRAWING path name. NIL when there is no such state; :IMPORT gives :NO-FILE when it cannot read PATH.")
  (:method (host operation &rest arguments) (declare (ignore operation arguments)) (signal-host-not-supported host 'layerstate)))
(defgeneric host-viewport-layer-property (host layer viewport property)
  (:documentation "(values VALUE OWN-P): the PROPERTY of the layer named LAYER (a CL string) in the VIEWPORT, an ENAME; OWN-P is NIL when it is that of the layer. PROPERTY and VALUE: :COLOR (62 . index) or (420 . rgb), :LTYPE a name, :LWEIGHT the group 370, :TRANSPARENCY the opacity from 0 to 255.")
  (:method (host layer viewport property) (declare (ignore layer viewport property)) (signal-host-not-supported host 'vl-vplayer)))
(defgeneric host-put-viewport-layer-property (host layers viewports property value)
  (:documentation "Give each of LAYERS, names, the VALUE of PROPERTY, as HOST-VIEWPORT-LAYER-PROPERTY gives it, in each of VIEWPORTS; with NIL they have none of their own.")
  (:method (host layers viewports property value)
    (declare (ignore layers viewports property value)) (signal-host-not-supported host 'vl-vplayer)))
(defgeneric host-entupd    (host ename)               (:documentation "Force a redraw of ENAME after low-level mutation."))
(defgeneric host-entlast   (host)                     (:documentation "Return the ENAME of the last non-deleted entity, or nil."))
(defgeneric host-entnext   (host ename)               (:documentation "Return the ENAME after ENAME, or nil."))
(defgeneric host-handent   (host handle-string)       (:documentation "Resolve a hex handle string to an ENAME."))

;; Selection-set API
(defgeneric host-ssget       (host filter &key mode points)  (:documentation "Acquire a selection set under MODE / FILTER. POINTS are the mode's points, in the UCS, as lists of reals: the two corners of a window (W) or crossing (C) selection, the vertices of a polygon (WP, CP) or fence (F), the point of a pick (no MODE)."))
(defgeneric host-ssadd       (host pickset ename)     (:documentation "Add ENAME to PICKSET, returning the updated pickset."))
(defgeneric host-ssdel       (host pickset ename)     (:documentation "Remove ENAME from PICKSET."))
(defgeneric host-forget-previous-selection (host)     (:documentation "Leave SSGET \"_P\" nothing to find.")
  (:method (host) (declare (ignore host)) nil))
(defgeneric host-set-dbmod   (host value)             (:documentation "Make VALUE the DBMOD of the drawing: what changed since it was saved.")
  (:method (host value) (declare (ignore host value)) nil))
(defgeneric host-ssname      (host pickset index)     (:documentation "Return the ENAME at INDEX in PICKSET, or nil."))
(defgeneric host-ssnamex     (host pickset index)
  (:documentation "SSNAMEX: how the entity at INDEX of PICKSET was selected, or each one with a negative or no INDEX: (METHOD ENAME 0 . WHERE), and the outlines (-1 (0 POINT) ...) that the METHODs 2 and 3 name.")
  (:method (host pickset index) (declare (ignore pickset index)) (signal-host-not-supported host 'ssnamex)))
(defgeneric host-sslength    (host pickset)           (:documentation "Return the cardinality of PICKSET as a non-negative integer."))
(defgeneric host-ssmemb      (host pickset ename)     (:documentation "True iff ENAME is a member of PICKSET."))
(defgeneric host-ssgetfirst  (host)                   (:documentation "Return the host's pickfirst selection."))
(defgeneric host-nentsel    (host prompt)            (:documentation "Pick one object or a part of a block: (ename point [matrix inserts]), or NIL."))
(defgeneric host-nentselp   (host prompt point)      (:documentation "HOST-NENTSEL at POINT, or picked when it is NIL, with a matrix of four rows of four."))
(defgeneric host-entsel     (host prompt)            (:documentation "Pick one object: (ename point), or NIL."))
(defgeneric host-sssetfirst  (host pickset)           (:documentation "Set the host's pickfirst selection."))

;; Symbol tables (block, layer, ltype, style, view, ucs, vport, dimstyle, appid)
(defgeneric host-tblsearch  (host kind name)          (:documentation "Look up a table-record by KIND and NAME."))
(defgeneric host-tblnext    (host kind &key rewind)   (:documentation "Walk the named symbol table; REWIND restarts."))
(defgeneric host-tblobjname (host kind name)          (:documentation "Return the ENAME of the table-record with KIND/NAME."))

(defgeneric host-table-records (host kind)
  (:documentation "((NAME . ENAME) ...): all the records of the symbol table KIND, the anonymous ones too, NAME a CL string.")
  (:method (host kind) (declare (ignore kind)) (signal-host-not-supported host 'vle-table-list)))

;; Functions of BricsCAD: local undo, annotation scales, projection
(defgeneric host-local-undo (host operation)
  (:documentation "OPERATION on the state of the drawing that programs keep: :PUSH it; :POP, back to the last one pushed, NIL without push; :STEPS, how many pushes are left; :RESET, back as :POP and forget the pushes; :CLEAR, forget them only.")
  (:method (host operation) (declare (ignore operation)) (signal-host-not-supported host 'vl-local-undo)))
(defgeneric host-annotation-scales (host)
  (:documentation "The names of the annotation scales of the drawing, CL strings.")
  (:method (host) (signal-host-not-supported host 'vl-annotative)))
(defgeneric host-add-annotation-scale (host name paper drawing)
  (:documentation "Have the annotation scale NAME, PAPER units of the paper for DRAWING units.")
  (:method (host name paper drawing) (declare (ignore name paper drawing)) (signal-host-not-supported host 'vl-annotative)))
(defgeneric host-remove-annotation-scale (host name)
  (:documentation "Take the annotation scale NAME out of the drawing, but for the current one and 1:1.")
  (:method (host name) (declare (ignore name)) (signal-host-not-supported host 'vl-annotative)))
(defgeneric host-object-annotation-scales (host ename)
  (:documentation "(values NAMES SUPPORTED-P): the annotation scales of the object ENAME; SUPPORTED-P when it can have some.")
  (:method (host ename) (declare (ignore ename)) (signal-host-not-supported host 'vl-annotative)))
(defgeneric host-annotate-object (host ename names)
  (:documentation "Give the object ENAME the annotation scales NAMES, and the current one when it has none or NAMES is NIL. NIL when it cannot have scales, or when the drawing has none of NAMES.")
  (:method (host ename names) (declare (ignore ename names)) (signal-host-not-supported host 'vl-annotative)))
(defgeneric host-deannotate-object (host ename names)
  (:documentation "Take from the object ENAME the annotation scales NAMES, all for :ALL, the current one for NIL. NIL when it has none.")
  (:method (host ename names) (declare (ignore ename names)) (signal-host-not-supported host 'vl-annotative)))
(defgeneric host-reset-annotations (host ename)
  (:documentation "Take from the object ENAME all its annotation scales; an insert keeps them. T.")
  (:method (host ename) (declare (ignore ename)) (signal-host-not-supported host 'vl-annotative)))
(defgeneric host-project-to-entity (host point direction ename)
  (:documentation "Where the line through POINT along DIRECTION meets the area of the closed curve or the face ENAME, a list of three reals, or NIL.")
  (:method (host point direction ename)
    (declare (ignore point direction ename)) (signal-host-not-supported host 'vl-vector-project-pointtoentity)))

(defgeneric host-boundary-polyline (host point)
  (:documentation "Make the closed polyline of the area around POINT; its ENAME, or NIL without such an area.")
  (:method (host point) (declare (ignore point)) (signal-host-not-supported host 'bpoly)))

(defgeneric host-subentities-at (host point)
  (:documentation "((TYPE INDEX ENAME...) ...) of the one entity at POINT: its vertices (4), its edges (2) and itself (16), with the inserts that hold it after its ENAME; or NIL.")
  (:method (host point) (declare (ignore point)) (signal-host-not-supported host 'vl-subent-atpoint)))

;; Named-object dictionaries
(defgeneric host-namedobjdict (host)                  (:documentation "Return the ENAME of the root named-object dictionary."))
(defgeneric host-dictsearch   (host dict-ename name &key next-after)
                                                       (:documentation "Look up an entry in a dictionary."))
(defgeneric host-dictnext     (host dict-ename &key rewind)
                                                       (:documentation "Walk the entries of a dictionary."))
(defgeneric host-dictadd      (host dict-ename name object-ename)
                                                       (:documentation "Add an entry to a dictionary."))
(defgeneric host-dictremove   (host dict-ename name)   (:documentation "Remove an entry from a dictionary."))
(defgeneric host-dictrename   (host dict-ename old new)(:documentation "Rename an entry in a dictionary."))
(defgeneric host-dictobjname  (host dict-ename name)   (:documentation "Return the ENAME of the object stored under NAME in the dictionary, or nil (like DICTSEARCH but returning the ename rather than the entget list)."))

;; Registered applications (XData namespaces)
(defgeneric host-regapp       (host name)              (:documentation "Register the application NAME for XData. Returns NAME on success, nil if already registered."))

;; Command names
(defgeneric host-getcname (host name)
  (:documentation "GETCNAME: the other form of the command name NAME (a CL string) -- \"_LINE\" -> the local name, a local name -> \"_LINE\" -- as a CL string, or NIL when HOST does not know the command. The default knows none.")
  (:method (host name) (declare (ignore host name)) nil))

;; Keyboard command aliases (spec: Commands, Keyboard command aliases)
(defgeneric host-initcommandversion (host version)
  (:documentation "The next command asks its questions as its VERSION did, an integer; NIL: as the latest one. Commands that have one version do not mind. Returns T.")
  (:method (host version) (declare (ignore host version)) t))

(defgeneric host-command-aliases (host)
  (:documentation "The keyboard command aliases in force in HOST's session: a list of (ALIAS . COMMAND) CL strings, upper case, COMMAND named as in the session's locale. The default knows none.")
  (:method (host) (declare (ignore host)) nil))

(defgeneric (setf host-command-aliases) (aliases host)
  (:documentation "Install ALIASES, a list of (ALIAS . COMMAND) CL strings (NIL: no alias), as HOST's session alias table; :SPECIFIED reinstates the specified table of the session's locale and product. Returns ALIASES. The default host keeps no table: OPERATION-NOT-SUPPORTED-BY-THIS-HOST.")
  (:method (aliases host)
    (declare (ignore aliases))
    (signal-host-not-supported host "CLAL-LOAD-PGP")))

;; Command option keywords (spec: Commands, Command option keywords)
(defgeneric host-option-keywords (host command)
  (:documentation "The option keywords of COMMAND (a CL string, \"_OFFSET\" or \"offset\") in HOST's session: a list of (INTERNATIONAL LOCAL SOURCE), CL strings and SOURCE :MEASURED or :DOCUMENTED. NIL when HOST has no translation for COMMAND (the international keywords are then the local ones). The default knows none.")
  (:method (host command) (declare (ignore host command)) nil))

;; System variables
(defgeneric host-getvar (host name)                   (:documentation "Return the value of the named system variable."))
(defgeneric host-setvar (host name value)             (:documentation "Set the named system variable to VALUE; returns VALUE."))
(defvar *ucs-previous-stacks*
  (or (clautolisp.autolisp-runtime:make-weak-key-eq-hash-table)
      (make-hash-table :test 'eq))
  "Host -> the UCSs UCS Previous and VL-UCS-PREVIOUS can return to, (PLACE ORIGIN X Y NAME), the most
recent first.")

(defun ucs-place (host)
  "Whose current UCS it is: a sheet has its own, the model and the viewports share a history. The name of the layout, or :MODEL."
  (flet ((value (name) (ignore-errors (host-getvar host name))))
    (if (and (eql 0 (value "TILEMODE")) (eql 1 (value "CVPORT")))
        (let ((name (value "CTAB")))
          (string-upcase (if (stringp name) name (clautolisp.autolisp-runtime:autolisp-string-value name))))
        :model)))

(defun push-previous-ucs (host ucs)
  "Remember UCS, (ORIGIN X Y NAME), which was the current one."
  (push (cons (ucs-place host) ucs) (gethash host *ucs-previous-stacks*)))

(defun pop-previous-ucs (host)
  "The UCS that was current before there, taken off; NIL when there was none."
  (let ((entry (assoc (ucs-place host) (gethash host *ucs-previous-stacks*) :test #'equal)))
    (when entry
      (setf (gethash host *ucs-previous-stacks*) (remove entry (gethash host *ucs-previous-stacks*) :test #'eq :count 1))
      (rest entry))))

(defgeneric host-set-derived-sysvar (host name value) (:documentation "Set a host-derived system variable, bypassing the cell's read-only flag. Used at launch time to populate SYSCODEPAGE / DWGCODEPAGE from the locale-resolved encoding; user code still sees a normal read-only sysvar through host-getvar / host-setvar afterwards. NAME must already exist in the catalogue — this never creates new sysvars."))
(defgeneric host-define-sysvar (host name kind value read-only-p) (:documentation "Upsert a system-variable cell at launch time. When NAME already exists, set its value and read-only flag (KIND nil keeps the existing kind); otherwise create the cell with KIND / VALUE / READ-ONLY-P. Unlike host-set-derived-sysvar this CAN create new sysvars — used to apply dialect-dependent trust defaults (SECURELOAD / TRUSTEDPATHS read-only-ness) and to register the clautolisp-only trust sysvars. Returns the stored value. Reached only by the clautolisp engine (cador); live CAD backends signal not-supported."))
(defgeneric host-undefine-sysvar (host name) (:documentation "Remove the system-variable cell NAME from HOST at launch time, so a later host-getvar returns nil (unknown name) and host-setvar signals unknown-sysvar — exactly as a real CAD does for a variable it does not have. Used to apply the bricscad dialect's sysvar overlay, which drops the catalogue entries (the catalogue is AutoCAD-2026-derived) for the variables BricsCAD does not define. No-op when NAME is unknown. Returns T when a cell was removed, nil otherwise. Reached only by the clautolisp engine (cador); live CAD backends silently no-op."))
(defgeneric host-snapshot-sysvars (host) (:documentation "Return an opaque, independent copy of HOST's whole system-variable table, or NIL when HOST has no such table. The snapshot must not share structure with the live table: restoring it later has to undo every intervening define / undefine / setvar. Used to give the sysvar table a dialect-independent BASE, so that a dialect switch can rebuild the dialect-dependent overlay from a clean state instead of trying to invert it (sysvar-table-ignores-runtime-dialect-change.issue). Reached only by the clautolisp engine (cador); other hosts return NIL and the caller then leaves the table alone."))
(defgeneric host-restore-sysvars (host snapshot) (:documentation "Replace HOST's system-variable table with an independent copy of SNAPSHOT, which must have come from HOST-SNAPSHOT-SYSVARS. Returns T when the table was replaced, NIL when HOST has no table or SNAPSHOT is NIL. The copy matters: restoring the same snapshot twice must give the same result both times, so the caller can replay it at every dialect change."))
(defgeneric host-sysvar-access (host name)            (:documentation "How HOST knows the system variable NAME (a string, any case): NIL when it has no such variable, :READ-ONLY when SETVAR refuses it, :READ-WRITE otherwise. Used by BricsCAD's VL-SYSVAR-P / VL-SYSVAR-READ-ONLY-P (V26+). Live backends signal not-supported."))
(defgeneric host-sysvar-names (host)                  (:documentation "Return a list of upcased system-variable name strings known to HOST. Live backends ask the engine; cador returns the keys of its sysvar table. Used by the CLAL-SYSVAR-LIST / CLAL-SYSVAR-APROPOS clautolisp extensions."))

;; Registry (vl-registry-*: Windows registry / macOS defaults; the mock
;; host emulates them with a per-user persistent store)
(defgeneric host-registry-read (host key value-name) (:documentation "Return the string stored under registry KEY at VALUE-NAME (NIL = the key's default value), or NIL when absent."))
(defgeneric host-registry-write (host key value-name value) (:documentation "Store the string VALUE under registry KEY at VALUE-NAME (NIL = the default value); create the key as needed. Returns VALUE."))
(defgeneric host-registry-delete (host key value-name) (:documentation "With VALUE-NAME, delete that value under KEY; with NIL, delete the whole KEY and its values. Returns true when something was deleted."))
(defgeneric host-registry-descendents (host key value-names-p) (:documentation "With VALUE-NAMES-P, the value names stored under KEY; otherwise KEY's immediate sub-key names. A list of strings, or NIL."))

;; Configuration data (GETCFG / SETCFG: the AppData section of the
;; product's .cfg file). The default methods keep the values for the
;; running process; cador keeps them in a per-user file.
(defgeneric host-cfg-read (host path) (:documentation "Return the string SETCFG stored at the configuration PATH (\"AppData/app/.../name\"), or NIL when nothing is stored there."))
(defgeneric host-cfg-write (host path value) (:documentation "Store the string VALUE at the configuration PATH, replacing any earlier value. Returns VALUE."))

(defgeneric host-layout-names (host)
  (:documentation "The drawing's PAPER-SPACE layout names in tab order (never \"Model\"), or NIL."))
(defmethod host-layout-names (host)
  (declare (ignore host))
  nil)

;; Command dispatch
(defgeneric host-command (host arguments)             (:documentation "Issue an AutoLISP (command ...) sequence. ARGUMENTS is the normalized token-string list produced by the runtime's COMMAND special form: each element is command-line input text; the empty string \"\" is the RETURN token and the one-backslash string \"\\\\\" is the PAUSE token. Returns nil on success."))
;; What is typed on the command line (SendCommand, SCRIPT) is cut into answers by the prompt.
(defgeneric host-open-prompt (host)
  (:documentation "What the command that is open in HOST waits for: :WORDS, any number of words; :WORD, one word at a time, as a text may follow; :LINE, a text up to the end of the line; NIL when no command is open.")
  (:method (host) (declare (ignore host)) nil))
(defgeneric host-typed-input-ended (host)
  (:documentation "All that was typed on the command line, a script for one, has run.")
  (:method (host) (declare (ignore host)) nil))
(defgeneric host-command-input-kind (host name)
  (:documentation "How the command NAME takes what is typed after it: :ONE, one word at a time, as it asks for a text; :SCRIPT, with one answer that is the last of its input; or NIL.")
  (:method (host name) (declare (ignore host name)) nil))
(defgeneric host-command-log (host)                   (:documentation "Return the session's recorded (command ...) token sequences, oldest first — a list of token-string lists as passed to HOST-COMMAND. Backends without a command log signal :host-not-supported. Consumed by the CLAL-COMMAND-LOG clautolisp extension."))

;; Interactive prompts
(defgeneric host-prompt    (host string)              (:documentation "Display a prompt string."))
(defgeneric host-initget   (host bits keywords)       (:documentation "Apply per-call input-control flags to the next get* call."))
(defgeneric host-getstring (host prompt &key controls)(:documentation "Read a string from the user."))
(defgeneric host-getint    (host prompt &key controls)(:documentation "Read an integer from the user."))
(defgeneric host-getreal   (host prompt &key controls)(:documentation "Read a real from the user."))
(defgeneric host-getpoint  (host prompt &key base controls) (:documentation "Read a point from the user."))
(defgeneric host-getcorner (host prompt &key base controls) (:documentation "Read a rectangle corner from the user."))
(defgeneric host-getdist   (host prompt &key base controls) (:documentation "Read a distance from the user."))
(defgeneric host-getangle  (host prompt &key base controls) (:documentation "Read an angle from the user."))
(defgeneric host-getorient (host prompt &key base controls) (:documentation "Read an oriented angle from the user."))
(defgeneric host-getkword  (host prompt &key controls)(:documentation "Read a keyword from the user."))

;; Graphics
(defgeneric host-grdraw  (host from to colour highlight) (:documentation "Draw a transient line."))
(defgeneric host-grtext  (host kind text colour highlight)(:documentation "Display transient text."))
(defgeneric host-grvecs  (host vectors transform)        (:documentation "Display a transient vector list."))
(defgeneric host-grclear (host)                          (:documentation "Clear the transient graphics layer."))
(defgeneric host-international-snaps (host modes)
  (:documentation "MODES, the names of object snaps separated by commas, each in the language of the session, in the
international names after a _; one that the language does not have becomes empty.")
  (:method (host modes) (declare (ignore host)) modes))

(defgeneric host-osnap (host point modes)
  (:documentation "The point that the object snaps MODES, a string, give near POINT, in the current UCS, or NIL.")
  (:method ((host t) point modes) (declare (ignore point modes)) nil))
(defgeneric host-grread  (host track key-press cursor)   (:documentation "Read a graphics-input event."))
(defgeneric host-redraw  (host ename mode)               (:documentation "Force a redraw of ENAME under the host's display mode."))

;; COM / Visual LISP COM bridge (autolisp-spec ch.19)
(defgeneric host-vlax-create-object       (host progid)            (:documentation "Create a new COM object by ProgID."))
(defgeneric host-vlax-get-object          (host progid)            (:documentation "Look up an existing running-instance COM object."))
(defgeneric host-vlax-release-object      (host vla-object)        (:documentation "Release a COM-object reference."))
(defgeneric host-vlax-get-property        (host vla-object name)   (:documentation "Read a property value from a COM object."))
(defgeneric host-vlax-put-property        (host vla-object name value) (:documentation "Write a property value to a COM object."))
(defgeneric host-vlax-invoke-method       (host vla-object name args)  (:documentation "Invoke a method on a COM object."))
(defgeneric host-vlax-property-read-only-p(host vla-object name)   (:documentation "True if the available property NAME of the COM object cannot be set."))
(defgeneric host-vlax-property-available-p(host vla-object name)   (:documentation "True if NAME is an available property on the COM object."))
(defgeneric host-vlax-method-applicable-p (host vla-object name)   (:documentation "True if NAME is an applicable method on the COM object."))
(defgeneric host-vlax-get-acad-object     (host)                   (:documentation "Return the top-level application COM object (vlax-get-acad-object). One singleton per host."))
(defgeneric host-vlax-ename->vla-object   (host ename)             (:documentation "Return the VLA-object wrapping entity ENAME (vlax-ename->vla-object)."))
(defgeneric host-vlax-vla-object->ename   (host vla-object)        (:documentation "Return the entity ENAME an entity-backed VLA-object wraps (vlax-vla-object->ename), or NIL."))
(defgeneric host-vlax-erased-p            (host vla-object)        (:documentation "True if the object (entity-backed or COM) has been erased/released (vlax-erased-p)."))
(defgeneric host-vlax-describe-object     (host vla-object)        (:documentation "Return (values PROPERTY-ALIST METHOD-NAME-LIST) for a COM object; backs vlax-dump-object / -typeinfo-available-p."))
(defgeneric host-vlax-ldata-put           (host dictionary key value private) (:documentation "Store persistent ldata under DICTIONARY (vlax-ldata-put)."))
(defgeneric host-vlax-ldata-get           (host dictionary key default private) (:documentation "Read persistent ldata, else DEFAULT (vlax-ldata-get)."))
(defgeneric host-vlax-ldata-delete        (host dictionary key private) (:documentation "Delete an ldata entry; T if present (vlax-ldata-delete)."))
(defgeneric host-vlax-ldata-list          (host dictionary private) (:documentation "Alist of (key . value) ldata entries (vlax-ldata-list)."))
(defgeneric host-vlax-add-cmd             (host global-name function local-name flags) (:documentation "Register a command (vlax-add-cmd); returns the global name string."))
(defgeneric host-vlax-remove-cmd          (host global-name) (:documentation "Remove a registered command (vlax-remove-cmd); T if present."))
(defgeneric host-vlax-queueexpr           (host string) (:documentation "Queue a command/Lisp string for async execution (vlax-queueexpr); returns nil."))
(defgeneric host-vlax-collection-items    (host vla-object) (:documentation "Return a CL list of an ActiveX collection's member VLA-objects; backs vlax-for / vlax-map-collection."))

;;; --- Base-class fallback methods --------------------------------
;;;
;;; Every operation has a default method on the base `host` class
;;; that signals :host-not-supported. This lets newly-introduced
;;; backends (e.g. cador in Phase 9) inherit a sensible "not
;;; yet implemented" failure shape, and lets future hosts override
;;; only the operations they support without writing an explicit
;;; not-supported method for the rest. NullHost overrides every
;;; method explicitly to pin its behaviour.

(defmethod host-open-document     ((host host) &optional name) (declare (ignore name)) (signal-host-not-supported host 'open-document))
(defmethod host-close-document    ((host host) key &key save file) (declare (ignore key save file)) (signal-host-not-supported host 'close-document))
(defmethod host-activate-document ((host host) key)           (declare (ignore key)) (signal-host-not-supported host 'activate-document))
(defmethod host-current-document  ((host host))               (signal-host-not-supported host 'current-document))
(defmethod host-document-list     ((host host))               (signal-host-not-supported host 'document-list))
(defmethod host-viewports ((host host)) (signal-host-not-supported host 'viewports))
(defmethod host-sheet-view ((host host)) nil)
(defmethod host-open-document-from-file ((host host) path &key format read-only)
  (declare (ignore path format read-only))
  (signal-host-not-supported host 'open-document-from-file))
(defmethod host-lock-document ((host host) key)
  (declare (ignore key))
  (signal-host-not-supported host 'lock-document))
(defmethod host-unlock-document ((host host) key token)
  (declare (ignore key token))
  (signal-host-not-supported host 'unlock-document))
(defmethod host-document-of ((host host) handle)
  (declare (ignore handle))
  (signal-host-not-supported host 'document-of))
(defmethod host-sysvar-scope ((host host) name)
  (declare (ignore name))
  (signal-host-not-supported host 'sysvar-scope))
(defmethod host-open-startup-drawing ((host host) path) (declare (ignore path)) (signal-host-not-supported host 'open-startup-drawing))
(defmethod host-entget    ((host host) ename &optional applist) (declare (ignore ename applist)) (signal-host-not-supported host 'entget))
(defmethod host-entmod    ((host host) glist)             (declare (ignore glist)) (signal-host-not-supported host 'entmod))
(defmethod host-entmake   ((host host) glist)             (declare (ignore glist)) (signal-host-not-supported host 'entmake))
(defmethod host-entmakex  ((host host) glist)             (declare (ignore glist)) (signal-host-not-supported host 'entmakex))
(defmethod host-entdel    ((host host) ename)             (declare (ignore ename)) (signal-host-not-supported host 'entdel))
(defmethod host-entupd    ((host host) ename)             (declare (ignore ename)) (signal-host-not-supported host 'entupd))
(defmethod host-entlast   ((host host))                   (signal-host-not-supported host 'entlast))
(defmethod host-entnext   ((host host) ename)             (declare (ignore ename)) (signal-host-not-supported host 'entnext))
(defmethod host-handent   ((host host) handle-string)     (declare (ignore handle-string)) (signal-host-not-supported host 'handent))
(defmethod host-ssget       ((host host) filter &key mode points) (declare (ignore filter mode points)) (signal-host-not-supported host 'ssget))
(defmethod host-ssadd       ((host host) pickset ename)   (declare (ignore pickset ename)) (signal-host-not-supported host 'ssadd))
(defmethod host-ssdel       ((host host) pickset ename)   (declare (ignore pickset ename)) (signal-host-not-supported host 'ssdel))
(defmethod host-ssname      ((host host) pickset index)   (declare (ignore pickset index)) (signal-host-not-supported host 'ssname))
(defmethod host-sslength    ((host host) pickset)         (declare (ignore pickset)) (signal-host-not-supported host 'sslength))
(defmethod host-ssmemb      ((host host) pickset ename)   (declare (ignore pickset ename)) (signal-host-not-supported host 'ssmemb))
(defmethod host-ssgetfirst  ((host host))                 (signal-host-not-supported host 'ssgetfirst))
(defmethod host-nentsel     ((host host) prompt)          (declare (ignore prompt)) nil)
(defmethod host-nentselp    ((host host) prompt point)    (declare (ignore prompt point)) nil)
(defmethod host-entsel      ((host host) prompt)          (declare (ignore prompt)) nil)
(defmethod host-sssetfirst  ((host host) pickset)         (declare (ignore pickset)) (signal-host-not-supported host 'sssetfirst))
(defmethod host-tblsearch  ((host host) kind name)        (declare (ignore kind name)) (signal-host-not-supported host 'tblsearch))
(defmethod host-tblnext    ((host host) kind &key rewind) (declare (ignore kind rewind)) (signal-host-not-supported host 'tblnext))
(defmethod host-tblobjname ((host host) kind name)        (declare (ignore kind name)) (signal-host-not-supported host 'tblobjname))
(defmethod host-namedobjdict ((host host))                (signal-host-not-supported host 'namedobjdict))
(defmethod host-dictsearch   ((host host) dict name &key next-after) (declare (ignore dict name next-after)) (signal-host-not-supported host 'dictsearch))
(defmethod host-dictnext     ((host host) dict &key rewind) (declare (ignore dict rewind)) (signal-host-not-supported host 'dictnext))
(defmethod host-dictadd      ((host host) dict name object-ename) (declare (ignore dict name object-ename)) (signal-host-not-supported host 'dictadd))
(defmethod host-dictremove   ((host host) dict name)      (declare (ignore dict name)) (signal-host-not-supported host 'dictremove))
(defmethod host-dictrename   ((host host) dict old new)   (declare (ignore dict old new)) (signal-host-not-supported host 'dictrename))
(defmethod host-dictobjname  ((host host) dict name)      (declare (ignore dict name)) (signal-host-not-supported host 'dictobjname))
(defmethod host-regapp       ((host host) name)           (declare (ignore name)) (signal-host-not-supported host 'regapp))
(defmethod host-getvar ((host host) name)                 (declare (ignore name)) (signal-host-not-supported host 'getvar))
(defmethod host-setvar ((host host) name value)           (declare (ignore name value)) (signal-host-not-supported host 'setvar))
(defmethod host-set-derived-sysvar ((host host) name value) (declare (ignore name value)) (signal-host-not-supported host 'set-derived-sysvar))
(defmethod host-define-sysvar ((host host) name kind value read-only-p) (declare (ignore name kind value read-only-p)) (signal-host-not-supported host 'define-sysvar))
(defmethod host-undefine-sysvar ((host host) name)        (declare (ignore name)) (signal-host-not-supported host 'undefine-sysvar))
(defmethod host-snapshot-sysvars ((host host))                (declare (ignore host)) nil)
(defmethod host-restore-sysvars ((host host) snapshot)        (declare (ignore snapshot)) nil)
(defmethod host-sysvar-names ((host host))                (signal-host-not-supported host 'sysvar-names))
(defmethod host-sysvar-access ((host host) name)          (declare (ignore name)) (signal-host-not-supported host 'sysvar-access))
(defmethod host-registry-read ((host host) key value-name) (declare (ignore key value-name)) (signal-host-not-supported host 'registry-read))
(defmethod host-registry-write ((host host) key value-name value) (declare (ignore key value-name value)) (signal-host-not-supported host 'registry-write))
(defmethod host-registry-delete ((host host) key value-name) (declare (ignore key value-name)) (signal-host-not-supported host 'registry-delete))
(defmethod host-registry-descendents ((host host) key value-names-p) (declare (ignore key value-names-p)) (signal-host-not-supported host 'registry-descendents))
(defvar *session-cfg* (make-hash-table :test 'equal)
  "The configuration data of a host that does not store it itself: PATH
string -> value string, for the running process only (HOST-CFG-READ /
HOST-CFG-WRITE's default methods).")
(defmethod host-cfg-read ((host host) path) (values (gethash path *session-cfg*)))
(defmethod host-cfg-write ((host host) path value) (setf (gethash path *session-cfg*) value))
(defmethod host-command ((host host) arguments)           (declare (ignore arguments)) (signal-host-not-supported host 'command))
(defmethod host-command-log ((host host))                 (signal-host-not-supported host 'command-log))
(defmethod host-prompt    ((host host) string)            (declare (ignore string)) (signal-host-not-supported host 'prompt))
(defmethod host-initget   ((host host) bits keywords)     (declare (ignore bits keywords)) (signal-host-not-supported host 'initget))
(defmethod host-getstring ((host host) prompt &key controls) (declare (ignore prompt controls)) (signal-host-not-supported host 'getstring))
(defmethod host-getint    ((host host) prompt &key controls) (declare (ignore prompt controls)) (signal-host-not-supported host 'getint))
(defmethod host-getreal   ((host host) prompt &key controls) (declare (ignore prompt controls)) (signal-host-not-supported host 'getreal))
(defmethod host-getpoint  ((host host) prompt &key base controls) (declare (ignore prompt base controls)) (signal-host-not-supported host 'getpoint))
(defmethod host-getcorner ((host host) prompt &key base controls) (declare (ignore prompt base controls)) (signal-host-not-supported host 'getcorner))
(defmethod host-getdist   ((host host) prompt &key base controls) (declare (ignore prompt base controls)) (signal-host-not-supported host 'getdist))
(defmethod host-getangle  ((host host) prompt &key base controls) (declare (ignore prompt base controls)) (signal-host-not-supported host 'getangle))
(defmethod host-getorient ((host host) prompt &key base controls) (declare (ignore prompt base controls)) (signal-host-not-supported host 'getorient))
(defmethod host-getkword  ((host host) prompt &key controls) (declare (ignore prompt controls)) (signal-host-not-supported host 'getkword))
(defmethod host-grdraw  ((host host) from to colour highlight) (declare (ignore from to colour highlight)) (signal-host-not-supported host 'grdraw))
(defmethod host-grtext  ((host host) kind text colour highlight) (declare (ignore kind text colour highlight)) (signal-host-not-supported host 'grtext))
(defmethod host-grvecs  ((host host) vectors transform) (declare (ignore vectors transform)) (signal-host-not-supported host 'grvecs))
(defmethod host-grclear ((host host)) (signal-host-not-supported host 'grclear))
(defmethod host-grread  ((host host) track key-press cursor) (declare (ignore track key-press cursor)) (signal-host-not-supported host 'grread))
(defmethod host-redraw  ((host host) ename mode) (declare (ignore ename mode)) (signal-host-not-supported host 'redraw))
(defmethod host-vlax-create-object        ((host host) progid)            (declare (ignore progid)) (signal-host-not-supported host 'vlax-create-object))
(defmethod host-vlax-get-object           ((host host) progid)            (declare (ignore progid)) (signal-host-not-supported host 'vlax-get-object))
(defmethod host-vlax-release-object       ((host host) vla-object)        (declare (ignore vla-object)) (signal-host-not-supported host 'vlax-release-object))
(defmethod host-vlax-get-property         ((host host) vla-object name)   (declare (ignore vla-object name)) (signal-host-not-supported host 'vlax-get-property))
(defmethod host-vlax-put-property         ((host host) vla-object name value) (declare (ignore vla-object name value)) (signal-host-not-supported host 'vlax-put-property))
(defmethod host-vlax-invoke-method        ((host host) vla-object name args) (declare (ignore vla-object name args)) (signal-host-not-supported host 'vlax-invoke-method))
(defmethod host-vlax-property-read-only-p ((host host) vla-object name)   (declare (ignore vla-object name)) nil)
(defmethod host-vlax-property-available-p ((host host) vla-object name)   (declare (ignore vla-object name)) (signal-host-not-supported host 'vlax-property-available-p))
(defmethod host-vlax-method-applicable-p  ((host host) vla-object name)   (declare (ignore vla-object name)) (signal-host-not-supported host 'vlax-method-applicable-p))
(defmethod host-vlax-get-acad-object      ((host host))                   (signal-host-not-supported host 'vlax-get-acad-object))
(defmethod host-vlax-ename->vla-object    ((host host) ename)             (declare (ignore ename)) (signal-host-not-supported host 'vlax-ename->vla-object))
(defmethod host-vlax-vla-object->ename    ((host host) vla-object)        (declare (ignore vla-object)) (signal-host-not-supported host 'vlax-vla-object->ename))
(defmethod host-vlax-erased-p             ((host host) vla-object)        (declare (ignore vla-object)) (signal-host-not-supported host 'vlax-erased-p))
(defmethod host-vlax-describe-object      ((host host) vla-object)        (declare (ignore vla-object)) (signal-host-not-supported host 'vlax-describe-object))
(defmethod host-vlax-ldata-put            ((host host) dictionary key value private) (declare (ignore dictionary key value private)) (signal-host-not-supported host 'vlax-ldata-put))
(defmethod host-vlax-ldata-get            ((host host) dictionary key default private) (declare (ignore dictionary key default private)) (signal-host-not-supported host 'vlax-ldata-get))
(defmethod host-vlax-ldata-delete         ((host host) dictionary key private) (declare (ignore dictionary key private)) (signal-host-not-supported host 'vlax-ldata-delete))
(defmethod host-vlax-ldata-list           ((host host) dictionary private) (declare (ignore dictionary private)) (signal-host-not-supported host 'vlax-ldata-list))
(defmethod host-vlax-add-cmd              ((host host) global-name function local-name flags) (declare (ignore global-name function local-name flags)) (signal-host-not-supported host 'vlax-add-cmd))
(defmethod host-vlax-remove-cmd           ((host host) global-name) (declare (ignore global-name)) (signal-host-not-supported host 'vlax-remove-cmd))
(defmethod host-vlax-queueexpr            ((host host) string) (declare (ignore string)) (signal-host-not-supported host 'vlax-queueexpr))
(defmethod host-vlax-collection-items     ((host host) vla-object) (declare (ignore vla-object)) (signal-host-not-supported host 'vlax-collection-items))

;;; --- Texts of numbers in the units of the drawing ------------------------------------------------

(defvar *linear-text-function* nil
  "The function of a length, LUNITS and LUPREC that gives its text; autolisp-builtins-core sets it.")

(defvar *angular-text-function* nil
  "The function of an angle in radians, AUNITS and AUPREC that gives its text; autolisp-builtins-core sets it.")

(defun linear-text (value mode precision)
  "The text of the length VALUE with every zero, or NIL when no functions of AutoLISP are loaded."
  (and *linear-text-function* (funcall *linear-text-function* value mode precision)))

(defun angular-text (radians mode precision)
  "The text of the angle RADIANS with every zero, or NIL when no functions of AutoLISP are loaded."
  (and *angular-text-function* (funcall *angular-text-function* radians mode precision)))
