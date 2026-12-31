(in-package #:clautolisp.cador)

;;;; Entity-level HAL methods for cador.
;;;;
;;;; Phase 17b/(a): these methods are now a thin AutoLISP adapter over
;;;; the clautolisp.drawing CL API, operating on the host's
;;;; ACTIVE-DRAWING. The drawing stores PURE Common-Lisp values
;;;; (REVIEW-1): no (-1 . ename) pair is stored, group code 5 is the
;;;; hexadecimal handle string, and string values are CL strings. The
;;;; AutoLISP view — the (-1 . ename) head and autolisp-string-wrapped
;;;; string values — is synthesised here, at the boundary:
;;;;
;;;;   host-entget  ⇒ find-entity            + al-view wrapping
;;;;   host-entmake ⇒ add-entity             + event signalling
;;;;   host-entmod  ⇒ modify-entity          + event signalling
;;;;   host-entdel  ⇒ entity-deleted-status  toggle + events
;;;;
;;;; The storage mechanics (handle allocation, the entity table,
;;;; creation order, the deleted flag) live once in clautolisp.drawing.

;;; --- ENAME <-> handle helpers ------------------------------------

(defun handle->ename (host handle)
  "A new AutoLISP ENAME that denotes HANDLE in the active drawing of HOST. Two of them for one entity are EQ and EQUAL for
AutoLISP, so (eq (entlast) (entlast)) and (member ename enames) work, but not =, as on both products
 (probe-equality-of-objects.lsp; ename-eq-identity.issue). In Lisp, compare what AUTOLISP-ENAME-VALUE gives."
  (clautolisp.autolisp-runtime:make-autolisp-ename :value handle :document (cador-active-drawing host)))

(defun ename->handle (ename operator-name &optional host)
  "Extract the hex handle string from an AutoLISP ENAME, signalling
an :invalid-ename runtime error if ENAME is not an ename, and -- given HOST --
:cross-document-dereference when ENAME belongs to another open drawing
(cador-multidocument-host C5: a handle is document-tagged; in AutoCAD an
ename is only valid in the drawing it came from)."
  (unless (typep ename 'clautolisp.autolisp-runtime:autolisp-ename)
    (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
     :invalid-ename
     "~A expects an ENAME, got ~S."
     operator-name ename))
  (when host (%check-ename-document host ename operator-name))
  (clautolisp.autolisp-runtime:autolisp-ename-value ename))

(defun %check-ename-document (host ename operator-name)
  (let ((document (clautolisp.autolisp-runtime:autolisp-ename-document ename)))
    (when (and document (not (eq document (cador-active-drawing host))))
      (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
       :cross-document-dereference
       "~A: ENAME ~A belongs to another drawing (~A), not the current one."
       operator-name (clautolisp.autolisp-runtime:autolisp-ename-value ename)
       (ignore-errors (clautolisp.drawing:drawing-name document))))))

(defun group-code-equal-p (a b)
  "Equality predicate for DXF group-code keys: both are usually
integers, but real AutoLISP corpora occasionally encode them as
small reals when read from a file. (Also used by selection-api.)"
  (or (eql a b) (and (numberp a) (numberp b) (= a b))))

;;; --- AutoLISP <-> pure-CL boundary converter --------------------

(defun al->pure-value (value)
  "Convert an AutoLISP runtime value to the pure CL value stored in
the drawing: autolisp-string -> string, autolisp-ename -> its handle
string; conses recurse; everything else passes through."
  (typecase value
    (clautolisp.autolisp-runtime:autolisp-string
     (clautolisp.autolisp-runtime:autolisp-string-value value))
    (clautolisp.autolisp-runtime:autolisp-ename
     (clautolisp.autolisp-runtime:autolisp-ename-value value))
    (cons (cons (al->pure-value (car value)) (al->pure-value (cdr value))))
    (t value)))

(defun pure->al-value (value)
  "Convert a stored pure CL value to its AutoLISP view: CL string ->
autolisp-string; conses recurse; everything else passes through.
(Enames are reconstructed where the group code is known: the -1 head by
ENTITY->AL-VIEW, the DXF pointer codes by PURE-PAIR->AL-PAIR.)"
  (typecase value
    (string (clautolisp.autolisp-runtime:make-autolisp-string value))
    (cons (cons (pure->al-value (car value)) (pure->al-value (cdr value))))
    (t value)))

;;; --- DXF pointer group codes ------------------------------------
;;;
;;; The drawing stores every object reference as the hex handle STRING
;;; it names (that is what DXF writes and what clautolisp.drawing keys
;;; its tables on). AutoLISP does not see those strings: ENTGET (and so
;;; DICTSEARCH / DICTNEXT / TBLSEARCH / TBLNEXT, which return the same
;;; view) translates the POINTER group codes into ENTITY NAMES, per the
;;; DXF reference's group-code value types:
;;;   330-339 soft-pointer ID      340-349 hard-pointer ID
;;;   350-359 soft-owner ID        360-369 hard-owner ID
;;;   390-399 handle of the plot-style-name object (hard pointer)
;;;   480-481 hard-pointer handle
;;; 5 / 105 (the object's own handle) and the xdata 1005 stay strings.
;;;
;;; MEASURED 2026-10-08 (probes/sources/probe-entget-pointers.lsp; jobs
;;; 17026569911 AutoCAD 2022, 17026569912 BricsCAD V25 Windows,
;;; 17026569913 BricsCAD V26 macOS) -- the vendors agree on:
;;;   - every pointer code above reads back as an ENAME;
;;;   - a pointer to an ERASED object stays the same (EQ) ename, whose
;;;     entget is nil;
;;;   - a handle STRING in a pointer code is REFUSED by entmakex and
;;;     entmod with an error (AutoCAD "bad DXF group: (340 . "2A2")",
;;;     BricsCAD "bad argument type <(340 . "95")> ; expected ENTITYNAME
;;;     at [invalid DXF/XED data]");
;;; and differ on:
;;;   - 320-329: AutoCAD keeps them handle STRINGS (and refuses an ename
;;;     there: "bad DXF group"); BricsCAD treats them as pointers (ENAME
;;;     on read, a string refused);
;;;   - the null pointer: AutoCAD lists the named-object dictionary's
;;;     owner as (330 . <Entity name: 0>); BricsCAD omits the pair.
;;; Per product: BricsCAD dialects follow BricsCAD; every other dialect
;;; (autocad, clautolisp, strict, lax) follows AutoCAD, the normative
;;; reference. A string where an ename is required (or the reverse) is
;;; refused under the vendor dialects, as there; clautolisp and strict
;;; accept it (the pre-2.3.7 contract) with an [entmake-pointer-value]
;;; warning, lax accepts it silently -- the policy of %INVALID-INSERT-POLICY.
;;; (issues/closed/cador-entget-pointer-codes-are-handle-strings.issue)

(defun %group-code-integer (code)
  (and (realp code) (= code (round code)) (round code)))

(defun dxf-pointer-group-code-p (code)
  "True iff the DXF group CODE carries an object POINTER on every vendor
(an ID that ENTGET returns as an ENAME): 330-369, 390-399, 480-481."
  (let ((c (%group-code-integer code)))
    (and c (or (<= 330 c 369) (<= 390 c 399) (<= 480 c 481)))))

(defun dxf-arbitrary-handle-group-code-p (code)
  "True iff CODE is one of the 320-329 \"arbitrary object handle\" codes:
strings on AutoCAD, enames on BricsCAD (measured 2026-10-08)."
  (let ((c (%group-code-integer code)))
    (and c (<= 320 c 329))))

(defun %current-product ()
  "The vendor product of the active dialect (:autocad / :bricscad), or NIL
for clautolisp / strict / lax."
  (let ((dialect (ignore-errors
                  (clautolisp.autolisp-runtime:current-evaluation-dialect))))
    (and dialect (clautolisp.autolisp-reader:autolisp-dialect-product dialect))))

(defun %ename-group-code-p (code product)
  "True iff PRODUCT's ENTGET shows group CODE as an ENAME."
  (or (dxf-pointer-group-code-p code)
      (and (eq product :bricscad) (dxf-arbitrary-handle-group-code-p code))))

(defun %null-handle-p (value)
  (and (stringp value) (string= value "0")))

(defun pure-pair->al-pair (host pair &optional (product (%current-product)))
  "The AutoLISP view of one stored group-code PAIR, or :OMIT. An ename
code's handle string becomes the ENAME HANDLE->ENAME interns for it --
also for a handle naming no live object (an erased target: ENTGET of it
is nil, as on both vendors). The null handle \"0\" is (330 . <Entity
name: 0>) on AutoCAD and omitted on BricsCAD. Every other value goes
through PURE->AL-VALUE."
  (cond
    ((not (consp pair)) pair)
    ((and (%ename-group-code-p (car pair) product)
          (stringp (cdr pair))
          (plusp (length (cdr pair))))
     (if (and (eq product :bricscad) (%null-handle-p (cdr pair)))
         :omit
         (cons (car pair) (handle->ename host (cdr pair)))))
    (t (cons (car pair) (pure->al-value (cdr pair))))))

(defun pure-data->al-view (host data)
  "The AutoLISP view of the stored group-code list DATA: PURE-PAIR->AL-PAIR
on each top-level pair (an xdata (-3 ...) cell is not a pointer code, so
its 1005 handles stay strings)."
  (let ((product (%current-product)))
    (loop for pair in data
          for view = (pure-pair->al-pair host pair product)
          unless (eq view :omit) collect view)))

;;; The write side: ENTMAKE / ENTMAKEX / ENTMOD data.

(defun %al-pair-text (code value)
  "CODE . VALUE printed the way the vendors' error messages show it."
  (format nil "(~A . ~A)" code
          (typecase value
            (clautolisp.autolisp-runtime:autolisp-string
             (format nil "~S" (clautolisp.autolisp-runtime:autolisp-string-value value)))
            (string (format nil "~S" value))
            (clautolisp.autolisp-runtime:autolisp-ename
             (format nil "<Entity name: ~A>"
                     (clautolisp.autolisp-runtime:autolisp-ename-value value)))
            (t (princ-to-string value)))))

(defun %bad-pointer-pair (pair product)
  "PAIR (an AutoLISP group-code pair) if its value has the wrong kind for
PRODUCT's group-code typing -- a string where an ENAME is required, or an
ename in a 320-329 string code (AutoCAD) -- else NIL."
  (and (consp pair)
       (let ((code (car pair)) (value (cdr pair)))
         (cond
           ((%ename-group-code-p code product)
            (and (or (typep value 'clautolisp.autolisp-runtime:autolisp-string)
                     (stringp value))
                 pair))
           ((dxf-arbitrary-handle-group-code-p code)
            (and (typep value 'clautolisp.autolisp-runtime:autolisp-ename) pair))
           (t nil)))))

(defun emit-entmake-pointer-value-warning (operator-name pair)
  "Report `[entmake-pointer-value]' for PAIR in the data given to OPERATOR-NAME."
  (clautolisp.autolisp-runtime:report-dialect-warning
   "entmake-pointer-value"
   (list operator-name (%al-pair-text (car pair) (cdr pair)))
   :operator (string operator-name)))

(defun %vet-pointer-groups (data operator-name)
  "Apply the vendors' group-code typing to the AutoLISP DATA of an
ENTMAKE / ENTMAKEX / ENTMOD (top-level pairs; xdata is not concerned).
Under an AutoCAD or BricsCAD dialect a mistyped pair is an error, worded
as that vendor words it; the others proceed, after the report."
  (when (listp data)
    (let* ((product (%current-product))
           (bad (loop for pair in data
                      thereis (%bad-pointer-pair pair product))))
      (when bad
        (let ((action (%invalid-insert-action
                       (clautolisp.autolisp-runtime:current-evaluation-dialect-name))))
          (when (eq action :accept)
            (emit-entmake-pointer-value-warning operator-name bad))
          (when (eq action :reject)
            (if (eq product :bricscad)
                (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
                 :invalid-entity-data
                 "bad argument type <~A> ; expected ENTITYNAME at [invalid DXF/XED data]"
                 (%al-pair-text (car bad) (cdr bad)))
                (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
                 :invalid-entity-data
                 "bad DXF group: ~A"
                 (%al-pair-text (car bad) (cdr bad))))))))))

(defun al-data->pure (data operator-name &optional host)
  "Convert an AutoLISP DXF group-code list to a pure-CL list. The
integer group code of each pair is kept; the value is converted. HOST
lets the view-only groups be recognised (%DROP-VIEW-ONLY-GROUPS)."
  (unless (listp data)
    (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
     :invalid-entity-data
     "~A expects a DXF group-code list, got ~S."
     operator-name data))
  (clautolisp.drawing:with-one-text
   (mapcar (lambda (pair)
             (if (consp pair)
                 (cons (car pair) (al->pure-value (cdr pair)))
                 pair))
           (%drop-view-only-groups data host))))

(defun %with-long-text (entity view)
  "The list VIEW of ENTITY as ENTGET shows it: a long text of an MTEXT is in groups 3 of 250 characters, and the last part
in a group 1 (probe-long-texts.lsp)."
  (let* ((pair (and (eq :mtext (entity-handle-kind entity))
                    (find-if (lambda (pair) (and (consp pair) (group-code-equal-p (car pair) 1))) view)))
         (text (and pair (%com-string (cdr pair)))))
    (if (or (null text) (< (length text) 250))
        view
        (let ((fullp (zerop (mod (length text) 250))) (parts (clautolisp.drawing:mtext-parts text)))
          (when fullp
            (%report-entity-group "ENTGET" "an MTEXT whose text fills its last part of 250 characters" "that part is a group 1"
                                  "it is a group 3, and there is no group 1"))
          (append (ldiff view (member pair view))
                  (loop for (part . more) on parts
                        collect (cons (if (or more (and fullp (%bricscad-p))) 3 1) (%al-string part)))
                  (rest (member pair view)))))))

(defun %drop-view-only-groups (data &optional host)
  "DATA (an entmake / entmod list) without the groups ENTGET synthesizes
for the vendors' header (%VENDOR-HEADER-ORDER), so an (entmod (entget
e)) or (entmake (cdr (entget e))) round trip stores none of them: the
{ACAD_REACTORS ...} 102 groups (the drawing keeps ownership itself) and
a 330 naming a symbol-table record (a main-space entity's owner, which
the drawing keeps implicit)."
  ;; The 102 groups only in the HEADER, before the first 100 marker: after
  ;; it they are the object's data -- an XRECORD's (102 . \"{\") lists --
  ;; and stored as given (xrecord-102-payload-lost). An XRECORD's whole body
  ;; is data, its 330 pointers included, as are the boundaries a HATCH was made
  ;; from; another object's 330 is its owner
  ;; wherever it stands (a sequence's VERTEX / ATTRIB).
  (let ((in-group nil) (in-body nil) (out '())
        (own-pointers-p (%own-pointers-p data)))
    (dolist (pair data (nreverse out))
      (cond
        ((and in-body (or own-pointers-p (not (and (consp pair)
                                                   (group-code-equal-p (car pair) 330)))))
         (push pair out))
        (in-group
         (when (%reactor-group-end-p pair) (setf in-group nil)))
        ((%subclass-marker-p pair)
         (setf in-body t)
         (push pair out))
        ((%reactor-group-start-p pair)
         (setf in-group t))
        ((and (consp pair) (group-code-equal-p (car pair) 330)
              (typep (cdr pair) 'clautolisp.autolisp-runtime:autolisp-ename)
              (let ((value (clautolisp.autolisp-runtime:autolisp-ename-value (cdr pair))))
                (or (and (symbolp value) value)
                    (and host (%find-table-record-by-id host value))))))
        (t (push pair out))))))

;;; --- XData (extended data) helpers ------------------------------
;;;
;;; XData rides in an entity's group-code list as a single (-3 . groups)
;;; cell (DXF group -3), where GROUPS is a list of per-application
;;; groups, each an (APPNAME . xdata-pairs) list; the xdata pairs use
;;; group codes >= 1000 (1000 string, 1001 appname, 1002 brace, 1005
;;; handle, 1010 point, 1040 real, 1070 int16, 1071 int32, ...).
;;;
;;; The vendor contract: (entget ename) WITHOUT an application list
;;; suppresses xdata entirely; (entget ename '("APP" ...)) appends only
;;; the requested applications' xdata; the wildcard "*" requests all.

(defun xdata-cell-p (pair)
  "True iff PAIR is the (-3 . groups) xdata cell of an entity."
  (and (consp pair) (group-code-equal-p (car pair) -3)))

(defun %applist-names (applist)
  "Unwrap the AutoLISP application-name list APPLIST (a list of strings
/ autolisp-strings) to a list of CL strings. NIL yields NIL."
  (loop for item in applist
        collect (typecase item
                  (clautolisp.autolisp-runtime:autolisp-string
                   (clautolisp.autolisp-runtime:autolisp-string-value item))
                  (string item)
                  (t (princ-to-string item)))))

(defun %filter-xdata-groups (groups names)
  "GROUPS is the pure (APPNAME . pairs) list of an entity's xdata. Keep
only those whose APPNAME is requested by NAMES (a list of CL strings);
\"*\" requests all."
  (if (member "*" names :test #'string=)
      groups
      (remove-if-not (lambda (grp)
                       (and (consp grp) (stringp (car grp))
                            (member (car grp) names :test #'string-equal)))
                     groups)))

(defun %hidden-by-command-p (host entity)
  "Whether HIDEOBJECTS or ISOLATEOBJECTS hid ENTITY."
  (and (cador-hidden-objects host) (member (entity-handle-id entity) (cador-hidden-objects host) :test #'equal)))

(defun %with-weights-after-points (entity groups)
  "The GROUPS of a SPLINE as both products list them: the weight (41) of each control point after the point."
  (let ((weights (and (eq :spline (entity-handle-kind entity)) (remove 41 groups :key #'car :test-not #'eql))))
    (if (and weights (= (length weights) (count 10 groups :key #'car)))
        (loop for pair in groups
              unless (eql 41 (car pair)) collect pair
              when (eql 10 (car pair)) collect (pop weights))
        groups)))

(defun entity->al-view (host entity &optional applist)
  "The AutoLISP entget / entmake view of a stored ENTITY-HANDLE: the
(-1 . ename) head, the wrapped ordinary group codes, and — only when
APPLIST (a list of registered application names) is supplied — the
matching xdata appended as a trailing (-3 ...) cell. Without APPLIST
the xdata is suppressed, matching the vendor ENTGET contract. HOST
supplies the ename intern cache for the (-1 . ename) head."
  (let* ((data (if (clautolisp.drawing:dictionary-entity-p entity)
                   ;; listed in key order, as the CADs list a dictionary
                   (let ((data (clautolisp.drawing:dictionary-data-sorted (entity-handle-data entity))))
                     ;; BricsCAD does not show that a dictionary does not own its members
                     (if (%bricscad-p) (remove '(280 . 0) data :test #'equal) data))
                   (entity-handle-data entity)))
         (ordinary (remove-if #'xdata-cell-p data))
         ;; BricsCAD doesn't show that a solid has no history
         (ordinary (if (and (eq :3dsolid (entity-handle-kind entity)) (%bricscad-p)) (remove '(350 . "0") ordinary :test #'equal) ordinary))
         ;; a group lists those of its entities that are there
         (ordinary (if (eq :group (entity-handle-kind entity))
                       (remove-if (lambda (pair)
                                    (and (eql 340 (car pair)) (stringp (cdr pair))
                                         (null (safe-find-entity (cador-active-drawing host)
                                                                 (cdr pair)))))
                                  ordinary)
                       ordinary))
         ;; what HIDEOBJECTS hides has no group 60 in AutoCAD 2022, though SSGET finds one (probe-meshes-and-hidden.lsp)
         (ordinary (if (and (%hidden-by-command-p host entity)
                            (progn (%report-entity-group "ENTGET" "an entity that HIDEOBJECTS or ISOLATEOBJECTS hid" "no group 60" "(60 . 1)")
                                   (eq :autocad (%current-product))))
                       (remove-if (lambda (pair) (and (consp pair) (eql 60 (car pair)))) ordinary)
                       ordinary))
         (ordinary (%with-weights-after-points entity ordinary))
         ;; AutoCAD shows the ACIS data enciphered
         (ordinary (if (and (clautolisp.drawing:acis-entity-p ordinary) (eq :autocad (%current-product)))
                       (mapcar (lambda (pair)
                                 (if (and (consp pair) (member (car pair) '(1 3)) (stringp (cdr pair)))
                                     (cons (car pair) (clautolisp.drawing:acis-turned-line (cdr pair)))
                                     pair))
                               ordinary)
                       ordinary))
         (xdata-cell (find-if #'xdata-cell-p data))
         (names (%applist-names applist))
         (kept (and xdata-cell names
                    (%filter-xdata-groups (cdr xdata-cell) names))))
    (append
     (list (cons -1 (handle->ename host (entity-handle-id entity))))
     (%with-long-text entity (%vendor-header-order host entity (pure-data->al-view host ordinary)))
     (when kept
       (list (cons -3 (pure->al-value kept)))))))

;;; --- The entget header: -1 0 5 [102 ...] 330 ---------------------
;;;
;;; cador-entget-owner-and-header-layout. Measured (entget-pointers
;;; probe, section 10, BricsCAD V26 macOS job 17397066992): every
;;; entget view starts -1 0 5, then the {ACAD_REACTORS ...} group of an
;;; object owned by a dictionary, then the owner 330, then the rest --
;;;   LINE in model space     -1 0 5 330 100 67 410 8 100 10 11 210
;;;   free XRECORD            -1 0 5 100 280 ...
;;;   XRECORD after dictadd   -1 0 5 102 330 102 330 100 280 ...
;;; and a main-space entity's 330 is its space's BLOCK_RECORD. cador
;;; stored (5 . handle) first and left a main-space entity's owner
;;; implicit, so its view read -1 5 0 ... with no 330.

(defun %reactor-group-start-p (pair)
  "PAIR opens a NAMED 102 group, {ACAD_REACTORS / {ACAD_XDICTIONARY /
{APPNAME: the header groups. A bare \"{\" is no header group but data -- an
XRECORD's list delimiter (SCHMS's xdata_codec), which ENTMAKE must keep
(xrecord-102-payload-lost)."
  (and (consp pair) (group-code-equal-p (car pair) 102)
       (let ((v (cdr pair)))
         (and (typep v 'clautolisp.autolisp-runtime:autolisp-string)
              (let ((s (clautolisp.autolisp-runtime:autolisp-string-value v)))
                (and (> (length s) 1) (char= #\{ (char s 0))))))))

(defun %subclass-marker-p (pair)
  "PAIR is a (100 . marker): the header groups are all before the first."
  (and (consp pair) (group-code-equal-p (car pair) 100)))

(defun %reactor-group-end-p (pair)
  (and (consp pair) (group-code-equal-p (car pair) 102)
       (let ((v (cdr pair)))
         (and (typep v 'clautolisp.autolisp-runtime:autolisp-string)
              (string= "}" (clautolisp.autolisp-runtime:autolisp-string-value v))))))

(defun %synthesized-owner-ename (host entity)
  "The ENAME of the BLOCK_RECORD owning the graphical ENTITY -- its
space's (*Model_Space when unspecified) or its block definition's -- or
NIL for a non-graphical object or an unknown record."
  (let* ((type (%data-type-string (entity-handle-data entity)))
         (family (and type (clautolisp.drawing:find-entity-family type))))
    (when (if family
              (clautolisp.drawing:entity-family-graphical-p family)
              (%layered-type-p type))
      (let ((record (cador-find-table-record
                     host :block-record
                     (or (entity-handle-block entity) "*Model_Space"))))
        (and record (table-record->ename host record))))))

(defun %dictionary-owner-p (host owner-ename)
  "True iff OWNER-ENAME names a live dictionary of the active drawing."
  (let ((id (and (typep owner-ename 'clautolisp.autolisp-runtime:autolisp-ename)
                 (clautolisp.autolisp-runtime:autolisp-ename-value owner-ename))))
    (and (stringp id)
         (handler-case (clautolisp.drawing:find-dictionary
                        (cador-active-drawing host) id)
           (clautolisp.drawing:drawing-error () nil)))))

(defun %header-groups-in-order (groups)
  "GROUPS, the pairs of the 102 groups of an entity, with the extension dictionary first on AutoCAD and the reactors
first on BricsCAD (probe-dimension-associations.lsp)."
  (let* ((marker (if (%bricscad-p) "{ACAD_REACTORS" "{ACAD_XDICTIONARY"))
         (from (member-if (lambda (pair) (and (%reactor-group-start-p pair) (string= marker (%view-marker-name pair))))
                          groups))
         (after (rest (member-if #'%reactor-group-end-p from))))
    (append (ldiff from after) (ldiff groups from) after)))

(defun %vendor-header-order (host entity view)
  "VIEW (the entget pairs after -1) reordered 0 5 [102 groups] 330 rest,
the rest in stored order; the owner 330 synthesized for a graphical
entity that stores none, and the {ACAD_REACTORS (330 . dict)} group for
an object a dictionary owns."
  (let ((zero nil) (five nil) (reactors '()) (owner nil) (rest '())
        (in-group nil) (in-body nil)
        (own-pointers-p (%own-pointers-p view)))
    (dolist (pair view)
      (cond
        ;; past the first 100 marker a 102 group is the object's own data, as
        ;; stored (an XRECORD's lists), and so are the 330 of an XRECORD and those
        ;; of a HATCH, the entities its boundaries were made from
        ((and in-body (not in-group) (consp pair)
              (or (group-code-equal-p (car pair) 102)
                  (and own-pointers-p (group-code-equal-p (car pair) 330))))
         (push pair rest))
        (in-group
         (push pair reactors)
         (when (%reactor-group-end-p pair) (setf in-group nil)))
        ((and (not in-body) (%subclass-marker-p pair))
         (setf in-body t)
         (push pair rest))
        ((%reactor-group-start-p pair)
         (push pair reactors)
         (setf in-group t))
        ((and (null zero) (consp pair) (group-code-equal-p (car pair) 0))
         (setf zero pair))
        ((and (null five) (consp pair) (group-code-equal-p (car pair) 5))
         (setf five pair))
        ((and (null owner) (consp pair) (group-code-equal-p (car pair) 330))
         (setf owner pair))
        (t (push pair rest))))
    (setf reactors (%header-groups-in-order (nreverse reactors))
          rest (nreverse rest))
    (unless owner
      (let ((ename (%synthesized-owner-ename host entity)))
        (when ename (setf owner (cons 330 ename)))))
    (when (and owner
               (notany (lambda (p) (and (%reactor-group-start-p p)
                                        (string= "{ACAD_REACTORS" (%view-marker-name p))))
                       reactors)
               (%dictionary-owner-p host (cdr owner)))
      ;; beside a stored {ACAD_XDICTIONARY} group: after it on AutoCAD (its
      ;; Model layout: 5 102 360 102 102 330 102 330), before it on BricsCAD
      ;; (its view styles: 5 102 330 102 102 360 102 330) -- section 12
      (let ((group (list (cons 102 (clautolisp.autolisp-runtime:make-autolisp-string
                                    "{ACAD_REACTORS"))
                         (cons 330 (cdr owner))
                         (cons 102 (clautolisp.autolisp-runtime:make-autolisp-string "}")))))
        (setf reactors (if (eq (%current-product) :bricscad)
                           (append group reactors)
                           (append reactors group)))))
    ;; Where the owner goes is the one point the vendors disagree on
    ;; (entget-pointers section 10, AutoCAD 2022 job 17398575906): AutoCAD
    ;; lists it BEFORE the handle -- -1 0 330 5 100 ... -- unless a 102
    ;; group precedes it (a dictionary member: -1 0 5 102 330 102 330 100,
    ;; as on BricsCAD); BricsCAD always -1 0 5 [102 ...] 330. BricsCAD
    ;; dialects follow BricsCAD, every other dialect AutoCAD, the normative
    ;; reference (as for the pointer codes above).
    (setf rest (%vendor-body-order host entity rest))
    ;; a SEQEND names its run's header in -2, as its owner (AutoCAD 2022 and
    ;; BricsCAD V25, probe entity-defaults 2026-10-27)
    (when (and owner (equalp "SEQEND" (%data-type-string (entity-handle-data entity)))
               (not (find -2 rest :key #'%view-code)))
      (setf rest (append rest (list (cons -2 (cdr owner))))))
    (if (or reactors (eq (%current-product) :bricscad))
        (append (and zero (list zero))
                (and five (list five))
                reactors
                (and owner (list owner))
                rest)
        (append (and zero (list zero))
                (and owner (list owner))
                (and five (list five))
                rest))))

;;; --- The entget body: AcDbEntity, the common groups, then each subclass --
;;;
;;; cador-entget-subclass-layout-and-record-pointers, items 1 and 2.
;;; Measured (entget-pointers section 10; BricsCAD V26 macOS job 17397066992,
;;; AutoCAD 2022 job 17436788251 -- the two agree after the header):
;;;   LINE    ... 100 67 410 8 100 10 11 210
;;;   CIRCLE  ... 100 67 410 8 100 10 40 210
;;;   TEXT    ... 100 67 410 8 100 10 40 1 50 41 51 7 71 72 11 210 100 73
;;;   INSERT  ... 100 67 410 8 100 2 10 41 42 43 50 70 71 44 45 210
;;; cador stored the type's groups first and both markers at the end, and
;;; listed no 67 / 410 / 210. The VIEW is reordered here; nothing is stored,
;;; and the defaults it shows are the DXF reference's, for the measured
;;; types only. ARC, POINT, ATTRIB and ATTDEF follow the DXF reference's
;;; subclass split, unmeasured; any other graphical entity gets AcDbEntity
;;; and the common groups first, then its own markers and groups as stored.

(defparameter *entget-common-codes*
  '(67 410 8 6 62 370 48 60 420 430 440 390 284 347 92 310)
  "The AcDbEntity groups, in the order BricsCAD lists them.")

(defun %entget-common-codes ()
  ;; AutoCAD: probe-dimension-variables-and-mlines.lsp, probe-table-entities.lsp
  (if (%bricscad-p) *entget-common-codes* '(67 410 8 62 6 420 430 440 48 60 370 390 284 347 92 310)))

(defparameter *entget-type-layout*
  ;; TYPE -> ((MARKER CODE...) ...), each code in the order listed; DEFAULTS
  ;; per type, synthesized when absent (measured types only).
  '(("LINE"    ("AcDbLine" 39 10 11 210))
    ("POINT"   ("AcDbPoint" 10 39 210 50))
    ("CIRCLE"  ("AcDbCircle" 39 10 40 210))
    ("ARC"     ("AcDbCircle" 39 10 40 210) ("AcDbArc" 50 51))
    ("TEXT"    ("AcDbText" 39 10 40 1 50 41 51 7 71 72 11 210) ("AcDbText" 73 74))
    ("ATTDEF"  ("AcDbText" 39 10 40 1 50 41 51 7 71 72 11 210)
               ("AcDbAttributeDefinition" 3 2 70 73 74 280))
    ("ATTRIB"  ("AcDbText" 39 10 40 1 50 41 51 7 71 72 11 210)
               ("AcDbAttribute" 2 70 73 74 280))
    ("INSERT"  ("AcDbBlockReference" 66 2 10 41 42 43 50 70 71 44 45 210))
    ("INSERT AcDbMInsertBlock" ("AcDbMInsertBlock" 66 2 10 41 42 43 50 70 71 44 45 210))
    ;; 2026-12-23 (probe-activex-step2d.lsp, both products)
    ("POLYLINE AcDb3dPolyline" ("AcDb3dPolyline" 66 10 70 40 41 210 71 72 73 74 75))
    ("VERTEX AcDb3dPolylineVertex" ("AcDbVertex")
     ("AcDb3dPolylineVertex" 10 40 41 42 70 50 71 72 73 74))
    ;; the same day (probe-activex-step2m.lsp)
    ("POLYLINE AcDbPolygonMesh" ("AcDbPolygonMesh" 66 10 70 40 41 210 71 72 73 74 75))
    ("POLYLINE AcDbPolyFaceMesh" ("AcDbPolyFaceMesh" 66 10 70 40 41 210 71 72 73 74 75))
    ("VERTEX AcDbPolygonMeshVertex" ("AcDbVertex")
     ("AcDbPolygonMeshVertex" 10 40 41 42 70 50 71 72 73 74))
    ("VERTEX AcDbPolyFaceMeshVertex" ("AcDbVertex")
     ("AcDbPolyFaceMeshVertex" 10 40 41 42 70 50 71 72 73 74))
    ("VERTEX AcDbFaceRecord" ("AcDbFaceRecord" 10 40 41 42 70 50 71 72 73 74))
    ;; probe entity-defaults, 2026-10-27 (both products); a SPLINE's repeated
    ;; 40 / 10 follow its own groups
    ("ELLIPSE" ("AcDbEllipse" 10 11 210 40 41 42))
    ("SPLINE"  ("AcDbSpline" 210 70 71 72 73 74 42 43))
    ("3DFACE"  ("AcDbFace" 10 11 12 13 70))))

(defparameter *entget-type-trailing*
  ;; TYPE -> codes listed after everything else (its repeated groups
  ;; included), with their defaults: an LWPOLYLINE's 210 follows its vertices
  '(("LWPOLYLINE" 210)))

(defparameter *entget-type-defaults*
  ;; (TYPE (CODE . VALUE) ...), pure values; a point is a list of reals.
  '(("LINE"   (210 0.0d0 0.0d0 1.0d0))
    ("CIRCLE" (210 0.0d0 0.0d0 1.0d0))
    ("TEXT"   (50 . 0.0d0) (41 . 1.0d0) (51 . 0.0d0) (7 . "Standard") (71 . 0) (72 . 0)
              (11 0.0d0 0.0d0 0.0d0) (210 0.0d0 0.0d0 1.0d0) (73 . 0))
    ("INSERT AcDbMInsertBlock" (210 0.0d0 0.0d0 1.0d0))
    ("INSERT" (41 . 1.0d0) (42 . 1.0d0) (43 . 1.0d0) (50 . 0.0d0) (70 . 0) (71 . 0)
              (44 . 0.0d0) (45 . 0.0d0) (210 0.0d0 0.0d0 1.0d0))
    ;; Measured 2026-10-27 (probe entity-defaults: ENTMAKEX of the required
    ;; codes only; AutoCAD 2022 job 17509517024, BricsCAD V25 17509517028):
    ("POINT"   (210 0.0d0 0.0d0 1.0d0) (50 . 0.0d0))
    ("ARC"     (210 0.0d0 0.0d0 1.0d0))
    ("ELLIPSE" (210 0.0d0 0.0d0 1.0d0))
    ("SPLINE"  (210 0.0d0 0.0d0 1.0d0) (74 . 0))
    ;; MTEXT 42 / 43, the width and the height of the text: %MTEXT-EXTENT-GROUPS
    ("MTEXT"   (41 . 0.0d0) (46 . 0.0d0) (71 . 1) (7 . "Standard") (210 0.0d0 0.0d0 1.0d0)
               (11 1.0d0 0.0d0 0.0d0) (50 . 0.0d0) (73 . 1) (44 . 1.0d0))
    ("3DFACE"  (70 . 0))
    ("ATTDEF"  (50 . 0.0d0) (41 . 1.0d0) (51 . 0.0d0) (7 . "Standard") (71 . 0) (72 . 0)
               (11 0.0d0 0.0d0 0.0d0) (210 0.0d0 0.0d0 1.0d0) (73 . 0) (74 . 0) (280 . 0))
    ("ATTRIB"  (50 . 0.0d0) (41 . 1.0d0) (51 . 0.0d0) (7 . "Standard") (71 . 0) (72 . 0)
               (11 0.0d0 0.0d0 0.0d0) (210 0.0d0 0.0d0 1.0d0) (73 . 0) (74 . 0) (280 . 0))
    ("LWPOLYLINE" (210 0.0d0 0.0d0 1.0d0))
    ("SOLID"   (210 0.0d0 0.0d0 1.0d0))
    ("TRACE"   (210 0.0d0 0.0d0 1.0d0))
    ("POLYLINE" (210 0.0d0 0.0d0 1.0d0))
    ("POLYLINE AcDb3dPolyline" (40 . 0.0d0) (41 . 0.0d0) (210 0.0d0 0.0d0 1.0d0) (71 . 0)
                               (72 . 0) (73 . 0) (74 . 0) (75 . 0))
    ("VERTEX AcDb3dPolylineVertex" (40 . 0.0d0) (41 . 0.0d0) (42 . 0.0d0) (50 . 0.0d0)
                                   (71 . 0) (72 . 0) (73 . 0) (74 . 0))
    ("POLYLINE AcDbPolygonMesh"
     (40 . 0.0d0) (41 . 0.0d0) (210 0.0d0 0.0d0 1.0d0) (71 . 0)
     (72 . 0) (73 . 0) (74 . 0) (75 . 0))
    ("POLYLINE AcDbPolyFaceMesh"
     (40 . 0.0d0) (41 . 0.0d0) (210 0.0d0 0.0d0 1.0d0) (71 . 0)
     (72 . 0) (73 . 0) (74 . 0) (75 . 0))
    ("VERTEX AcDbPolygonMeshVertex"
     (40 . 0.0d0) (41 . 0.0d0) (42 . 0.0d0) (50 . 0.0d0) (71 . 0) (72 . 0)
     (73 . 0) (74 . 0))
    ("VERTEX AcDbPolyFaceMeshVertex"
     (40 . 0.0d0) (41 . 0.0d0) (42 . 0.0d0) (50 . 0.0d0) (71 . 0) (72 . 0)
     (73 . 0) (74 . 0))
    ("VERTEX AcDbFaceRecord"
     (40 . 0.0d0) (41 . 0.0d0) (42 . 0.0d0) (50 . 0.0d0) (71 . 0) (72 . 0)
     (73 . 0))))

;;; Where AutoCAD and BricsCAD differ (same probe): (PRODUCT TYPE ...),
;;; replacing the type's layout / added to its defaults under that product.
(defparameter *entget-type-layout-by-product*
  '((:autocad "SOLID"    ("AcDbTrace" 10 11 12 13 39 210))
    (:bricscad "SOLID"   ("AcDbTrace" 10 11 12 13 210))
    (:autocad "TRACE"    ("AcDbTrace" 10 11 12 13 39 210))
    (:bricscad "TRACE"   ("AcDbTrace" 10 11 12 13 210))
    (:autocad "POLYLINE" ("AcDb2dPolyline" 66 10 39 70 40 41 210 71 72 73 74 75))
    (:bricscad "POLYLINE" ("AcDb2dPolyline" 66 10 39 70 40 41 71 72 73 74 210 75))
    (:autocad "VERTEX"   ("AcDbVertex") ("AcDb2dVertex" 10 40 41 42 91 70 50))
    (:bricscad "VERTEX"  ("AcDbVertex") ("AcDb2dVertex" 10 40 41 42 70 50))
    ;; AutoCAD lists a first 280 (the attribute's version) before the tag
    (:autocad "ATTDEF"   ("AcDbText" 39 10 40 1 50 41 51 7 71 72 11 210)
                         ("AcDbAttributeDefinition" 280 3 2 70 73 74 280))
    (:autocad "ATTRIB"   ("AcDbText" 39 10 40 1 50 41 51 7 71 72 11 210)
                         ("AcDbAttribute" 280 2 70 73 74 280))
    (:autocad "MTEXT"    ("AcDbMText" 10 40 41 46 71 72 1 7 210 11 42 43 50 73 44))
    (:bricscad "MTEXT"   ("AcDbMText" 10 40 41 46 71 72 1 7 210 11 42 43 50 73 44 75))))

(defparameter *entget-type-defaults-by-product*
  '((:autocad "SOLID"   (39 . 0.0d0))
    (:autocad "TRACE"   (39 . 0.0d0))
    (:autocad "VERTEX"  (91 . 0))
    (:autocad "VERTEX AcDbFaceRecord" (74 . 0))
    (:autocad "SPLINE"  (42 . 1.0d-9) (43 . 1.0d-10))
    (:bricscad "SPLINE" (42 . 1.0d-7) (43 . 1.0d-7))
    (:autocad "MTEXT"   (72 . 5))
    (:bricscad "MTEXT"  (72 . 1) (75 . 0))))

(defun %entget-type-layout (type product)
  (or (cdr (assoc-if (lambda (key) (and (eq (first key) product) (string= (second key) type)))
                     (mapcar (lambda (e) (cons (list (first e) (second e)) (cddr e)))
                             *entget-type-layout-by-product*)))
      (cdr (assoc type *entget-type-layout* :test #'string=))))

(defun %entget-type-defaults (type product)
  (append (cddr (find-if (lambda (e) (and (eq (first e) product) (string= (second e) type)))
                         *entget-type-defaults-by-product*))
          (cdr (assoc type *entget-type-defaults* :test #'string=))))

(defun %al-default-pair (code value)
  (cons code (if (stringp value)
                 (clautolisp.autolisp-runtime:make-autolisp-string value)
                 (if (consp value) (copy-list value) value))))

(defun %view-code (pair)
  (and (consp pair) (%group-code-integer (car pair))))

(defparameter *entget-types-as-stored*
  '("HATCH" "LEADER" "MULTILEADER" "SHAPE" "DIMENSION" "ARC_DIMENSION" "LARGE_RADIAL_DIMENSION" "TOLERANCE" "MLINE" "WIPEOUT" "IMAGE"
    "ACAD_TABLE" "MPOLYGON" "VIEWPORT" "LIGHT" "OLE2FRAME" "MESH" "HELIX" "3DSOLID" "REGION" "BODY" "SURFACE"
    "SECTIONOBJECT" "PLANESURFACE" "EXTRUDEDSURFACE" "LOFTEDSURFACE" "REVOLVEDSURFACE" "SWEPTSURFACE" "NURBSURFACE")
  "Types without an entity family listed with the common groups first, then as they are
stored: they have several classes, or codes that repeat (2026-12-23, both products,
probe-activex-step2d.lsp and -step2e.lsp).")

(defun %entity-space-groups (entity)
  "The groups 67 and 410 of ENTITY, by the block it is in."
  (let ((owner (entity-handle-block entity)))
    (cond ((or (null owner) (string-equal owner "*Model_Space"))
           (list (cons 67 0) (%al-default-pair 410 "Model")))
          ((%paper-block-name-p owner)
           (list (cons 67 1) (%al-default-pair 410 (%entity-layout-name entity))))
          (t '()))))

(defun %stored-body-order (entity rest)
  "REST with the AcDbEntity marker and the common groups first; what follows the marker of
the entity's own class keeps its order."
  (let* ((own (member-if (lambda (pair)
                           (and (eql 100 (%view-code pair))
                                (not (string-equal "AcDbEntity" (%view-marker-name pair)))))
                         rest))
         (before (ldiff rest own))
         ;; put after the entity was made; their codes have no other meaning there, but for the 62 of a section and the 48 of a
         ;; surface that was swept
         (late (remove-if-not (lambda (pair)
                                (member (%view-code pair) (case (entity-handle-kind entity)
                                                            (:sectionobject '(8 6 370 48 60 420))
                                                            ((:extrudedsurface :sweptsurface) '(8 6 62 370 60 420))
                                                            (t '(8 6 62 370 48 60 420)))))
                              own))
         (common (append (remove-if (lambda (pair) (eql 100 (%view-code pair))) before) late)))
    (if (null own)
        rest
        (append (list (cons 100 (clautolisp.autolisp-runtime:make-autolisp-string "AcDbEntity")))
                (loop for code in (%entget-common-codes)
                      append (remove code common :key #'%view-code :test-not #'eql)
                      when (eql code 410)
                        append (and (notany (lambda (pair) (member (%view-code pair) '(67 410)))
                                            common)
                                    (%entity-space-groups entity)))
                (remove-if (lambda (pair) (member (%view-code pair) *entget-common-codes*)) common)
                (remove-if (lambda (pair) (member pair late :test #'eq)) own)))))

(defun %entget-layout-type (entity type)
  "TYPE, or the key of the layout of one of its other classes: \"TYPE CLASS\"."
  (let ((flags (or (%entity-group-value entity 70) 0)))
    (cond ((not (integerp flags)) type)
          ((and (string= type "POLYLINE") (logtest 8 flags)) "POLYLINE AcDb3dPolyline")
          ((and (string= type "POLYLINE") (logtest 16 flags)) "POLYLINE AcDbPolygonMesh")
          ((and (string= type "POLYLINE") (logtest 64 flags)) "POLYLINE AcDbPolyFaceMesh")
          ((and (string= type "VERTEX") (logtest 32 flags)) "VERTEX AcDb3dPolylineVertex")
          ((and (string= type "VERTEX") (= 192 (logand 192 flags)))
           "VERTEX AcDbPolyFaceMeshVertex")
          ((and (string= type "VERTEX") (logtest 128 flags)) "VERTEX AcDbFaceRecord")
          ((and (string= type "VERTEX") (logtest 64 flags)) "VERTEX AcDbPolygonMeshVertex")
          ((string= type "INSERT")
           (let* ((marker (cdr (find 100 (entity-handle-data entity) :from-end t
                                     :key (lambda (pair) (and (consp pair) (car pair))))))
                  (key (format nil "~A ~A" type marker)))
             (if (assoc key *entget-type-layout* :test #'string=) key type)))
          (t type))))

(defun %mtext-angle (entity direction)
  "The angle of the DIRECTION of an MTEXT in its plane."
  (let ((v (%world->plane (%plane-axes (%3d (or (%entity-group-value entity 210) '(0 0 1))))
                          (%3d direction))))
    (mod (atan (second v) (first v)) (* 2 pi))))

;;; The direction of an MTEXT, measured 2026-12-24 (probe-mtext-direction.lsp, and
;;; probe-ucs-command-4.lsp): AutoCAD 2022, BricsCAD V25.2 and V27.1. Of the 11 and the 50 given,
;;; the last one counts; ENTMOD does not look at an 11 alone. On AutoCAD the 50 is from the x axis
;;; of the UCS when the text is parallel to it; on both the property Rotation is.

(defun %mtext-ucs-turn (host normal property-p)
  "The angle from which the 50, or with PROPERTY-P the Rotation, of an MTEXT of this NORMAL goes."
  (destructuring-bind (origin x y) (funcall '%ucs-frame host)
    (declare (ignore origin))
    (let ((bricscad (eq (%current-product) :bricscad))
          (across (%world->plane (%plane-axes (%3d normal)) x)))
      (if (or (and bricscad (not property-p))
              (< (%vlen (%flat across)) 1d-9)
              (and (not bricscad)
                   (< 1d-9 (%vlen (%v- (%cross-product x y) (%vunit (%3d normal)))))))
          0.0d0
          (%num (atan (second across) (first across)))))))

(defun %mtext-direction-at (normal angle)
  "The direction of an MTEXT turned by ANGLE in its plane."
  (%tidy (%plane->world (%plane-axes (%3d normal)) (%spatial (%direction angle)))))

(defun %normalise-mtext-direction (host pure &optional modified)
  "PURE, the groups of an MTEXT given to ENTMAKE, or to ENTMOD for the entity MODIFIED, with
its direction in 11 only; other data unchanged."
  (flet ((code-p (code) (lambda (pair) (and (consp pair) (group-code-equal-p (car pair) code)))))
    (let ((given (find-if (lambda (pair) (or (funcall (code-p 11) pair) (funcall (code-p 50) pair)))
                          pure :from-end t)))
      (if (or (null given)
              (not (equalp "MTEXT" (or (%data-type-string pure)
                                       (and modified (%data-type-string (entity-handle-data modified)))))))
          pure
          (let ((normal (or (%pure-group pure 210)
                            (and modified (%entity-group-value modified 210))
                            '(0 0 1)))
                (angle (and (funcall (code-p 50) given) (realp (cdr given)) (%num (cdr given)))))
            (cond
              (angle
               (remove-if (code-p 50)
                          (%pure-set-group (remove-if (code-p 11) pure) 11
                                           (%mtext-direction-at
                                            normal (+ angle (%mtext-ucs-turn host normal nil))))))
              ((and modified (notany (code-p 50) pure)) (remove-if (code-p 11) pure))
              (t
               (let ((way (and (consp (cdr given)) (every #'realp (cdr given)) (%3d (cdr given)))))
                 (remove-if (code-p 50)
                            (if (and way (plusp (%vlen way)))
                                (%pure-set-group pure 11 (%tidy (%vunit way)))
                                pure))))))))))

(defun %mtext-data-extents (data)
  "The groups 42 and 43 of the MTEXT DATA, the size of its text, when we know it: only the
metrics of the Standard style are measured."
  (when (string-equal "Standard" (or (%com-string (%group data 7)) "Standard"))
    (multiple-value-bind (width height)
        (%mtext-extents (or (%com-string (%group data 1)) "") (%num (%group data 40 1.0d0))
                        (%num (%group data 41 0.0d0))
                        :exact (eql 2 (%group data 73 1)) :factor (%num (%group data 44 1.0d0)))
      (and width (list (cons 42 width) (cons 43 height))))))

(defun %mtext-extent-groups (entity) (%mtext-data-extents (entity-handle-data entity)))

(defun %vendor-body-order (host entity rest)
  "REST, the entget view after the header, as the products order it: the lines of an attribute come last."
  (if (member (entity-handle-kind entity) '(:attrib :attdef))
      (multiple-value-bind (own lines) (clautolisp.drawing:attribute-parts rest)
        (append (%vendor-class-order host entity own) (and lines (%lines-in-order host entity lines))))
      (%vendor-class-order host entity rest)))

(defun %lines-in-order (host attribute lines)
  "The LINES, groups for ENTGET, of ATTRIBUTE as the products order and complete them: like the groups of an MTEXT."
  (let* ((marker (member 101 lines :key #'%view-code))
         (shown (funcall '%lines-of-attribute attribute t))
         ;; the size of the text is what it is now, whatever the groups 42 and 43 said
         (all (%vendor-class-order host shown (if (%mtext-extent-groups shown)
                                                  (remove-if (lambda (pair) (member (%view-code pair) '(42 43))) (rest marker))
                                                  (rest marker)))))
    (append (if (%bricscad-p)
                '()
                (subseq (nth-value 1 (clautolisp.drawing:attribute-parts
                                      (clautolisp.drawing:joined-attribute (%own-groups attribute) (list (first marker)))))
                        0 3))
            (list (first marker))
            (rest (member-if (lambda (pair) (and (eql 100 (%view-code pair)) (string-equal "AcDbMText" (%view-marker-name pair)))) all)))))

(defun %vendor-class-order (host entity rest)
  "REST (the entget view after the header) laid out as the vendors do for a
graphical ENTITY: (100 . \"AcDbEntity\"), the common groups, then each
subclass marker followed by its groups; the measured defaults shown when
absent. Non-graphical objects and unknown types are left as they are."
  (let* ((type (%data-type-string (entity-handle-data entity)))
         (family (and type (clautolisp.drawing:find-entity-family type))))
    (if (not (and family (clautolisp.drawing:entity-family-graphical-p family)))
        (if (member type *entget-types-as-stored* :test #'equalp)
            (%stored-body-order entity rest)
            rest)
        (let* ((up (%entget-layout-type entity (string-upcase type)))
               ;; the non-vendor dialects follow AutoCAD
               (product (or (%current-product) :autocad))
               (layout (%entget-type-layout up product))
               (defaults (%entget-type-defaults up product))
               ;; the angle of an MTEXT is that of its direction
               (normal (or (%entity-group-value entity 210) '(0 0 1)))
               (direction (and (string= up "MTEXT")
                               (or (%entity-group-value entity 11)
                                   (%mtext-direction-at
                                    normal (%num (or (%entity-group-value entity 50) 0))))))
               (defaults (if direction
                             (list* (cons 50 (- (%mtext-angle entity direction)
                                                (%mtext-ucs-turn host normal nil)))
                                    (cons 11 direction)
                                    defaults)
                             defaults))
               ;; a SPLINE that is not in a plane has no normal
               (defaults (if (and (string= up "SPLINE")
                                  (integerp (%entity-group-value entity 70))
                                  (not (logtest 8 (%entity-group-value entity 70))))
                             (remove 210 defaults :key #'car)
                             defaults))
               (defaults (if (string= up "MTEXT")
                             (append (%mtext-extent-groups entity) defaults)
                             defaults))
               ;; the second point of a TEXT without one is at the height of the first
               (first-point (and (member up '("TEXT" "ATTDEF" "ATTRIB") :test #'string=)
                                 (%entity-group-value entity 10)))
               (defaults (if (and (consp first-point) (third first-point))
                             (acons 11 (list 0.0d0 0.0d0 (%num (third first-point))) defaults)
                             defaults))
               (trailing (cdr (assoc up *entget-type-trailing* :test #'string=)))
               (markers (remove-if-not (lambda (pair) (eql 100 (%view-code pair))) rest))
               (others (remove-if (lambda (pair)
                                    (or (member (%view-code pair) '(67 100 410))
                                        (and direction (eql 50 (%view-code pair)))))
                                  rest))
               (space-groups (%entity-space-groups entity))
               (used '()))
          (labels ((take (code)
                     ;; the stored pair for CODE (not yet used), or NIL
                     (let ((pair (find-if (lambda (p) (and (eql code (%view-code p))
                                                           (not (member p used :test #'eq))))
                                          others)))
                       (when pair (push pair used))
                       pair))
                   (take-or-default (code defaults)
                     (or (take code)
                         (let ((d (assoc code defaults)))
                           (and d (%al-default-pair code (cdr d))))))
                   (marker (name)
                     (cons 100 (clautolisp.autolisp-runtime:make-autolisp-string name))))
            (let* ((common
                     (loop for code in (%entget-common-codes)
                           for pair = (or (take code)
                                          (assoc code space-groups))
                           when pair collect pair))
                   (segments
                     (loop for (name . codes) in layout
                           collect (cons (marker name)
                                         (loop for code in codes
                                               for pair = (take-or-default code defaults)
                                               when pair collect pair))))
                   (tail (loop for code in trailing
                               for pair = (take-or-default code defaults)
                               when pair collect pair))
                   (leftover (remove-if (lambda (p) (member p used :test #'eq)) others)))
              (append (list (marker "AcDbEntity"))
                      common
                      (if segments
                          ;; groups the layout does not name stay in the first
                          ;; subclass, after its own
                          (append (first segments) leftover
                                  (apply #'append (rest segments)))
                          (append (remove-if (lambda (p)
                                               (string-equal "AcDbEntity" (%view-marker-name p)))
                                             markers)
                                  leftover))
                      tail)))))))

(defun %view-marker-name (pair)
  (let ((v (cdr pair)))
    (if (typep v 'clautolisp.autolisp-runtime:autolisp-string)
        (clautolisp.autolisp-runtime:autolisp-string-value v)
        "")))

(defun extract-modified-handle (data operator-name &optional host)
  "Return the hex handle of the entity DATA refers to, from its
(-1 . <ENAME>) entry, signalling :invalid-entity-data if missing (and,
given HOST, :cross-document-dereference for another drawing's ename)."
  (dolist (pair data)
    (when (and (consp pair) (group-code-equal-p (car pair) -1)
               (typep (cdr pair) 'clautolisp.autolisp-runtime:autolisp-ename))
      (return-from extract-modified-handle
        (ename->handle (cdr pair) operator-name host))))
  (clautolisp.autolisp-runtime:signal-autolisp-runtime-error
   :invalid-entity-data
   "~A requires the modified entity's (-1 . <ENAME>) entry in the data list."
   operator-name))

;;; --- Compatibility helpers (kept; used by selection-api etc.) ----

(defun cador-allocate-handle (host)
  "Allocate the next hex handle string for HOST's active drawing and
bump its seed. Retained for API compatibility; the entity methods now
let clautolisp.drawing:ADD-ENTITY allocate internally."
  (format nil "~X" (clautolisp.drawing:allocate-handle
                    (cador-active-drawing host))))

(defun safe-find-entity (drawing handle &key include-deleted)
  "Like clautolisp.drawing:find-entity, but a malformed handle (one
that is not valid hexadecimal — e.g. a fabricated ENAME or HANDENT
argument) is treated as simply not found (nil) rather than signalled.
This is the AutoLISP contract: entget / handent on garbage return nil
and set ERRNO, they do not raise."
  (handler-case
      (clautolisp.drawing:find-entity drawing handle
                                      :include-deleted include-deleted)
    (clautolisp.drawing:drawing-error () nil)))

(defun cador-find-entity-by-handle (host handle)
  "Return the live ENTITY-HANDLE stored under HANDLE, or nil if no
such entity exists or it has been deleted."
  (safe-find-entity (cador-active-drawing host) handle))

(defun current-document ()
  (clautolisp.autolisp-runtime:evaluation-context-current-document
   (clautolisp.autolisp-runtime:current-evaluation-context)))

;;; --- Host method implementations ---------------------------------

(defmethod host-entget ((host cador) ename &optional applist)
  (let* ((handle (ename->handle ename 'entget host))
         (entity (and (or (stringp handle) (integerp handle))
                      (safe-find-entity (cador-active-drawing host) handle))))
    (cond
      (entity (entity->al-view host entity applist))
      (t
       ;; A table record, a BLOCK entity (tblobjname "BLOCK") or a TABLE
       ;; object is entget-able on the vendors (%NON-ENTITY-VIEW).
       (%non-entity-view host handle ename applist)))))

;;; --- where a justified TEXT's first point goes ---------------------------
;;;
;;; entmake-text-alignment-point: AutoCAD 2022 (accoreconsole) and BricsCAD
;;; V25.2 / V27.1 (tj-probe / tj2-probe, 2026-12-16) agree to the last digit.
;;; A TEXT, ATTDEF or ATTRIB is placed by its alignment point 11; ENTMAKE,
;;; ENTMOD and the TEXT command recompute its first point 10 from it -- a
;;; given 10 is ignored --:
;;;   - left / baseline (72 0, 73 0): 10 kept, 11 stored as (0 0 Z), Z that
;;;     of the 10 (probe-ucs-command-2.lsp);
;;;   - Aligned (72 3) and Fit (72 5): 10 and 11 kept as given, the text goes from
;;;     one to the other: 50 is that way, and the advance of the text fills it by
;;;     its height 40 when Aligned -- BricsCAD puts the width factor back to 1 --,
;;;     by its width factor 41 when Fit (probe-object-snaps.lsp);
;;;   - otherwise 10 = 11 + the offset below, turned by the rotation 50 (the
;;;     oblique angle 51 changes nothing). With L = min(0, ink left) and
;;;     R = max(advance, ink right) -- the extent of the line --:
;;;       x: center (72 1) and middle (72 4) -(L + R)/2, right (72 2) -R;
;;;       y: bottom (73 1) +0.29604365620737 x height -- the Standard font's
;;;          descent, the same for "ABC" and "Ag" --, middle (73 2, and 72 4
;;;          whatever 73) -height/2, top (73 3) -height.
;;;     The width factor 41 scales x, the height 40 both. No 11: (0 0 0).
;;; An ATTDEF aligns its TAG (group 2), which is what it shows, and takes
;;; its vertical justification from 74; an ATTRIB its value (group 1), 74
;;; too (SPEC-UNCERTAIN: the ATTRIB was not measured). The extents are the
;;; measured glyph metrics (TEXT-INK-BOX), which match the products' Standard
;;; style (arial.ttf in the probed templates); other styles / fonts are not
;;; known (SPEC-UNCERTAIN).

(defparameter +text-standard-descent+ 0.29604365620737d0
  "The Standard style font's descent below the baseline, per unit of text
height: where a bottom-justified (73 1) TEXT's baseline sits above its
alignment point. Measured, AutoCAD 2022 and BricsCAD V25 / V27.")

(defun %pure-group (pure code)
  "The value of group CODE in PURE: the LAST one when it is given twice, as
the products take it ((40 . 1.0) then (40 . 2.0) aligns at height 2.0)."
  (cdr (find-if (lambda (pair) (and (consp pair) (group-code-equal-p (car pair) code)))
                pure :from-end t)))

(defun %pure-set-group (pure code value)
  "PURE with group CODE's value set to VALUE, in place of the first CODE pair,
else appended."
  (if (find-if (lambda (pair) (and (consp pair) (group-code-equal-p (car pair) code))) pure)
      (let ((done nil))
        (mapcar (lambda (pair)
                  (if (and (not done) (consp pair) (group-code-equal-p (car pair) code))
                      (progn (setf done t) (cons (car pair) value))
                      pair))
                pure))
      (append pure (list (cons code value)))))

(defun %text-first-point (kind-string hj vj string height width-factor rotation p11)
  "The first point 10 of a justified text whose alignment point is P11 (see
the section comment)."
  (multiple-value-bind (x0 y0 x1 y1 advance)
      (clautolisp.autolisp-runtime:text-ink-box
       string height :width-factor width-factor :bricscad (eq (%current-product) :bricscad))
    (declare (ignore y0 y1 kind-string))
    (let* ((left (min 0d0 x0))
           (right (max advance x1))
           (dx (case hj ((1 4) (- (/ (+ left right) 2))) (2 (- right)) (t 0d0)))
           (dy (if (eql hj 4)
                   (- (/ height 2))
                   (case vj
                     (1 (* +text-standard-descent+ height))
                     (2 (- (/ height 2)))
                     (3 (- height))
                     (t 0d0))))
           (c (cos rotation)) (s (sin rotation)))
      (list (+ (first p11) (- (* dx c) (* dy s)))
            (+ (second p11) (+ (* dx s) (* dy c)))
            (third p11)))))

(defun %text-between-points (pure hj from to string height width-factor)
  "PURE, a text aligned (HJ 3) or fit (5) between FROM and TO, with the rotation and the size that this gives it."
  (let* ((bricscad (eq (%current-product) :bricscad))
         (x (- (first to) (first from))) (y (- (second to) (second from))) (way (sqrt (+ (* x x) (* y y))))
         (factor (if (and bricscad (eql hj 3)) 1d0 width-factor))
         (advance (multiple-value-bind (x0 y0 x1 y1 advance)
                      (clautolisp.autolisp-runtime:text-ink-box string 1d0 :width-factor (if (eql hj 3) factor 1d0) :bricscad bricscad)
                    (declare (ignore x0 y0 y1))
                    ;; as the command TEXT
                    (if bricscad advance (max advance x1))))
         (turned (%pure-set-group pure 50 (if (zerop way) 0d0 (mod (atan y x) (* 2 pi))))))
    (cond ((or (not (plusp advance)) (not (plusp height)) (and (zerop way) (or bricscad (eql hj 5)))) turned)
          ((eql hj 3) (%pure-set-group (%pure-set-group turned 40 (/ way advance)) 41 factor))
          (t (%pure-set-group turned 41 (/ way (* height advance)))))))

(defun %normalise-text-alignment (pure)
  "PURE, a TEXT / ATTDEF / ATTRIB group list, with its 10 and 11 as the products store them."
  (multiple-value-bind (own lines) (if (member (%data-type-string pure) '("ATTDEF" "ATTRIB") :test #'equalp) (clautolisp.drawing:attribute-parts pure) pure)
    (clautolisp.drawing:joined-attribute (%normalise-text-line own (and lines t)) lines)))

(defun %normalise-text-line (pure &optional value-p)
  "PURE, a TEXT / ATTDEF / ATTRIB group list, with its 10 and 11 as the
products store them (see the section comment); any other data unchanged. A definition shows its
tag, or with VALUE-P its value."
  (let ((type (%data-type-string pure)))
    (if (not (member type '("TEXT" "ATTDEF" "ATTRIB") :test #'equalp))
        pure
        (flet ((num (code default)
                 (let ((v (%pure-group pure code)))
                   (if (realp v) (coerce v 'double-float) default)))
               (int (code)
                 (let ((v (%pure-group pure code))) (if (integerp v) v 0)))
               (point (v)
                 (if (and (consp v) (<= 2 (length v)) (every #'realp v))
                     (list (coerce (first v) 'double-float)
                           (coerce (second v) 'double-float)
                           (coerce (or (third v) 0) 'double-float))
                     (list 0d0 0d0 0d0)))
               (text (code)
                 (let ((v (%pure-group pure code)))
                   (cond ((stringp v) v)
                         ((typep v 'clautolisp.autolisp-runtime:autolisp-string)
                          (clautolisp.autolisp-runtime:autolisp-string-value v))
                         (t "")))))
          (let ((hj (int 72))
                (vj (int (if (equalp type "TEXT") 73 74))))
            (cond
              ((and (zerop hj) (zerop vj))
               (if (%pure-group pure 11)
                   (%pure-set-group pure 11 (list 0d0 0d0 (third (point (%pure-group pure 10)))))
                   pure))
              ((and (member hj '(3 5)) (%pure-group pure 11))
               (%text-between-points pure hj (point (%pure-group pure 10)) (point (%pure-group pure 11))
                             (text (if (and (equalp type "ATTDEF") (not value-p)) 2 1)) (num 40 1d0) (num 41 1d0)))
              ((member hj '(3 5)) pure)
              (t
               (let ((p11 (point (%pure-group pure 11))))
                 (%pure-set-group
                  (%pure-set-group pure 11 p11)
                  10 (%text-first-point
                      type hj vj (text (if (and (equalp type "ATTDEF") (not value-p)) 2 1))
                      (num 40 1d0) (num 41 1d0) (num 50 0d0) p11))))))))))

(defun %normalise-entmade-arc-angles (pure operator-name)
  "AutoCAD stores an entmade ARC's 50/51 normalised into [0, 2pi) (measured
by curve-geometry:probe:autocad:windows, 2026-10-08: (50 . -pi/4)
(51 . 7.0) read back as 5.497787 / 0.716815); BricsCAD keeps them as given.
So under every dialect but the BricsCAD ones ENTMAKE / ENTMAKEX normalise."
  (if (and (member operator-name '(entmake entmakex))
           (equal (%data-type-string pure) "ARC")
           (not (%bricscad-dialect-for-entmakex-p)))
      (mapcar (lambda (pair)
                (if (and (consp pair)
                         (or (group-code-equal-p (car pair) 50)
                             (group-code-equal-p (car pair) 51))
                         (realp (cdr pair)))
                    (cons (car pair)
                          (let ((m (mod (coerce (cdr pair) 'double-float) (* 2 pi))))
                            (if (>= m (* 2 pi)) 0.0d0 m)))
                    pair))
              pure)
      pure))

(defun %data-type-string (data)
  "The (0 . TYPE) string of the pure group-code list DATA, or NIL."
  (dolist (pair data nil)
    (when (and (consp pair) (group-code-equal-p (car pair) 0) (stringp (cdr pair)))
      (return (cdr pair)))))

(defun %own-pointers-p (pairs)
  "True when a 330 after the first class marker of PAIRS -- pure data, an entmake list or an
entget view, its strings CL or AutoLISP strings -- is no owner: those of an XRECORD, a HATCH, a
multileader, a DIMASSOC, and the block of a LAYOUT."
  (let ((type (cdr (find-if (lambda (pair)
                              (and (consp pair) (group-code-equal-p (car pair) 0)))
                            pairs))))
    (member (if (typep type 'clautolisp.autolisp-runtime:autolisp-string)
                (clautolisp.autolisp-runtime:autolisp-string-value type)
                type)
            '("XRECORD" "HATCH" "MULTILEADER" "LAYOUT" "DIMASSOC") :test #'equalp)))

(defun %data-group-value (data code)
  "The value of the first CODE group in the pure group-code list DATA,
or NIL when absent."
  (dolist (pair data nil)
    (when (and (consp pair) (group-code-equal-p (car pair) code))
      (return (cdr pair)))))

(defun main-space-entity-p (entity)
  "True when ENTITY belongs to model or paper space rather than to a
block definition's contents. ssget's whole-database scan, entlast and
the top-level entnext walk only main-space entities, as the vendors do;
block contents are reached through their block (tblobjname + entnext,
or the ActiveX block collection)."
  (let ((owner (entity-handle-block entity)))
    (or (null owner)
        (clautolisp.drawing:layout-block-name-p owner))))

(defun %block-entity-handles (host name)
  "Hex handles of the live entities owned by block NAME, oldest first.
Model-space entities are those with a NIL owner (plus any explicitly
owned by *Model_Space); other blocks own by name. Subentities (ATTRIB /
VERTEX / SEQEND runs) are not members — vendor space and block
collections enumerate only their top-level entities."
  (let ((model-p (string-equal name "*Model_Space")))
    (loop for handle in (reverse (cador-creation-order host))
          for entity = (cador-find-entity-by-handle host handle)
          when (and entity
                    (not (member (entity-handle-kind entity)
                                 '(:attrib :vertex :seqend)))
                    ;; nor the dictionaries, layouts, ..., which have no owner either
                    (clautolisp.drawing:graphical-entity-p entity)
                    (let ((owner (entity-handle-block entity)))
                      (if owner
                          (string-equal owner name)
                          model-p)))
            collect handle)))

;;; --- Shared entity utilities (property bridge + command engine) --

(defun %own-groups (entity)
  "The groups of ENTITY; of an attribute of several lines those that are its own, without those of its lines."
  (let ((data (entity-handle-data entity)))
    (if (and (member (entity-handle-kind entity) '(:attrib :attdef)) (member 101 data :key (lambda (pair) (and (consp pair) (car pair)))))
        (values (clautolisp.drawing:attribute-parts data))
        data)))

(defun %entity-group-value (entity code)
  (dolist (pair (%own-groups entity) nil)
    (when (and (consp pair) (group-code-equal-p (car pair) code))
      (return (cdr pair)))))

(defun %entity-set-group (entity code value)
  "Set the first CODE group of ENTITY's data to VALUE, appending the
group when absent (the entmod convention)."
  (let ((pair (find-if (lambda (pair)
                         (and (consp pair)
                              (group-code-equal-p (car pair) code)))
                       (%own-groups entity))))
    ;; BricsCAD: a property given the value it has is no change (VLA-PUT-COLOR 1,
    ;; twice); AutoCAD notifies again.
    (when (and pair (equal (cdr pair) value) (eq :bricscad (%current-product)))
      (return-from %entity-set-group value))
    (if pair
        (setf (cdr pair) value)
        (multiple-value-bind (own lines) (if (member (entity-handle-kind entity) '(:attrib :attdef))
                                             (clautolisp.drawing:attribute-parts (entity-handle-data entity))
                                             (entity-handle-data entity))
          (setf (entity-handle-data entity)
                (clautolisp.drawing:joined-attribute (append own (list (cons code value))) lines))))
    (when (eql code 8)
      (let ((host (ignore-errors (clautolisp.autolisp-runtime:current-evaluation-host))))
        (when host (%follow-layer host entity))))
    (%note-entity-modified entity)
    value))

(defun %follow-layer (host entity)
  "What a dimension shows goes to its layer with it."
  (when (member (%data-type-string (entity-handle-data entity))
                '("DIMENSION" "ARC_DIMENSION" "LARGE_RADIAL_DIMENSION") :test #'equalp)
    (%dimension-on-layer host (entity-handle-data entity))))

(defvar *command-copies* '()
  "The (ENTITY . COPY) the running command made, the last first (command-group.lisp).")

(defvar *command-erased* :none "The entities the running command erased, the last first; :NONE outside a command.")
(defvar *command-clones* :none "The copies the running command made, for whatever; :NONE outside a command.")
(defvar *command-moved-hatches* :none "The hatches, dimensions and leaders the running command moved; :NONE outside a command.")

(defvar *pending-modified-entities* :immediate
  "While a command runs, the entities it changed (each signalled once when
it ends); :IMMEDIATE outside a command, where a change is signalled at
once.")

;;; The events of an entity, as GUI AutoCAD 2022 and BricsCAD V25.2 / V27.1 give
;;; them for ENTMOD, ENTDEL, the ActiveX methods and the commands alike
;;; (probe-com-edit-reactors.lsp, 2026-12-23), O the object reactors, whose
;;; callback gets (OWNER REACTOR ARGS), D the database reactors, whose callback gets
;;; (REACTOR (DATABASE ENAME)):
;;;   a change  O openedForModify, D objectOpenedForModify, O modifiedXData, O modified,
;;;             D objectModified, O objectClosed;
;;;   an erasure  the same with O erased before O modified, and D objectErased for
;;;             D objectModified; O unerased and D objectUnErased when it comes back;
;;;   a new entity  D objectAppended, D objectModified, after O copied (the new ENAME)
;;;             for the owners it is a copy of.
;;; Not modelled: the events of the owner (the BLOCK_RECORD), those that AutoCAD and
;;; BricsCAD order differently around a new entity, and VLA-UPDATE's on AutoCAD.

(defun %database-argument (host document &optional always-p)
  "The first element of a database event's arguments, a VLA-object: the active
document's, which answers for its database here. NIL when no database reactor is
there to see it, unless ALWAYS-P."
  (and (or always-p (some (lambda (reactor)
               (eq :acdb (clautolisp.autolisp-runtime:reactor-kind reactor)))
             (clautolisp.autolisp-runtime:all-document-reactors document)))
       (ignore-errors
        (host-vlax-get-property host (host-vlax-get-acad-object host) "ActiveDocument"))))

(defun %call-with-entity-signallers (entity function)
  "Call FUNCTION with two functions, OBJECT of (EVENT &REST ARGS) and DATABASE of
(EVENT), that signal an event of ENTITY to the object and the database reactors.
Nothing without a document."
  (incf clautolisp.drawing:*drawing-modification-count*)
  (let* ((host (ignore-errors (clautolisp.autolisp-runtime:current-evaluation-host)))
         (document (ignore-errors (current-document)))
         (ename (and host (ignore-errors (handle->ename host (entity-handle-id entity))))))
    (when (and document ename)
      (let ((database (%database-argument host document)))
        (funcall function
                 (lambda (event &rest args)
                   (clautolisp.autolisp-runtime:signal-document-event
                    document :object event (cons ename args)))
                 (lambda (event)
                   (clautolisp.autolisp-runtime:signal-document-event
                    document :acdb event (list database ename)))))))
  nil)

(defun %signal-entity-changed (entity change &optional xdata-p)
  "Notify the reactors that ENTITY changed. CHANGE is :MODIFIED, :ERASED or
:UNERASED; XDATA-P: its extended data too. A viewport and its boundary follow each other, and a
dimension follows what cuts it."
  (funcall '%follow-boundary entity change)
  (funcall '%follow-breaks entity)
  (funcall '%note-source-changed entity change)
  (%call-with-entity-signallers
   entity
   (lambda (object database)
     (funcall object :vlr-openedformodify)
     (funcall database :vlr-objectopenedformodify)
     (when xdata-p (funcall object :vlr-modifiedxdata))
     (case change
       (:erased (funcall object :vlr-erased))
       (:unerased (funcall object :vlr-unerased)))
     (funcall object :vlr-modified)
     (funcall database (ecase change
                         (:modified :vlr-objectmodified)
                         (:erased :vlr-objecterased)
                         (:unerased :vlr-objectunerased)))
     (funcall object :vlr-objectclosed))))

(defun %signal-entity-appended (entity &optional original)
  "Notify the reactors that ENTITY is new, a copy of ORIGINAL when given."
  ;; an open command that goes on makes the same again
  (when (member entity (symbol-value '*made-again*) :test #'eq) (return-from %signal-entity-appended nil))
  (when original
    (let ((ename (ignore-errors
                  (handle->ename (clautolisp.autolisp-runtime:current-evaluation-host)
                                 (entity-handle-id entity)))))
      (%call-with-entity-signallers
       original
       (lambda (object database)
         (declare (ignore database))
         (funcall object :vlr-copied ename)))))
  (%call-with-entity-signallers
   entity
   (lambda (object database)
     (declare (ignore object))
     (funcall database :vlr-objectappended)
     (funcall database :vlr-objectmodified))))

(defun %signal-entity-modified (entity)
  "Notify the reactors that ENTITY changed, unless it is erased since."
  (unless (entity-handle-deleted-p entity)
    (%signal-entity-changed entity :modified)))

(defun %call-signalling-changes-once (function)
  "Call FUNCTION, then signal each entity it changed, once: several groups changed by
one ActiveX call are one change. Inside a command, the command does it."
  (if (listp *pending-modified-entities*)
      (funcall function)
      (let ((changed '()))
        (multiple-value-prog1
            (let ((*pending-modified-entities* '()))
              (multiple-value-prog1 (funcall function)
                (setf changed (reverse *pending-modified-entities*))))
          (mapc #'%signal-entity-modified changed)))))

(defun %set-entity-erased (entity erased-p)
  "Erase ENTITY, or bring it back, and notify the reactors."
  (setf (entity-handle-deleted-p entity) erased-p)
  (when (and erased-p (listp *command-erased*)) (pushnew entity *command-erased*))
  (when (eq :sectionobject (entity-handle-kind entity)) (funcall '%section-erased entity erased-p))
  (%signal-entity-changed entity (if erased-p :erased :unerased)))

(defun %note-entity-modified (entity)
  (let ((host (ignore-errors (clautolisp.autolisp-runtime:current-evaluation-host))))
    (when (typep host 'cador)
      (setf (entity-handle-data entity) (%with-recorded-names host (entity-handle-data entity)))))
  (if (listp *pending-modified-entities*)
      (pushnew entity *pending-modified-entities*)
      (%signal-entity-modified entity)))

(defun %entity-subentity-handles (host entity)
  "Handles of the live subentities owned (group 330) by ENTITY, oldest
first — the ATTRIB…SEQEND run of an INSERT, the VERTEX…SEQEND run of a
POLYLINE."
  (let ((id (entity-handle-id entity)))
    (loop for handle in (reverse (cador-creation-order host))
          for sub = (cador-find-entity-by-handle host handle)
          when (and sub
                    ;; what is no part can have ENTITY among its reactors
                    (member (entity-handle-kind sub) '(:attrib :vertex :seqend))
                    (let ((owner (%entity-group-value sub 330)))
                      (and owner (string-equal owner id))))
            collect handle)))

(defun %entity-map-point-groups (entity function
                                 &optional (codes '(10 11 12 13)))
  "Apply FUNCTION — a point-list -> point-list transform — to EVERY
occurrence of the point groups CODES in ENTITY's data. A LWPOLYLINE
carries one 10 group per vertex; transforming only the first corrupts
the geometry (the bas/haut discrimination bug, 1.8.19)."
  (dolist (pair (entity-handle-data entity))
    (when (and (consp pair)
               (member (car pair) codes :test #'group-code-equal-p)
               (consp (cdr pair)))
      (setf (cdr pair) (funcall function (cdr pair)))))
  (%note-entity-modified entity))

(defun %clone-entity-with-run (host entity &key (signal t) (block (entity-handle-block entity)))
  "Duplicate ENTITY (and its subentity run, owners remapped) in BLOCK, the
same container by default; returns the new ENTITY-HANDLE. The reactors hear of it if SIGNAL.
A dimension gets a block of its own, and each one with an extension dictionary, a copy of that."
  (let* ((drawing (cador-active-drawing host))
         (new (clautolisp.drawing:add-entity
               drawing (funcall '%copied-data host (entity-handle-data entity)) :block block)))
    (dolist (handle (%entity-subentity-handles host entity))
      (let ((sub (cador-find-entity-by-handle host handle)))
        (when sub
          (let ((data (funcall '%copied-data host (entity-handle-data sub))))
            (dolist (pair data)
              (when (and (consp pair) (group-code-equal-p (car pair) 330))
                (setf (cdr pair) (entity-handle-id new))))
            (funcall '%own-extension-dictionary host (clautolisp.drawing:add-entity drawing data :block block))))))
    (funcall '%own-extension-dictionary host new)
    ;; the copy of what HIDEOBJECTS hid shows
    (when (%hidden-by-command-p host entity)
      (setf (entity-handle-data new) (remove 60 (entity-handle-data new) :key (lambda (pair) (and (consp pair) (car pair))))))
    (when (eq :image (entity-handle-kind new)) (funcall '%note-copied-image host new))
    (when (member (entity-handle-kind new) '(:pdfunderlay :pdfreference)) (funcall '%note-new-underlay host new))
    (when (eq :sectionobject (entity-handle-kind new)) (funcall '%section-copied host entity new))
    (when (member (entity-handle-kind new) '(:dimension :arc_dimension :large_radial_dimension))
      (%copy-dimension-block host new)
      (funcall '%own-breaks host new))
    (when (eq :acad_table (entity-handle-kind new)) (funcall '%own-table-block host new))
    (when (and (eq :viewport (entity-handle-kind new)) (equalp block (entity-handle-block entity)))
      (funcall '%number-copied-viewport host new))
    (when (listp *command-clones*) (push new *command-clones*))
    (when signal (%signal-entity-appended new entity))
    new))

(defun %record-table-data (host record)
  "The groups TBLSEARCH shows of RECORD: those it has; of a block whose record is its
BLOCK_RECORD, as in a file, those of its BLOCK: 0, 2, 70, 10 and the path of an external
reference."
  (let* ((data (symbol-table-record-data record))
         (name (symbol-table-record-name record))
         (header (and (eq (symbol-table-record-kind record) :block-record)
                      (equalp "BLOCK_RECORD" (%data-group-value data 0))
                      (clautolisp.drawing:find-block (cador-active-drawing host) name))))
    (if header
        (let* ((flags (or (%data-group-value header 70) 0))
               (path (and (integerp flags) (logtest 4 flags)
                          (%data-group-value header 1))))
          `((0 . "BLOCK") (2 . ,name) (70 . ,flags)
            ,@(let ((comment (%data-group-value header 4)))
                (and (stringp comment) (string/= "" comment) (list (cons 4 comment))))
            (10 . ,(or (%data-group-value header 10) (list 0d0 0d0 0d0)))
            ,@(and path (list (cons 1 path)))))
        data)))

(defun table-record-al-view+extras (host record)
  "The tblsearch / tblnext / entget view of a symbol-table RECORD: its
wrapped group-code data, plus — for a BLOCK record — the vendors'
(-2 . <first-entity ename>) group, the entry point of the classic
block-contents walk ((entnext (cdr (assoc -2 (tblsearch \"BLOCK\" n)))).
An EMPTY block's -2 names its ENDBLK (entget-pointers section 13, both
products)."
  (let ((view (pure-data->al-view
               host
               ;; no XData: tblsearch / tblnext follow ENTGET without an
               ;; application list (dxf-import-xdata-not-folded-into-minus-3-cell)
               (if (and (eq (symbol-table-record-kind record) :vport)
                        (member (%current-product) '(:bricscad :autocad)))
                   ;; both show a VPORT's whole set, the *Active's too
                   ;; (BricsCAD tr2-probe 2026-12-14, AutoCAD 2022 tr2-probe
                   ;; 2026-12-21)
                   (list* (cons 0 "VPORT")
                          (cons 2 (symbol-table-record-name record))
                          (%vport-bricscad-groups
                           (rest (%record-laid-out host record)) nil))
                   (%tblsearch-view-groups
                    (symbol-table-record-kind record)
                    (remove-if #'xdata-cell-p (%record-table-data host record))
                    host)))))
    (if (eq (symbol-table-record-kind record) :block-record)
        (append view (list (cons -2 (handle->ename host (%block-walk-start host record)))))
        view)))

(defun %standard-text-style-handle (host)
  "The handle of the text style a DIMSTYLE's 340 names on AutoCAD: DIMTXSTY's,
Standard (trm2-probe, 2026-12-21), or NIL."
  (let ((record (or (ignore-errors
                     (cador-find-table-record
                      host :style (let ((cell (ignore-errors (cador-sysvar host "DIMTXSTY"))))
                                    (or (and cell (stringp (sysvar-cell-value cell))
                                             (sysvar-cell-value cell))
                                        "Standard"))))
                    (ignore-errors (cador-find-table-record host :style "Standard")))))
    (and record (symbol-table-record-id record))))

(defun %autocad-dimstyle-entget-groups (host laid-out)
  "LAID-OUT, a DIMSTYLE record's groups from its 2 on, as AutoCAD 2022's ENTGET
shows them (trm2-probe, 2026-12-21): its 2 and 70, then only the groups that
differ from a new record's defaults, by ascending code, then the 340 of its
text style -- ((2 . \"Standard\") (70 . 0) (340 . <Standard>))."
  (let* ((defaults (append (cdr (assoc :dimstyle (symbol-value '*entmake-table-record-defaults*)))
                           (remove-if-not #'cdr (cdr (assoc :dimstyle (symbol-value '*record-layouts*))))))
         (head (list (first laid-out)
                     (or (find 70 laid-out :key #'%view-code) (cons 70 0))))
         (own (remove-if (lambda (p)
                           (let ((code (%view-code p)))
                             (or (member code '(2 70 5 105 340))
                                 (let ((d (find code defaults :key #'car)))
                                   (and d (equalp (cdr d) (cdr p)))))))
                         laid-out))
         (style (%standard-text-style-handle host)))
    (append head
            (stable-sort (remove-duplicates own :key #'%view-code :from-end t)
                         #'< :key #'%view-code)
            (and style (list (cons 340 style))))))

(defun %complete-dimstyle (data)
  "The groups DATA of a DIMSTYLE record with those that it does not say, in the order of the products."
  (let* ((defaults (cdr (assoc :dimstyle (symbol-value '*entmake-table-record-defaults*))))
         (known (lambda (p) (and (consp p) (assoc (%group-code-integer (car p)) defaults))))
         (at (position-if known data)))
    (if (or (null at) (<= (length defaults) (count-if known data)))
        data
        (append (subseq data 0 at)
                (loop for (code . value) in defaults
                      collect (or (find code data :key (lambda (p) (and (consp p) (%group-code-integer (car p)))))
                                  (cons code value)))
                (remove-if known (nthcdr at data))))))

(defun %tblsearch-view-groups (kind data &optional host)
  "The groups TBLSEARCH / TBLNEXT show of a KIND record holding DATA
(BricsCAD V25 / V27, tr-probe, 2026-12-14): an LTYPE without its 74 groups
(ENTGET shows them); a UCS's integral 146 as an integer; a DIMSTYLE with (5 . \"\") after its 4 and (340)
after its 274, which ENTGET does not show."
  (case kind
    (:ltype (remove-if (lambda (p) (and (consp p) (eql 74 (%group-code-integer (car p)))))
                       data))
    ;; a UCS's 146 (its elevation) as an integer -- BricsCAD; AutoCAD keeps
    ;; the real (trm-probe, 2026-12-21)
    (:ucs (if (eq (%current-product) :autocad)
              data
              (mapcar (lambda (p)
                    (if (and (consp p) (eql 146 (%group-code-integer (car p)))
                             (realp (cdr p)) (= (cdr p) (round (cdr p))))
                        (cons (car p) (round (cdr p)))
                        p))
                  data)))
    ;; AutoCAD's VIEW also shows the view's UCS, 110 111 112 79 146, after
    ;; its 72 (trm-probe, trm2-probe, 2026-12-21)
    (:view (if (eq (%current-product) :autocad)
               (let ((at72 (position 72 data :key #'%view-code)))
                 (if at72
                     (append (subseq data 0 (1+ at72))
                             (remove-if (lambda (d) (find (car d) data :key #'%view-code))
                                        (remove 65 (symbol-value '+vport-standard-tail+) :key #'car))
                             (subseq data (1+ at72)))
                     data))
               data))
    (:dimstyle
     (let ((style (and host (eq (%current-product) :autocad)
                       (%standard-text-style-handle host)))
           (own (find 340 data :key #'%view-code)))
       (loop for p in (%complete-dimstyle data)
             ;; the 278 is in ENTGET only (BricsCAD V25 to V27), the 340 has its place after the 274
             unless (or (eql 340 (%view-code p)) (and (eql 278 (%view-code p)) (%bricscad-p)))
               collect p
             when (and (consp p) (eql 4 (%group-code-integer (car p))))
               collect (cons 5 "")
             when (and (consp p) (eql 274 (%group-code-integer (car p))))
               ;; AutoCAD names its text style (trm2-probe), BricsCAD that of the record
               collect (cond (style (cons 340 style)) (own) (t (list 340))))))
    (t data)))

(defparameter +vport-standard-tail+
  '((65 . 1) (110 0d0 0d0 0d0) (111 1d0 0d0 0d0) (112 0d0 1d0 0d0) (79 . 0)
    (146 . 0d0))
  "The groups after 78 every BricsCAD VPORT record shows (its UCS).")

(defparameter +vport-entget-extras+
  '((60 . 3) (61 . 5) (292 . 0) (282 . 1) (141 . 0d0) (142 . 0d0) (63 . 256))
  "The groups a BricsCAD VPORT's ENTGET shows after its 146 and its 348, before
the *Active's 361 (see %VPORT-ENTGET-EXTRAS).")

(defparameter +vport-autocad-entget-extras+
  '((60 . 3) (61 . 5) (292 . 1) (282 . 1) (141 . 0d0) (142 . 0d0) (63 . 250)
    (421 . 3355443))
  "The groups an AutoCAD 2022 VPORT's ENTGET shows after its 146, the *Active
and an ENTMAKE one alike, after its 348 (tr2-probe, trm-probe, 2026-12-21).")

(defparameter +bricscad-active-vport-sun-data+
  '((100 . "AcDbSun") (90 . 1) (290 . 0) (63 . 7) (421 . 16777215) (40 . 1d0)
    (291 . 1) (91 . 2455826) (92 . 54000000) (292 . 0) (70 . 2) (71 . 256)
    (280 . 1))
  "The SUN object a BricsCAD V25 / V27 *Active VPORT's 361 names, owned by
that VPORT (ee4-probe, 2026-12-21; not in the named object dictionary).")

(defun %active-vport-sun-handle (host record)
  "The handle of the SUN object of the *Active VPORT RECORD, made on first
need, as BricsCAD shows one (+BRICSCAD-ACTIVE-VPORT-SUN-DATA+). Making it is
no change of the drawing."
  (let ((table (%cador-extension-dictionaries host)))
    (or (gethash :active-vport-sun table)
        (setf (gethash :active-vport-sun table)
              (let* ((drawing (cador-active-drawing host))
                     (dbmod (clautolisp.drawing:drawing-dbmod drawing))
                     (entity (let ((clautolisp.drawing:*drawing-modification-hook* nil))
                               (clautolisp.drawing:add-entity
                                drawing
                                (list* (cons 0 "SUN")
                                       (cons 330 (symbol-table-record-id record))
                                       +bricscad-active-vport-sun-data+)
                                :object-p t))))
                (setf (clautolisp.drawing:drawing-dbmod drawing) dbmod)
                (clautolisp.drawing:entity-handle-id entity))))))

(defun %vport-entget-extras (host &optional record)
  "The groups a VPORT's ENTGET shows after its 146 under the current product:
first its 348, the VISUALSTYLE \"2dWireframe\" of ACAD_VISUALSTYLE (AutoCAD
2022 tr2-probe 2026-12-21, BricsCAD V25 / V27 tr2-probe 2026-12-14), when
the drawing has it, then +VPORT-AUTOCAD-ENTGET-EXTRAS+ or
+VPORT-ENTGET-EXTRAS+; under BricsCAD the *Active RECORD's last, a 361
naming its SUN (ee4-probe, 2026-12-21; AutoCAD 2022's *Active has none)."
  (let* ((style (or (and record (%group (symbol-table-record-data record) 348))
                    (%named-object-handle host "ACAD_VISUALSTYLE" "2dWireframe")))
         (product (%current-product))
         (extras (if (eq product :autocad)
                     +vport-autocad-entget-extras+
                     +vport-entget-extras+))
         (extras (if (and record (eq product :bricscad)
                          (string-equal "*Active" (symbol-table-record-name record)))
                     (append extras (list (cons 361 (%active-vport-sun-handle host record))))
                     extras)))
    (if style (cons (cons 348 style) extras) extras)))

(defun %vport-bricscad-groups (laid-out entget-p &optional (extras +vport-entget-extras+))
  "LAID-OUT, a VPORT record's groups after its 2 in layout order, as BricsCAD
V25 / V27 show them (tr2-probe, 2026-12-14): the 65 110 111 112 79 146 after
78 (given, else their defaults); for ENTGET-P also 10 .. 15 in 3D, a 281 0
after 78 and +VPORT-ENTGET-EXTRAS+ last."
  (let* ((laid-out (if (find 348 extras :key #'%view-code)
                       (remove 348 laid-out :key #'%view-code)
                       laid-out))
         (at78 (position 78 laid-out :key #'%view-code))
         (head (if at78 (subseq laid-out 0 (1+ at78)) laid-out))
         (rest (if at78 (subseq laid-out (1+ at78)) '()))
         (tail (loop for default in +vport-standard-tail+
                     for p = (find (car default) rest :key #'%view-code)
                     do (when p (setf rest (remove p rest :test #'eq :count 1)))
                     collect (or p default)))
         (groups (append head
                         (when (and entget-p (not (find 281 rest :key #'%view-code)))
                           (list (cons 281 0)))
                         tail rest)))
    (if entget-p
        (append (mapcar (lambda (p)
                          (let ((code (%view-code p)))
                            (if (and code (<= 10 code 15) (listp (cdr p))
                                     (= 2 (length (cdr p))))
                                (list* (car p) (append (cdr p) (list 0d0)))
                                p)))
                        groups)
                (remove-if (lambda (d) (find (car d) groups :key #'%view-code))
                           extras))
        groups)))

(defun %block-walk-start (host record)
  "The handle a block's -2 names: its first entity, else -- an empty block --
its ENDBLK."
  (or (first (%block-entity-handles host (symbol-table-record-name record)))
      (%endblk-handle host record)))

;;; --- Table records, their TABLE objects, and the BLOCK entities -------
;;;
;;; cador-entget-subclass-layout-and-record-pointers, items 3 and 4.
;;; Measured (entget-pointers sections 10 and 11; BricsCAD V26 macOS jobs
;;; 17397066992 / 17439813492, AutoCAD 2022 jobs 17436788251 / 17439813490):
;;;   layer record    -1 0 5 330 100 100 2 70 62 6 290 370 390 347 (AutoCAD
;;;                   adds its {ACAD_XDICTIONARY} group and a 348); HANDENT of
;;;                   its handle is EQ to TBLOBJNAME's ename
;;;   its 330         the LAYER TABLE object: -1 0 2 5 100 70
;;;   its 390 / 347   the ACDBPLACEHOLDER Normal / the MATERIAL Global
;;;   (tblobjname "BLOCK" n)  the BLOCK entity; its 330 is the BLOCK_RECORD
;;;                   (-1 0 5 330 100 100 2 [360 102 ... 102] 70 280 281) a
;;;                   LINE's 330 names, and ENTNEXT from it walks the block
;;;   BLOCK entity    AutoCAD  -1 0 330 5 100 67 8 100 70 10 -2 2 1
;;;                   BricsCAD -1 0 5 330 100 67 8 100 2 70 71 10 3 1 -2
;;; Shown, not stored: the views are built from the record and the block
;;; header. Not modelled: AutoCAD's extension dictionary and 348, BricsCAD's
;;; BLOCK 71 (value unmeasured) and the BLOCK_RECORD's 360 / BLKREFS group.

(defparameter *symbol-tables*
  ;; (KIND TABLE-HANDLE DXF-NAME RECORD-SUBCLASS). The TABLE objects carry
  ;; the handles AutoCAD gives them in every drawing, all below the first
  ;; one a drawing allocates (10).
  '((:block-record "1" "BLOCK_RECORD" "AcDbBlockTableRecord")
    (:layer        "2" "LAYER"        "AcDbLayerTableRecord")
    (:style        "3" "STYLE"        "AcDbTextStyleTableRecord")
    (:ltype        "5" "LTYPE"        "AcDbLinetypeTableRecord")
    (:view         "6" "VIEW"         "AcDbViewTableRecord")
    (:ucs          "7" "UCS"          "AcDbUCSTableRecord")
    (:vport        "8" "VPORT"        "AcDbViewportTableRecord")
    (:appid        "9" "APPID"        "AcDbRegAppTableRecord")
    (:dimstyle     "A" "DIMSTYLE"     "AcDbDimStyleTableRecord")))

(defparameter *record-layouts*
  ;; KIND -> ((CODE . DEFAULT) ...) in the vendors' order; a NIL default
  ;; shows nothing when absent; :PLOT-STYLE / :MATERIAL are the default
  ;; objects of the named-object dictionary. Other kinds: 2 70, then the
  ;; rest as stored.
  '((:layer (2) (70 . 0) (62 . 7) (6 . "Continuous") (290 . 1) (370 . -3)
            (390 . :plot-style) (347 . :material) (348 . :erased))
    (:block-record (2) (70 . 0) (280 . 1) (281 . 0))
    ;; The vendors' *Active order (their dxf-angles DXF); (:SYSVAR NAME) the
    ;; viewport sysvar the group mirrors (viewports.lisp, *VPORT-SYSVARS*)
    (:vport (2) (70 . 0) (10 0d0 0d0) (11 1d0 1d0)
            (12 . (:sysvar "VIEWCTR")) (13 . (:sysvar "SNAPBASE"))
            (14 . (:sysvar "SNAPUNIT")) (15 . (:sysvar "GRIDUNIT"))
            (16 . (:sysvar "VIEWDIR")) (17 . (:sysvar "TARGET"))
            (40 . (:sysvar "VIEWSIZE")) (41 . :active-aspect)
            (42 . (:sysvar "LENSLENGTH"))
            (43 . (:sysvar "FRONTZ")) (44 . (:sysvar "BACKZ"))
            (50 . (:sysvar "SNAPANG")) (51 . (:sysvar "VIEWTWIST"))
            (71 . (:sysvar "VIEWMODE")) (72 . :circle-zoom) (73 . 1)
            (74 . (:sysvar "UCSICON")) (75 . (:sysvar "SNAPMODE"))
            (76 . (:sysvar "GRIDMODE")) (77 . (:sysvar "SNAPSTYL"))
            (78 . (:sysvar "SNAPISOPAIR")))
    ;; BricsCAD V25 / V27 (tr-probe, 2026-12-14): a 281 and a 73 beyond
    ;; TBLSEARCH's groups
    (:view (2) (70 . 0) (40) (10) (41) (11) (12) (42) (43) (44) (50) (71)
           (281 . 0) (72) (73 . 0))
    ;; BricsCAD V25 / V27 (tr-probe, 2026-12-14): ENTGET's order, its 49 50
    ;; 69 90 290 79 148 179 276 .. 279 289 371 372 beyond TBLSEARCH's
    ;; groups, a second 271 after 177; TBLSEARCH's 287 not shown
    (:dimstyle (2) (70 . 0) (3) (4) (5 . :blank-unless-autocad) (6) (7) (40) (41) (42) (43) (44) (45) (46)
               (47) (48) (49 . 1d0) (50 . 0.785398163397448d0) (69 . 0) (90 . 0)
               (290 . 0) (71) (72) (73) (74) (75) (76) (77) (78) (79 . 0) (140)
               (141) (142) (143) (144) (145) (146) (147) (148 . 0d0) (170) (171)
               (172) (173) (174) (175) (176) (177) (271 . 4) (178) (179 . 0) (270)
               (271 . 4) (272) (273) (274) (275) (276 . 0) (277 . 2) (278 . 46)
               (279 . 0) (280) (281) (282) (283) (284) (285) (286) (288)
               (289 . 3) (340) (371 . -2) (372 . -2))))

(defparameter *record-entget-hidden-codes*
  '((:dimstyle 287))
  "KIND -> the codes a record holds that its ENTGET does not show.")

(defun %table-object-view (host entry ename)
  "The entget view of the TABLE object of the symbol table ENTRY (a
*SYMBOL-TABLES* row), or NIL when the drawing has no such table."
  (destructuring-bind (kind handle name subclass) entry
    (declare (ignore subclass))
    (let ((table (gethash kind (cador-tables host))))
      (and table
           (cons (cons -1 ename)
                 (pure-data->al-view
                  ;; owned by the database: AutoCAD shows the null owner,
                  ;; BricsCAD omits it (PURE-PAIR->AL-PAIR)
                  ;; AutoCAD's LAYER TABLE has an extension dictionary:
                  ;; -1 0 2 5 102 360 102 330 100 70 (job 17440097863)
                  host (list* (cons 0 "TABLE") (cons 2 name) (cons 5 handle)
                              (append (%extension-dictionary-group host handle)
                                      (list (cons 330 "0") (cons 100 "AcDbSymbolTable")
                                            (cons 70 (hash-table-count table)))))))))))

(defun %record-body (data)
  "A table record's own groups: DATA without its type, handle, owner,
subclass markers, 102 groups and -2 walk entry."
  (let ((in-group nil) (out '()))
    (dolist (pair data (nreverse out))
      (let ((code (and (consp pair) (%group-code-integer (car pair)))))
        (cond
          (in-group
           (when (and (eql code 102) (equal (cdr pair) "}")) (setf in-group nil)))
          ((eql code 102)
           (let ((v (cdr pair)))
             (when (and (stringp v) (plusp (length v)) (char= #\{ (char v 0)))
               (setf in-group t))))
          ((member code '(-2 -1 0 5 330 100)))
          (t (push pair out)))))))

(defun %record-default (host code default)
  (when (and (consp default) (eq :sysvar (car default)))
    (return-from %record-default
      (funcall 'vport-sysvar-pair host code (second default))))
  (case default
    ;; the "circle zoom percent" of a new drawing's *Active: 1000 on
    ;; AutoCAD 2022, 100 on BricsCAD V25 / V26 (dxf-angles DXF)
    (:circle-zoom (cons code (if (eq :bricscad (funcall '%viewport-product)) 100 1000)))
    ;; the *Active's aspect ratio, its drawing window's: 1.76547842 in
    ;; AutoCAD 2022's accoreconsole (SCREENSIZE 942 x 534), 1.97297297 in
    ;; BricsCAD V27 (asp-probe, 2026-12-21) -- a headless cador has no window
    (:active-aspect (cons code (if (eq :bricscad (funcall '%viewport-product))
                                   1.97297297285033d0
                                   1.76547842d0)))
    (:plot-style (let ((h (%named-object-handle host "ACAD_PLOTSTYLENAME" "Normal")))
                   (and h (cons code h))))
    (:material (let ((h (%named-object-handle host "ACAD_MATERIAL" "Global")))
                 (and h (cons code h))))
    ;; a DIMSTYLE's (5 . "") on BricsCAD, whose handle is its 105
    (:blank-unless-autocad (and (not (eq (%current-product) :autocad))
                                (cons code "")))
    (:erased (and (%layer-348-dialect-p)
                  (cons code (%erased-placeholder-handle host))))
    (t (cons code default))))

(defun %layer-348-dialect-p ()
  "True under the dialects that list AutoCAD's layer 348 -- AutoCAD's and
lax (pjb, 2026-10-24); the others follow BricsCAD, which lists none."
  (let ((dialect (ignore-errors
                  (clautolisp.autolisp-runtime:current-evaluation-dialect-name))))
    (or (eq (%current-product) :autocad)
        (and dialect
             (eq :lax (clautolisp.autolisp-reader:autolisp-dialect-template-name
                       dialect))))))

(defun %erased-placeholder-handle (host)
  "The handle of an erased object of the active drawing, made on first need:
what AutoCAD's layer 0 348 points at in a new drawing (entget-pointers
section 12: <erased>), so its entget is NIL there too. Making it is no
change of the drawing."
  (let ((table (%cador-extension-dictionaries host)))
    (or (gethash :erased-placeholder table)
        (setf (gethash :erased-placeholder table)
              (let* ((drawing (cador-active-drawing host))
                     (dbmod (clautolisp.drawing:drawing-dbmod drawing))
                     (entity (let ((clautolisp.drawing:*drawing-modification-hook* nil))
                               (clautolisp.drawing:add-entity
                                drawing (list (cons 0 "XRECORD") (cons 100 "AcDbXrecord"))))))
                (setf (clautolisp.drawing:entity-handle-deleted-p entity) t
                      (clautolisp.drawing:drawing-dbmod drawing) dbmod)
                (clautolisp.drawing:entity-handle-id entity))))))

(defun %dimstyle-default (code)
  "The group CODE of a dimension style that does not say, as a DXF file means it; or NIL."
  (let ((pair (assoc code (cdr (assoc :dimstyle (symbol-value '*entmake-table-record-defaults*))))))
    (and pair (cons code (cdr pair)))))

(defun %record-laid-out (host record)
  "RECORD's groups from its 2 on, in its kind's layout (*RECORD-LAYOUTS*):
the stored group, else the layout's default, then the other stored groups."
  (let* ((kind (symbol-table-record-kind record))
         (data (remove-if #'xdata-cell-p (symbol-table-record-data record)))
         (layout (or (cdr (assoc kind *record-layouts*)) '((2) (70 . 0))))
         ;; a block record made by entmake / a command holds the BLOCK header
         ;; (0 . "BLOCK"): its 70 / 10 / 1 are the BLOCK entity's, not the
         ;; BLOCK_RECORD's, which then shows its defaults only
         (body (if (and (eq kind :block-record)
                        (equalp "BLOCK" (%data-type-string data)))
                   (remove-if-not (lambda (p) (eql 2 (%view-code p))) (%record-body data))
                   (let ((hidden (cdr (assoc kind *record-entget-hidden-codes*))))
                     (remove-if (lambda (p) (member (%view-code p) hidden))
                                (%record-body data)))))
         (used '()))
    (append
     (loop for (code . default) in layout
           for pair = (or (let ((p (find-if (lambda (p)
                                              (and (eql code (%view-code p))
                                                   (not (member p used :test #'eq))))
                                            body)))
                            (when p (push p used))
                            p)
                          ;; BricsCAD shows the 271 of a DIMSTYLE twice
                          (and (eq kind :dimstyle) (find code body :key #'%view-code))
                          (and default (%record-default host code default))
                          (and (eq kind :dimstyle) (%dimstyle-default code)))
           when pair collect pair)
     (remove-if (lambda (p) (member p used :test #'eq)) body))))

(defun %header-reactors (data)
  "The group {ACAD_REACTORS ... } of the groups DATA of a record, with its braces, that is before their first 100."
  (let ((start (member-if (lambda (pair) (and (eql 102 (car pair)) (equal "{ACAD_REACTORS" (cdr pair)))) (ldiff data (member 100 data :key #'car)))))
    (loop for pair in start collect pair until (and (eql 102 (car pair)) (equal "}" (cdr pair))))))

(defun %table-record-entget-view (host record ename &optional applist)
  "The entget view of a table RECORD (a BLOCK record shows its BLOCK_RECORD).
Its XData (a (-3 ...) cell, as read from a DXF / DWG file) is shown, as for
an entity, only for the applications APPLIST requests (ENTITY->AL-VIEW)."
  (let* ((kind (symbol-table-record-kind record))
         (entry (assoc kind *symbol-tables*))
         (all-data (symbol-table-record-data record))
         (data (remove-if #'xdata-cell-p all-data))
         (xdata-cell (find-if #'xdata-cell-p all-data))
         (names (%applist-names applist))
         (kept (and xdata-cell names
                    (%filter-xdata-groups (cdr xdata-cell) names)))
         (laid-out (%record-laid-out host record))
         ;; BricsCAD's VPORT: the whole set, points in 3D (tr2-probe)
         (laid-out
           (if (and (eq kind :vport) (member (%current-product) '(:bricscad :autocad))
                    laid-out (eql 2 (%view-code (first laid-out))))
               (list* (first laid-out)
                      (%vport-bricscad-groups (rest laid-out) t
                                              (%vport-entget-extras host record)))
               laid-out))
         ;; AutoCAD's DIMSTYLE: its 2 70, the groups that are not the
         ;; defaults, by code, and its text style's 340 (trm2-probe)
         (laid-out
           (if (and (eq kind :dimstyle) (eq (%current-product) :autocad)
                    laid-out (eql 2 (%view-code (first laid-out))))
               (%autocad-dimstyle-entget-groups host laid-out)
               laid-out))
         ;; a VIEW's ENTGET shows its 10 in 3D (TBLSEARCH in 2D)
         (laid-out
           (if (eq kind :view)
               (mapcar (lambda (p)
                         (if (and (eql 10 (%view-code p)) (listp (cdr p))
                                  (= 2 (length (cdr p))))
                             (list* (car p) (append (cdr p) (list 0d0)))
                             p))
                       laid-out)
               laid-out))
         (laid-out
           (if (and (eq kind :block-record) laid-out (eql 2 (car (first laid-out))))
               (list* (first laid-out)
                      (append (%block-record-extras host record) (rest laid-out)))
               laid-out)))
    (cons (cons -1 ename)
          (pure-data->al-view
           host
           (append (let* ((zero (cons 0 (if entry (third entry) (%data-type-string data))))
                          ;; a DIMSTYLE's handle is its 105 (BricsCAD V25 /
                          ;; V27, AutoCAD 2022: tr2-probe)
                          (five (cons (if (eq kind :dimstyle) 105 5)
                                      (symbol-table-record-id record)))
                          ;; the owner it was read with (a DXF's TABLE
                          ;; handle), else its TABLE object
                          (reactors (%header-reactors data))
                          (owner (let ((stored (%data-group-value (set-difference (ldiff data (member 100 data :key #'car)) reactors
                                                                                  :test #'eq)
                                                                  330)))
                                   (cond (stored (list (cons 330 stored)))
                                         (entry (list (cons 330 (second entry))))))))
                      ;; the entities' rule (%VENDOR-HEADER-ORDER): AutoCAD
                      ;; puts the owner before the handle (its BLOCK_RECORD:
                      ;; -1 0 330 5 100 100 ..., job 17439813490), BricsCAD after
                      ;; ... unless a 102 group comes first: an extension
                      ;; dictionary (AutoCAD's layer 0: -1 0 5 102 360 102 330)
                      (let ((xdict (%extension-dictionary-group
                                    host (symbol-table-record-id record))))
                        ;; the objects that watch it (the array of an
                        ;; anonymous block) after it, as for an entity
                        (when reactors (setf xdict (append xdict reactors)))
                        ;; a DIMSTYLE's 105 handle comes first on both
                        ;; (AutoCAD -1 0 105 330 100 100, tr2-probe)
                        (if (or xdict (eq (%current-product) :bricscad) (eq kind :dimstyle))
                            (list* zero five (append xdict owner))
                            (list* zero (append owner (list five))))))
                   (list (cons 100 "AcDbSymbolTableRecord"))
                   (and entry (list (cons 100 (fourth entry))))
                   laid-out
                   (when kept (list (cons -3 kept))))))))

(defun %cador-block-entity-handles (host)
  "Block name -> BLOCK entity handle, for the active drawing's blocks whose
header carries none (*Model_Space, *Paper_Space, blocks made by commands)."
  (let ((cell (%cador-block-entity-handle-cell host))
        (drawing (cador-active-drawing host)))
    (if (and cell (eq (car cell) drawing))
        (cdr cell)
        (cdr (setf (%cador-block-entity-handle-cell host)
                   (cons drawing (make-hash-table :test #'equalp)))))))

(defun %block-entity-handle (host record &optional (create t))
  "The handle of the BLOCK entity of the block RECORD: its header's (5 . h)
\(a DXF-loaded or entmade block), else one assigned on first need -- unless
CREATE is false, then NIL."
  (let* ((name (symbol-table-record-name record))
         (header (clautolisp.drawing:find-block (cador-active-drawing host) name))
         (stored (%data-group-value header 5)))
    (or stored
        (let ((table (%cador-block-entity-handles host)))
          (or (gethash name table)
              (and create
                   (setf (gethash name table) (cador-allocate-handle host))))))))

(defun %find-block-record-by-entity-handle (host handle)
  "The :block-record SYMBOL-TABLE-RECORD whose BLOCK entity is HANDLE, or NIL."
  (and (stringp handle)
       (block found
         (maphash (lambda (name record)
                    (declare (ignore name))
                    (when (equalp handle (%block-entity-handle host record nil))
                      (return-from found record)))
                  (cador-table host :block-record))
         nil)))

(defun %data-with-handle (data handle)
  "DATA with (5 . HANDLE) right after its (0 . type) pair, any other 5 gone."
  (let* ((stripped (remove-if (lambda (p) (and (consp p) (group-code-equal-p (car p) 5)))
                              data))
         (zero (find-if (lambda (p) (and (consp p) (group-code-equal-p (car p) 0)))
                        stripped)))
    (if zero
        (list* zero (cons 5 handle) (remove zero stripped :test #'eq))
        (cons (cons 5 handle) stripped))))

(defun %block-entity-view (host record ename)
  "The entget view of the BLOCK entity of the block RECORD."
  (let* ((name (symbol-table-record-name record))
         (header (or (clautolisp.drawing:find-block (cador-active-drawing host) name)
                     (symbol-table-record-data record)))
         (first (first (%block-entity-handles host name)))
         (walk (list (cons -2 (handle->ename host (or first (%endblk-handle host record))))))
         (layout (%space-layout-name host name))
         (common (append (list (cons 100 "AcDbEntity")
                               (cons 67 (if (%paper-block-name-p name) 1 0)))
                         ;; a space's BLOCK names its layout (section 12)
                         (and layout (list (cons 410 layout)))
                         (list (cons 8 (or (%data-group-value header 8) "0"))
                               (cons 100 "AcDbBlockBegin"))))
         (flags (cons 70 (or (%data-group-value header 70) 0)))
         (base (cons 10 (or (%data-group-value header 10) (list 0.0d0 0.0d0 0.0d0))))
         ;; the xref path: "" on BricsCAD and for AutoCAD's spaces, the
         ;; block's name for AutoCAD's other blocks (section 12, job 17441114651)
         (path (cons 1 (or (%data-group-value header 1)
                           (if (or layout (eq (%current-product) :bricscad)) "" name))))
         (zero (cons 0 "BLOCK"))
         (five (cons 5 (%block-entity-handle host record)))
         (owner (cons 330 (symbol-table-record-id record))))
    (cons (cons -1 ename)
          (if (eq (%current-product) :bricscad)
              (append (pure-data->al-view
                       host (append (list zero five owner) common
                                    ;; BricsCAD's 71 is 0 (section 12)
                                    (list (cons 2 name) flags (cons 71 0) base
                                          (cons 3 name) path)))
                      walk)
              (append (pure-data->al-view host (append (list zero owner five) common
                                                       (list flags base)))
                      walk
                      (pure-data->al-view host (list (cons 2 name) path)))))))

(defun %space-layout-name (host block-name)
  "The layout a space's BLOCK names; NIL for another block."
  (%layout-name host block-name))

(defun %block-record-extras (host record)
  "The groups a BLOCK_RECORD lists after its 2 (section 12, both products):
its BLOCK entity (360), a space's LAYOUT (340), and the {BLKREFS ...} INSERTs
that reference the block."
  (let* ((name (symbol-table-record-name record))
         (layout (%space-layout-name host name))
         (layout-handle (and layout (%named-object-handle host "ACAD_LAYOUT" layout)))
         (inserts (loop for handle in (reverse (cador-creation-order host))
                        for entity = (cador-find-entity-by-handle host handle)
                        when (and entity
                                  (eq (entity-handle-kind entity) :insert)
                                  (let ((b (%entity-group-value entity 2)))
                                    (and (stringp b) (string-equal b name))))
                          collect handle)))
    (append (list (cons 360 (%block-entity-handle host record)))
            (and layout-handle (list (cons 340 layout-handle)))
            (and inserts
                 (append (list (cons 102 "{BLKREFS"))
                         (mapcar (lambda (h) (cons 331 h)) inserts)
                         (list (cons 102 "}")))))))

(defun %endblk-handle (host record &optional (create t))
  "The handle of the block RECORD's ENDBLK, assigned on first need (NIL when
CREATE is false and it has none yet)."
  (let ((table (%cador-block-entity-handles host))
        (key (list :endblk (symbol-table-record-name record))))
    (or (gethash key table)
        (and create (setf (gethash key table) (cador-allocate-handle host))))))

(defun %find-block-record-by-endblk-handle (host handle)
  "The :block-record SYMBOL-TABLE-RECORD whose ENDBLK is HANDLE, or NIL."
  (and (stringp handle)
       (block found
         (maphash (lambda (name record)
                    (declare (ignore name))
                    (when (equalp handle (%endblk-handle host record nil))
                      (return-from found record)))
                  (cador-table host :block-record))
         nil)))

(defun %endblk-view (host record ename)
  "The entget view of the block RECORD's ENDBLK (entget-pointers section 13):
-1 0 [5 330 | 330 5] 100 67 [410] 8 100, owned by the BLOCK_RECORD."
  (let* ((name (symbol-table-record-name record))
         (header (or (clautolisp.drawing:find-block (cador-active-drawing host) name)
                     (symbol-table-record-data record)))
         (layout (%space-layout-name host name))
         (zero (cons 0 "ENDBLK"))
         (five (cons 5 (%endblk-handle host record)))
         (owner (cons 330 (symbol-table-record-id record))))
    (cons (cons -1 ename)
          (pure-data->al-view
           host
           (append (if (eq (%current-product) :bricscad)
                       (list zero five owner)
                       (list zero owner five))
                   (list (cons 100 "AcDbEntity")
                         (cons 67 (if (%paper-block-name-p name) 1 0)))
                   (and layout (list (cons 410 layout)))
                   (list (cons 8 (or (%data-group-value header 8) "0"))
                         (cons 100 "AcDbBlockEnd")))))))

(defun %non-entity-view (host handle ename &optional applist)
  "The entget view of the object HANDLE names when it is no entity: a table
record, a BLOCK entity or a TABLE object; NIL otherwise. APPLIST is
ENTGET's application list: a table record's XData is shown for it only."
  (let ((record (%find-table-record-by-id host handle)))
    (cond
      (record (%table-record-entget-view host record ename applist))
      ((setf record (%find-block-record-by-entity-handle host handle))
       (%block-entity-view host record ename))
      ((setf record (%find-block-record-by-endblk-handle host handle))
       (%endblk-view host record ename))
      (t (let ((entry (find handle *symbol-tables* :key #'second :test #'equalp)))
           (and entry (%table-object-view host entry ename)))))))

;;; --- Vendor-divergence policy (autolisp-spec ch.25) -------------
;;;
;;; D1 (R13+ ENTMAKE subclass markers) and D3 (ENTMOD on a non-graphical
;;; object) are both divergences the autolisp-spec RESOLVES in AutoCAD's
;;; favour: AutoCAD's documented behaviour is normative, BricsCAD's is a
;;; recognised-but-NOT-condoned divergence (see the ENTMAKE / ENTMAKEX /
;;; ENTMOD *** clautolisp notes in the spec, and ch.25 "Behavior versus
;;; warning, and the divergence taxonomy"). The per-dialect resolution:
;;;   normative behaviour (AutoCAD's: reject / no-op) -- autocad,
;;;                                                      clautolisp, strict
;;;   deviant   behaviour (BricsCAD's: accept / apply) -- bricscad, lax
;;;   warns -- bricscad (the deviant dialect, "not condoned") AND strict
;;;            (any divergence is unsafe to rely on); autocad, clautolisp
;;;            and lax are silent.

(defun %resolved-divergence-action (dialect-name)
  "For a vendor divergence the autolisp-spec resolves in AutoCAD's favour, what
DIALECT-NAME does: :DEVIANT (accept or apply, as BricsCAD) under the BricsCAD
dialects and lax, :NORMATIVE (reject or do nothing, as AutoCAD) elsewhere."
  (case (clautolisp.autolisp-reader:autolisp-dialect-template-name dialect-name)
    ((:lax :bricscad-v26 :bricscad) :deviant)
    (t                              :normative)))

(defun emit-entmake-marker-divergence-warning (operator-name type missing action)
  "Report `[entmake-subclass-marker]': the data of TYPE given to OPERATOR-NAME
omits the R13+ subclass markers MISSING; ACTION is what the dialect does."
  (clautolisp.autolisp-runtime:report-dialect-warning
   "entmake-subclass-marker"
   (list type missing (length missing)
         (if (eq action :normative) "returns nil" "goes on without them"))
   :operator (string operator-name)))

;;; --- Invalid INSERT (cador-entmakex-invalid-insert.issue) ---------
;;;
;;; An INSERT whose group-2 block name does not resolve to a BLOCK_RECORD is
;;; rejected by BOTH AutoCAD and BricsCAD (entmake/entmakex return nil, nothing
;;; is added to the database). This is NOT a vendor divergence — the vendors
;;; agree. cador historically kept a permissive construction mode that accepted
;;; such an INSERT, which hid invalid DXF fixtures until the suite reached a
;;; real CAD. Now: the vendor dialects reject it (match the vendor); clautolisp
;;; keeps the permissive mode but emits [entmakex-invalid-insert]; lax accepts
;;; silently; strict accepts but warns (a divergence of any kind is unsafe).

(defun %pure-group-string (data code)
  "The string value of group CODE in the pure group-code list DATA, or NIL."
  (dolist (pair data nil)
    (when (and (consp pair) (group-code-equal-p (car pair) code)
               (stringp (cdr pair)))
      (return (cdr pair)))))

(defun %vendor-dialect-p (dialect-name)
  "True when DIALECT-NAME is an AutoCAD or BricsCAD dialect (any version)."
  (let ((name (and (symbolp dialect-name) (symbol-name dialect-name))))
    (and name (or (search "AUTOCAD" name) (search "BRICSCAD" name)) t)))

(defun %invalid-insert-action (dialect-name)
  "For entity data both products refuse (an INSERT of an undefined block, a
mistyped pointer group): :REJECT under the vendor dialects, :ACCEPT -- cador's
permissive construction mode, which is reported -- elsewhere."
  (if (%vendor-dialect-p dialect-name) :reject :accept))

(defun emit-entmakex-invalid-insert-warning (operator-name block-name)
  "Report `[entmakex-invalid-insert]': cador accepts an INSERT that AutoCAD and
BricsCAD reject, its group-2 block BLOCK-NAME being undefined."
  (clautolisp.autolisp-runtime:report-dialect-warning
   "entmakex-invalid-insert" (list (or block-name "(unnamed)"))
   :operator (string operator-name)))

(defun %invalid-insert-p (host pure)
  "True when PURE is an INSERT whose group-2 block name does not resolve to a
BLOCK_RECORD in HOST — the immediately checkable INSERT invariant the vendors
enforce at create time."
  (let ((type (%data-type-string pure)))
    (and type (string-equal type "INSERT")
         (let ((block-name (%pure-group-string pure 2)))
           (or (null block-name)
               (not (cador-find-table-record host :block-record block-name)))))))

(defun %group-refusal (host pure)
  "The ERRNO the product leaves when it refuses the entity data PURE for the
value of a common group or for what a LEADER or a HATCH lacks, else NIL. AutoCAD
2022 refuses them all; BricsCAD V25 / V27, with ERRNO 0, only an invalid layer
name and a LEADER without points; the other dialects none. Measured 2026-12-22 (probe-catalogue-gaps.lsp and -2.lsp)."
  (flet ((value (code)
           (cdr (find-if (lambda (pair)
                           (and (consp pair) (group-code-equal-p (car pair) code)))
                         pure)))
         (has (code)
           (find-if (lambda (pair) (and (consp pair) (group-code-equal-p (car pair) code)))
                    pure))
         (record-p (kind name) (cador-find-table-record host kind name))
         ;; (probe-attribute-tags.lsp)
         (spaced-tag-p ()
           (let ((tag (and (string-equal "ATTDEF" (or (%data-type-string pure) "")) (%group (clautolisp.drawing:attribute-parts pure) 2 nil))))
             (and (stringp tag) (find #\Space tag))))
         (invalid-name-p (name)
           (or (%refused-record-name-p name :bar t) (and (char= #\* (char name 0)) (not (%bricscad-p))))))
    (let* ((bricscad
             (and (or (let ((layer (value 8)))
                        (and (stringp layer) (string/= layer "") (invalid-name-p layer)))
                      (and (%marked-p pure "AcDbLeader") (not (has 10)))
                      (spaced-tag-p))
                  0))
           (what nil)
           (autocad
             (let ((color (value 62)) (layer (value 8)) (linetype (value 6)) (style (value 7))
                   (type (or (%data-type-string pure) "")))
               (flet ((refusal (errno given) (setf what given) errno))
                 (cond
                   ((and (integerp color) (not (<= 0 color 256)))
                    (refusal 27 "a colour outside 0 to 256"))
                   ((and (stringp layer) (invalid-name-p layer))
                    (refusal 25 "an invalid name of a layer"))
                   ((and (stringp linetype)
                         (not (member linetype '("ByLayer" "ByBlock" "Continuous")
                                      :test #'string-equal))
                         (not (record-p :ltype linetype)))
                    (refusal 26 "a linetype that the drawing lacks"))
                   ((and (string-equal type "TEXT") (stringp style)
                         (not (record-p :style style)))
                    (refusal 0 "a text style that the drawing lacks"))
                   ((spaced-tag-p) (refusal 0 "a tag with a space"))
                   ((%marked-p pure "AcDbLeader")
                    (and (string-equal type "LEADER") (not (has 10))
                         (refusal 1003 "a LEADER without points")))
                   ((%marked-p pure "AcDbHatch")
                    (and (string-equal type "HATCH") (not (has 91))
                         (refusal 1050 "a HATCH without its group 91"))))))))
      (when (and autocad (not bricscad))
        (clautolisp.autolisp-runtime:report-vendor-divergence
         "entity-group" nil what "nil, nothing made" "accepted"))
      (case (%current-product)
        (:bricscad bricscad)
        (:autocad autocad)))))

(defun %ensure-entity-layer (host data)
  "Add the layer DATA's group 8 names to the LAYER table when it is not there,
white and Continuous, as AutoCAD 2022 and BricsCAD V25 / V27 do when an entity is
entmade on it (2026-12-22)."
  (let ((name (cdr (find-if (lambda (pair)
                              (and (consp pair) (group-code-equal-p (car pair) 8)))
                            data))))
    (when (and (stringp name) (string/= name "")
               (not (cador-find-table-record host :layer name)))
      (cador-add-table-record
       host (make-symbol-table-record
             :kind :layer :name name
             :data (%entmake-table-record-data
                    host :layer (list (cons 0 "LAYER") (cons 2 name) (cons 70 0))))))))

(defun %marked-p (pure marker)
  "Whether PURE has the subclass marker (100 . MARKER)."
  (find-if (lambda (pair)
             (and (consp pair) (group-code-equal-p (car pair) 100) (equalp (cdr pair) marker)))
           pure))

;;; What ENTMAKE fills in when a group is not given: AutoCAD 2022, BricsCAD V25.2 and V27.1,
;;; 2026-12-23 (probe-entmake-required.lsp).

(defparameter *entmake-filled-in-groups*
  '(("POLYLINE" (66 . 1) (10 0.0d0 0.0d0 0.0d0) (70 . 0))
    ("LWPOLYLINE" (70 . 0))
    ("MTEXT" (10 0.0d0 0.0d0 0.0d0) (40 . :text-size) (1 . ""))
    ("ELLIPSE" (41 . 0.0d0) (42 . #.(* 2 pi))))
  "(TYPE (CODE . VALUE) ...): in both products.")

(defparameter *bricscad-filled-in-groups*
  (let ((origin '(0.0d0 0.0d0 0.0d0)))
    `(("POINT" (10 ,@origin))
      ("INSERT" (10 ,@origin))
      ("ELLIPSE" (10 ,@origin))
      ("3DFACE" (10 ,@origin) (11 ,@origin) (12 ,@origin) (13 ,@origin))))
  "The points BricsCAD fills in; AutoCAD makes no entity.")

(defun %with-filled-in-groups (host data)
  "The groups DATA of an ENTMAKE with those the product fills in."
  (let ((type (%data-type-string data)))
    (flet ((absent (table)
             (loop for pair in (rest (assoc type table :test #'equalp))
                   unless (%data-has-code-p data (car pair)) collect pair)))
      (let ((filled (loop for (code . value) in (absent *entmake-filled-in-groups*)
                          collect (cons code (if (eq value :text-size)
                                                 (%num (%sysvar-value host "TEXTSIZE" 2.5d0))
                                                 (if (consp value) (copy-list value) value)))))
            (only-bricscad (absent *bricscad-filled-in-groups*)))
        (when only-bricscad
          (clautolisp.autolisp-runtime:report-vendor-divergence
           "entity-group" nil (format nil "for ~A ~A without the point ~D"
                                      (if (find (char type 0) "AEIO" :test #'char-equal) "an" "a")
                                      type (car (first only-bricscad)))
           "nil, nothing made" "the point is (0 0 0)")
          (when (%bricscad-p)
            (setf filled (append filled (loop for (code . value) in only-bricscad
                                              collect (cons code (copy-list value)))))))
        (if (equalp type "LWPOLYLINE")
            ;; before the vertices, of which 90 is always the number
            (let ((at (or (position 10 data :key #'car) (length data)))
                  (count (count 10 data :key #'car)))
              (flet ((of-all-p (pair) (member (car pair) '(38 39))))
                (append (loop for pair in (subseq data 0 at)
                              collect (if (eql 90 (car pair)) (cons 90 count) pair))
                        filled
                        ;; the elevation and the thickness can be given after the vertices
                        (remove-if-not #'of-all-p (nthcdr at data))
                        (remove-if #'of-all-p (nthcdr at data)))))
            (append data filled))))))

(defun %with-multiline-style (host data)
  "The groups DATA of an ENTMAKE: those of an MLINESTYLE with its lines from the highest to the
lowest, and its name in capitals on AutoCAD; those of an MLINE with its style (2, 340) as the
product writes it. Other DATA as it is. (probe-multiline-styles*.lsp)"
  (let ((type (%data-type-string data)) (name (cdr (assoc 2 data))))
    (cond
      ((equalp type "MLINESTYLE")
       (when (and (stringp name) (string/= name (string-upcase name)))
         (clautolisp.autolisp-runtime:report-vendor-divergence
          "entity-group" nil "for an MLINESTYLE a name in small letters"
          "the name is written in capitals" "the name stays as given")
         (unless (%bricscad-p)
           (setf data (substitute (cons 2 (string-upcase name)) (assoc 2 data) data :count 1))))
       (let* ((at (position 49 data :key #'car))
              (elements '()))
         (loop for pair in (and at (nthcdr at data))
               do (if (eql 49 (car pair)) (push (list pair) elements) (push pair (first elements))))
         (if (null at)
             data
             (append (subseq data 0 at)
                     (mapcan #'reverse
                             (stable-sort (nreverse elements) #'>
                                          :key (lambda (element) (cdr (car (last element))))))))))
      ((and (equalp type "MLINE") (stringp name) (not (%data-has-code-p data 340)))
       (multiple-value-bind (handle own-name) (funcall '%mline-style host name)
         (if handle
             (loop for pair in data
                   if (eql 2 (car pair)) collect (cons 2 own-name) and collect (cons 340 handle)
                   else collect pair)
             data)))
      (t data))))

;;; For entmake-objects.lisp.
(defparameter *object-groups*
  '(("DICTIONARY" "AcDbDictionary" (280 0 :none) (281 1 1))
    ("DICTIONARYVAR" "DictionaryVariables" (280 0 0) (1 :none ""))
    ("GROUP" "AcDbGroup" (300 "" "") (70 0 0) (71 1 1))
    ("SCALE" "AcDbScale" (70 :needed 0) (300 :needed "") (140 :needed 1.0d0) (141 :needed 1.0d0)
     (290 :needed 0))
    ("SORTENTSTABLE" "AcDbSortentsTable")
    ("IDBUFFER" "AcDbIdBuffer")
    ("VLO-VL" "vlo_VL")
    ("LAYER_INDEX" "AcDbIndex" (40 :needed 0.0d0) "AcDbLayerIndex")
    ("LAYER_FILTER" "AcDbFilter" "AcDbLayerFilter")
    ("RASTERVARIABLES" "AcDbRasterVariables" (90 0 0) (70 1 1) (71 1 1) (72 1 0))
    ("WIPEOUTVARIABLES" "AcDbWipeoutVariables" (70 1 1))
    ("IMAGEDEF" "AcDbRasterImageDef" (90 0 0) (1 "" "") (10 (1.0d0 1.0d0 0.0d0) (1.0d0 1.0d0 0.0d0))
     (11 (1.0d0 1.0d0 0.0d0) (0.0d0 0.0d0 0.0d0)) (280 0 1) (281 0 0))
    ("SUN" "AcDbSun" (90 :unknown 1) (290 :unknown 0) (63 :unknown 7) (421 :unknown 16777215)
     (40 :unknown 1.0d0) (291 :unknown 1) (91 :unknown 2455826) (92 :unknown 54000000)
     (292 :unknown 0) (70 :unknown 2) (71 :unknown 256) (280 :unknown 1))
    ("DATATABLE" "AcDbDataTable" (70 :unknown 2) (90 :unknown 1) (91 :unknown 0) (1 :unknown "")
     (92 :unknown 0) (2 :unknown ""))
    ("VBA_PROJECT" "AcDbVbaProject" (90 :unknown 0))
    ("MLINESTYLE" "AcDbMlineStyle" (2 :unknown "") (70 :unknown 0) (3 :unknown "")))
  "(TYPE PART...), in the order of the products. A PART is a marker, or (CODE AUTOCAD BRICSCAD): what
each product writes when the group CODE is not given, :NEEDED when it makes nothing then, :NONE when it
writes nothing, :UNKNOWN when that was not measured (nothing is written).")

(defparameter *entity-groups*
  '(("SHAPE" "AcDbShape" (10 :needed :needed) (40 :needed :needed) (2 :needed :needed) (50 0.0d0 0.0d0)
     (41 1.0d0 1.0d0) (51 0.0d0 0.0d0) (210 (0.0d0 0.0d0 1.0d0) (0.0d0 0.0d0 1.0d0)))
    ("LIGHT" "AcDbLight" (90 :unknown 1) (1 :unknown "") (70 :unknown 3) (290 :unknown 1)
     (63 :unknown 7) (421 :unknown 16777215) (291 :unknown 0) (40 :unknown 1.0d0)
     (10 :unknown (0.0d0 0.0d0 0.0d0)) (11 :unknown (1.0d0 1.0d0 1.0d0)) (72 :unknown 0)
     (292 :unknown 0) (41 :unknown 1.0d0) (42 :unknown 10.0d0) (50 :unknown #.(/ pi 4))
     (51 :unknown #.(* 50 (/ pi 180))) (293 :unknown 1) (73 :unknown 0) (91 :unknown 256)
     (280 :unknown 1))
    ("OLE2FRAME" "AcDbOle2Frame" (70 :unknown 2) (3 :unknown "") (10 :unknown (0.0d0 0.0d0 0.0d0))
     (11 :unknown (0.0d0 0.0d0 0.0d0)) (71 :unknown 0) (72 :unknown 0) (73 :unknown 1))
    ("VIEWPORT" "AcDbViewport" (10 :unknown (0.0d0 0.0d0 0.0d0)) (40 :unknown 0.0d0)
     (41 :unknown 0.0d0) (68 :unknown 0) (69 :unknown -1) (12 :unknown (0.0d0 0.0d0 0.0d0))
     (13 :unknown (0.0d0 0.0d0 0.0d0)) (14 :unknown (10.0d0 10.0d0 0.0d0))
     (15 :unknown (10.0d0 10.0d0 0.0d0)) (16 :unknown (0.0d0 0.0d0 1.0d0))
     (17 :unknown (0.0d0 0.0d0 0.0d0)) (42 :unknown 50.0d0) (43 :unknown 0.0d0) (44 :unknown 0.0d0)
     (45 :unknown -1.0d0) (50 :unknown 0.0d0) (51 :unknown 0.0d0) (72 :unknown 100)
     (90 :unknown 557152) (1 :unknown "") (281 :unknown 0) (71 :unknown 1) (74 :unknown 0)
     (110 :unknown (0.0d0 0.0d0 0.0d0)) (111 :unknown (1.0d0 0.0d0 0.0d0))
     (112 :unknown (0.0d0 1.0d0 0.0d0)) (79 :unknown 0) (146 :unknown 0.0d0) (170 :unknown 0)
     (61 :unknown 5) (292 :unknown 0) (282 :unknown 1) (141 :unknown 0.0d0) (142 :unknown 0.0d0)
     (63 :unknown 256)))
  "As *OBJECT-GROUPS*, for entities.")

(defun %object-data-p (data)
  "Whether DATA are those of an object of the dictionaries, not of an entity."
  (let* ((type (%data-type-string data)) (family (and type (clautolisp.drawing:find-entity-family type))))
    (if family
        (not (clautolisp.drawing:entity-family-graphical-p family))
        (and (or (assoc type *object-groups* :test #'equalp)
                 (member type clautolisp.drawing::*object-type-names* :test #'equalp))
             t))))

(defun %layered-type-p (type)
  "Whether ENTMAKE puts an entity of the TYPE on the current layer when the data have no group 8."
  (let ((family (and type (clautolisp.drawing:find-entity-family type))))
    (if family
        (and (clautolisp.drawing:entity-family-graphical-p family)
             (not (clautolisp.drawing:entity-family-subentity-p family)))
        (and (member type '("DIMENSION" "LEADER" "MULTILEADER" "TOLERANCE" "HATCH" "MLINE" "SHAPE" "ARC_DIMENSION" "ACAD_TABLE"
                            "LARGE_RADIAL_DIMENSION" "WIPEOUT" "IMAGE" "MPOLYGON" "VIEWPORT" "LIGHT"
                            "PDFUNDERLAY" "PDFREFERENCE" "OLE2FRAME" "CAMERA" "SECTIONOBJECT" "HELIX" "MESH" "3DSOLID" "REGION"
                            "BODY" "SURFACE" "PLANESURFACE" "EXTRUDEDSURFACE" "LOFTEDSURFACE"
                            "REVOLVEDSURFACE" "SWEPTSURFACE" "NURBSURFACE")
                     :test #'equalp)
             t))))

(defparameter *types-with-single-groups* '("LINE" "CIRCLE" "ARC" "POINT" "TEXT" "MTEXT" "ELLIPSE" "3DFACE" "SOLID" "TRACE"
                                             "INSERT" "LEADER")
  "The types none of whose groups but 100, 102 and 330, those of the contents and the columns of an MTEXT, and the points of a LEADER,
is there more than once.")

(defun %polyline-with-groups-once (pure)
  "The groups PURE of an LWPOLYLINE, whose points keep their widths, their bulge and their number once each and what is given last; so
does the polyline its own groups. Its one width for all (43) is that of every point, whatever they say. A second 90 makes AutoCAD forget
the points before it; here they stay, as on BricsCAD, which counts them (probe-entmod-group-twice.lsp, -2)."
  (let ((width (%has-group-p 43 pure)) (late nil) (result '()) (own '()) (point nil) (depth 0))
    (dolist (pair pure)
      (let ((code (and (consp pair) (car pair))))
        (when (eql code 102) (setf depth (if (equal (cdr pair) "}") 0 1)))
        (flet ((once (cells)
                 ;; PAIR takes the place of the one in CELLS that has its code; true when there is one
                 (let ((cell (find code cells :key #'caar)))
                   (when cell (unless (eql code 90) (setf (car cell) pair)) t))))
          (cond ((or (not (integerp code)) (plusp depth)) (push pair result))
                ((eql code 10) (push pair result) (setf point '()))
                ((member code '(40 41 42 91))
                 (unless (once point) (push pair result) (push result point)))
                ((member code '(38 39 43 70 90 210))
                 (cond ((not (once own))
                        (push pair result)
                        (push result own)
                        ;; with the groups of the polyline, where ENTGET has it
                        (when (and (eql code 43) (%has-group-p 10 (rest result))) (setf late pair)))
                       ((and (eql code 90) (%has-group-p 10 result))
                        (funcall '%report-entity-group "LWPOLYLINE" "a second group 90 after the points"
                                 "a polyline without the points before it" "the points stay"))))
                (t (push pair result))))))
    (when width (setf width (%last-group 43 pure)))
    (setf result (nreverse result))
    (when late
      (let* ((groups (remove 43 result :key #'car)) (at (position 10 groups :key #'car)))
        (setf result (append (subseq groups 0 at) (list (cons 43 width)) (nthcdr at groups)))))
    (mapcar (lambda (pair) (if (and width (consp pair) (member (car pair) '(40 41))) (cons (car pair) width) pair)) result)))

(defparameter *groups-of-last-class*
  '(("ATTDEF" ("AcDbAttributeDefinition" 2 3 70 73 74 280)) ("DIMENSION" ("AcDbAlignedDimension" 12 13 14)))
  "TYPE and the last class marker of its data with the groups of that class.")

(defun %last-class-groups-once (pure)
  "The groups PURE of an ATTDEF or an aligned DIMENSION with those of its last class once, with the value given last; NIL when AutoCAD
refuses them: a group of a class before, given again behind the last marker, which BricsCAD ignores (probe-entmod-group-twice-2.lsp)."
  (let* ((at (position-if (lambda (pair) (and (consp pair) (eql 100 (car pair)))) pure :from-end t))
         ;; the lines of an attribute, behind the 101, have groups of their own
         (codes (and at (not (%has-group-p 101 pure)) (cdr (assoc (cdr (nth at pure)) (rest (assoc (%data-type-string pure) *groups-of-last-class* :test #'equalp))
                                    :test #'equalp)))))
    (if (null codes)
        pure
        (let ((head (subseq pure 0 (1+ at))) (seen '()))
          (append head
                  (loop with own = (nthcdr (1+ at) pure)
                        for pair in own
                        for code = (and (consp pair) (car pair))
                        if (and (member code codes) (member code seen)) do (progn)
                        else if (member code codes) collect (progn (push code seen) (cons code (%last-group code own)))
                        else if (and (integerp code) (< code 1000) (not (member code '(100 102 330 360))) (%has-group-p code head)
                                     (not (member code +entity-common-groups+)))
                               do (funcall '%report-entity-group (%data-type-string pure)
                                           (format nil "a group ~D again, behind the marker of a class that does not have it" code)
                                           "nil, nothing done" "the group is ignored")
                                  (when (eq :autocad (%current-product)) (return-from %last-class-groups-once nil))
                        else collect pair))))))

(defun %with-groups-once (pure)
  "PURE, of one of these types, with each group once: where it is first, with the value given last, as the products make
it (BricsCAD V26, 2026-12-25: probes/sunset/probe-line-spacing-and-groups-twice.lsp; AutoCAD 2022, BricsCAD V25 and V27, 2026-12-27:
probe-entmod-group-twice.lsp)."
  (if (not (member (%data-type-string pure) *types-with-single-groups* :test #'equalp))
      ;; what is not one of these types, but for the light polyline, stays
      (if (equalp "LWPOLYLINE" (%data-type-string pure)) (%polyline-with-groups-once (%last-common-groups pure)) pure)
      (let ((seen '()) (depth 0)
            (several (cond ((equalp "MTEXT" (%data-type-string pure)) '(1 3 48 49 50 75 76 78 79 100 102 330 360))
                           ((equalp "LEADER" (%data-type-string pure)) '(10 100 102 330 360))
                           (t '(100 102 330 360)))))
        (loop for pair in pure
              for code = (and (consp pair) (car pair))
              do (when (eql code 102) (setf depth (if (equal (cdr pair) "}") 0 1)))
              if (or (not (integerp code)) (plusp depth) (member code several) (<= 1000 code)) collect pair
              else unless (member code seen)
                     collect (progn (push code seen) (cons code (%last-group code pure)))))))

(defun %with-one-content (pure)
  "PURE, of an MTEXT with several groups 1, with one that has all their strings, as the three products make it
(2026-12-25: probes/sunset/probe-line-spacing-and-groups-twice.lsp)."
  (flet ((content-p (pair) (and (consp pair) (eql 1 (car pair)) (stringp (cdr pair)))))
    (if (and (equalp "MTEXT" (%data-type-string pure)) (< 1 (count-if #'content-p pure)))
        (let ((whole (apply #'concatenate 'string (mapcar #'cdr (remove-if-not #'content-p pure)))) (done nil))
          (loop for pair in pure
                if (not (content-p pair)) collect pair
                else unless done collect (progn (setf done t) (cons 1 whole))))
        pure)))

(defun %with-trimmed-layer (data)
  "The groups DATA for ENTMAKE: BricsCAD leaves out the blanks around the name of the layer, AutoCAD refuses it
(probe-valid-names.lsp)."
  (let* ((pair (find-if (lambda (pair) (and (consp pair) (group-code-equal-p (car pair) 8))) data))
         (name (and pair (%com-string (cdr pair)))) (own (and name (string-trim " " name))))
    (cond ((or (null name) (string= own name) (string= own "") (null (%current-product))) data)
          (t (%report-entity-group "ENTITY" "a layer with a blank before or after its name" "nil, nothing made" "the name without it")
             (if (%bricscad-p) (substitute (cons (car pair) own) pair data :test #'eq) data)))))

(defun %host-add-entity (host data operator-name &optional owner)
  "Shared worker for HOST-ENTMAKE / HOST-ENTMAKEX. Validate + normalise
DATA against the entity-family registry (clautolisp.drawing), add the
entity to the active drawing, fire the object-appended reactor events,
and return (values ENTITY ENAME). Returns (values NIL NIL) when the
data does not describe a creatable entity — the vendor ENTMAKE/ENTMAKEX
contract is to return nil (and set ERRNO), NOT to raise, on a bad
group-code list. Only a genuinely non-list argument raises, and that is
caught upstream in the builtin (REQUIRE-PROPER-LIST).

Divergence D1: an R13+ entity whose data omits its (100 . \"AcDb...\")
subclass markers is REJECTED (nil) under the normative dialects (autocad,
clautolisp, strict) per the autolisp-spec, and ACCEPTED (markers
synthesised) under the deviant/lenient dialects (bricscad, lax). strict
and bricscad additionally warn."
  (when (member operator-name '(entmake entmakex))
    (%vet-pointer-groups data operator-name))
  (setf clautolisp.autolisp-runtime:*entmake-failure-reason* nil)
  (when (member operator-name '(entmake entmakex)) (setf data (%with-trimmed-layer data)))
  (let* ((pure (%normalise-text-alignment
                (%normalise-entmade-arc-angles
                 (let ((pure (al-data->pure data operator-name host)))
                   (when (member operator-name '(entmake entmakex))
                     (setf pure (or (%last-class-groups-once pure) (return-from %host-add-entity (values nil nil)))))
                   (cond ((not (member operator-name '(entmake entmakex))) pure)
                         ((member (%data-type-string pure) '("ATTDEF" "ATTRIB") :test #'equalp) (funcall '%entmade-attribute pure))
                         (t (%with-one-content (%with-groups-once pure)))))
                 operator-name)))
         (drawing (cador-active-drawing host))
         (missing-markers (clautolisp.drawing:entity-dxf-missing-markers pure)))
    ;; An INSERT referencing an undefined block is rejected by both vendors
    ;; (cador-entmakex-invalid-insert.issue). Only ENTMAKE / ENTMAKEX are
    ;; validated here — the command-engine INSERT stand-in stays permissive.
    (when (and (member operator-name '(entmake entmakex))
               (%invalid-insert-p host pure))
      (when (eq :reject (%invalid-insert-action
                         (clautolisp.autolisp-runtime:current-evaluation-dialect-name)))
        (return-from %host-add-entity (values nil nil)))
      (emit-entmakex-invalid-insert-warning operator-name (%pure-group-string pure 2)))
    (when (member operator-name '(entmake entmakex))
      (setf pure (%normalise-mtext-direction
                  host (%with-multiline-style host (%with-filled-in-groups host pure))))
      (setf pure (or (%with-polyline-run host pure)
                     (return-from %host-add-entity (values nil nil))))
      (when (equalp (%data-type-string pure) "SPLINE")
        (setf pure (or (funcall '%as-made-spline pure)
                       (return-from %host-add-entity (values nil nil)))))
      ;; the groups of an object are not those all entities have
      (let ((refusal (and (not (%object-data-p pure)) (%group-refusal host pure))))
        (when refusal
          (setf clautolisp.autolisp-runtime:*entmake-failure-reason* refusal)
          (return-from %host-add-entity (values nil nil)))))
    ;; AutoCAD 2022 refuses an XRECORD whose data has an AcDbEntity marker;
    ;; BricsCAD V25 / V27 take it (measured 2026-12-22).
    (when (and (equalp (%data-type-string pure) "XRECORD")
               (find-if (lambda (pair)
                          (and (consp pair) (eql (car pair) 100)
                               (equalp (cdr pair) "AcDbEntity")))
                        pure)
               (progn
                 (clautolisp.autolisp-runtime:report-vendor-divergence
                  "entity-group" nil "for an XRECORD the marker AcDbEntity"
                  "nil, nothing made" "accepted")
                 (eq (%current-product) :autocad)))
      (setf clautolisp.autolisp-runtime:*entmake-failure-reason* 1206)
      (return-from %host-add-entity (values nil nil)))
    (when missing-markers
      (let ((action (%resolved-divergence-action
                     (clautolisp.autolisp-runtime:current-evaluation-dialect-name))))
        (emit-entmake-marker-divergence-warning operator-name (%data-type-string pure)
                                                missing-markers action)
        (when (eq action :normative)
          ;; ERRNO 1206, "no such class" (AutoCAD 2022, 2026-12-22)
          (setf clautolisp.autolisp-runtime:*entmake-failure-reason* 1206)
          (return-from %host-add-entity (values nil nil)))))
    (when (and (member operator-name '(entmake entmakex)) (not (%data-has-code-p pure 8))
               (%layered-type-p (%data-type-string pure)))
      (setf pure (append pure (list (cons 8 (%current-layer-name host))))))
    (let ((takes (funcall '%takes-current-properties host operator-name pure)))
      (when takes
        (setf pure (funcall '%with-current-properties host pure takes))))
    ;; BricsCAD: a text has the current style, not Standard (probe-entmake-current-styles.lsp, 2026-12-30)
    (when (and (member operator-name '(entmake entmakex)) (not (%data-has-code-p pure 7))
               (member (%data-type-string pure) '("TEXT" "MTEXT" "ATTDEF" "ATTRIB") :test #'equalp))
      (let ((style (funcall '%current-text-style host)))
        (unless (string-equal style "Standard")
          (funcall '%report-entity-group (string-upcase (%data-type-string pure)) "without a style, when the current one is not Standard" "Standard" "the current one")
          (when (eq (%current-product) :bricscad)
            (setf pure (append pure (list (cons 7 style))))))))
    (when (member operator-name '(entmake entmakex))
      ;; both products: a DIMENSION needs its type, an MLINE its style
      (let ((needed (cdr (assoc (%data-type-string pure) '(("DIMENSION" . 70) ("MLINE" . 2))
                                :test #'equalp))))
        (when (and needed (not (%data-has-code-p pure needed)))
          (setf clautolisp.autolisp-runtime:*entmake-failure-reason* :missing-group)
          (return-from %host-add-entity (values nil nil))))
      (setf pure (or (%with-annotation-groups host pure)
                     (return-from %host-add-entity (values nil nil)))))
    (multiple-value-bind (normalised reason failure)
        (clautolisp.drawing:validate-entity-dxf (%with-recorded-names host (%with-header-widths host pure)))
      (declare (ignore reason))
      (setf clautolisp.autolisp-runtime:*entmake-failure-reason* failure)
      (when (and normalised (eq (%current-product) :bricscad))
        (setf normalised (%bricscad-xrecord-drop-explicit-280 pure normalised)))
      (if (null normalised)
          (values nil nil)
          (let* ((owned (%link-subentity-owner
                         host (if (%object-data-p normalised) normalised (%without-space-groups normalised))))
                 (entity (handler-case
                             (clautolisp.drawing:add-entity
                              drawing owned
                              ;; OWNER (InsertBlock's target space), or
                              ;; the block whose entmake definition run
                              ;; is open — NIL = model space.
                              :block (or owner
                                         (car (cador-open-block-definition
                                               host))
                                         (%new-entity-block host normalised operator-name)))
                           (clautolisp.drawing:drawing-error () nil))))
            (if (null entity)
                (values nil nil)
                (let ((ename (handle->ename host (entity-handle-id entity))))
                  (when (and (member operator-name '(entmake entmakex))
                             (%current-product) (not (%object-data-p normalised)))
                    (%ensure-entity-layer host normalised))
                  (%update-open-complex host entity normalised)
                  (when (and (member operator-name '(entmake entmakex)) (%bricscad-p)
                             (equalp "IMAGE" (%data-type-string normalised)))
                    (funcall '%note-copied-image host entity))
                  (when (and (member operator-name '(entmake entmakex))
                             (member (entity-handle-kind entity) '(:pdfunderlay :pdfreference)))
                    (funcall '%note-new-underlay host entity))
                  ;; AutoCAD makes the settings with the first one, BricsCAD does not (probe-bare-objects.lsp)
                  (when (and (member operator-name '(entmake entmakex)) (eq (%current-product) :autocad)
                             (member (entity-handle-kind entity) '(:wipeout :image)))
                    (funcall '%ensure-raster-variables host (entity-handle-kind entity)))
                  (when (and (member operator-name '(entmake entmakex)) (not (%object-data-p normalised)))
                    (%note-given-groups host entity data))
                  (funcall '%take-new-text host entity operator-name)
                  (%signal-entity-appended entity)
                  (values entity ename))))))))

;;; --- Complex-entity ownership (330 owner of subentities) --------
;;;
;;; A POLYLINE / INSERT opens a run of subentities (VERTEX / ATTRIB)
;;; terminated by a SEQEND. When the run is open, each subentity's
;;; owner (group 330) is the header's handle unless the caller supplied
;;; one, matching the AutoCAD/BricsCAD create-sequence contract; the
;;; SEQEND closes the run. ENTNEXT then walks header -> subentities ->
;;; seqend naturally, since they are in creation order.

(defun %data-has-code-p (data code)
  (dolist (pair data nil)
    (when (and (consp pair) (group-code-equal-p (car pair) code))
      (return t))))

(defun %link-subentity-owner (host normalised)
  "If NORMALISED is a subentity (VERTEX / ATTRIB / SEQEND) created while
a complex header's run is open, and it carries no explicit (330 . owner)
group, append the header's handle as its owner. Returns the possibly
augmented data."
  (let* ((type (%data-type-string normalised))
         (family (clautolisp.drawing:find-entity-family type))
         (open (cador-open-complex-handle host)))
    (if (and family
             (clautolisp.drawing:entity-family-subentity-p family)
             open
             (not (%data-has-code-p normalised 330)))
        (append normalised (list (cons 330 open)))
        normalised)))

(defun %with-header-widths (host data)
  "The groups DATA; AutoCAD gives a VERTEX without widths those of its 2D POLYLINE
(probe-pedit-curves-2.lsp)."
  (let* ((open (and (not (%bricscad-p)) (equalp "VERTEX" (%data-type-string data))
                    (cador-open-complex-handle host)))
         (header (and open (cador-find-entity-by-handle host open))))
    (if (and header (not (logtest (+ 8 16 64) (or (%entity-group-value header 70) 0))))
        (append data (loop for code in '(40 41)
                           for width = (%entity-group-value header code)
                           when (and width (/= 0 width) (not (%data-has-code-p data code)))
                             collect (cons code width)))
        data)))

(defun %update-open-complex (host entity normalised)
  "Update the host's open-complex run state after ENTITY was created
from NORMALISED: a POLYLINE / INSERT opens a run (records its handle);
a SEQEND closes it."
  (let* ((type (%data-type-string normalised))
         (family (clautolisp.drawing:find-entity-family type)))
    (cond
      ((and family (clautolisp.drawing:entity-family-complex-p family))
       (setf (cador-open-complex-handle host)
             (clautolisp.drawing:entity-handle-id entity)))
      ((and type (string-equal type "SEQEND"))
       (setf (cador-open-complex-handle host) nil)))))

;;; --- Block-definition creation through ENTMAKE -------------------
;;;
;;; The vendor contract (AutoLISP Reference, entmake): entmake of a
;;; (0 . "BLOCK") header opens a block definition; the entities entmade
;;; next belong to it; entmake of (0 . "ENDBLK") completes it — the
;;; definition is added to the block table and entmake returns the
;;; block's NAME (not an entity list). An anonymous block is requested
;;; with name "*U" plus bit 0 of the 70 flags; the actual "*U<n>" name
;;; is allocated at open and returned by the closing ENDBLK.

(defun %allocate-anonymous-block-name (host &optional (given "*U"))
  "A fresh \"*U<n>\" anonymous-block name not present in the
:block-record table; with the letters of GIVEN, a name that begins with *."
  (loop with letters = (string-right-trim "0123456789" given)
        for n from 0
        for name = (format nil "~A~D" letters n)
        unless (cador-find-table-record host :block-record name)
          return name))

(defun %entmake-open-block (host pure)
  "ENTMAKE of a (0 . \"BLOCK\") header: open a block-definition run.
Returns the echoed header on success; NIL (the vendor entmake failure
value) when the header names no block. A definition left open by an
interrupted factory (an error between BLOCK and ENDBLK, swallowed by
the caller's *error*) is ABANDONED — its collected entities stay
orphaned under the abandoned name, never registered — so one failed
factory cannot silently break every later one. Under the vendor dialects the
new BLOCK is refused too, as on AutoCAD 2022 and BricsCAD V27: both
definitions are lost, and the next entities go to the drawing. An invalid
name is refused there. (probe-block-definition-errors.lsp, 2026-12-22;
AutoCAD also opens a definition without a 2, which its ENDBLK then refuses,
ERRNO 43: not done.)"
  (let ((name (%data-group-value pure 2))
        (flags (or (%data-group-value pure 70) 0)))
    (when (cador-open-block-definition host)
      (setf (cador-open-block-definition host) nil)
      (when (%current-product)
        (setf clautolisp.autolisp-runtime:*entmake-failure-reason* :nested-block)
        (return-from %entmake-open-block nil)))
    (cond
      ((not (and (stringp name) (plusp (length name))))
       (setf clautolisp.autolisp-runtime:*entmake-failure-reason* :no-block-name)
       nil)
      ((and (%current-product) (%refused-record-name-p name))
       (setf clautolisp.autolisp-runtime:*entmake-failure-reason* :invalid-block-name)
       nil)
      (t
       (when (and (%current-product) (char= #\* (char name 0)) (not (%layout-block-name-p name))
                  (not (and (integerp flags) (logbitp 0 flags))))
         (%report-entity-group "BLOCK" "a name that begins with * without the flag 1" "nil, nothing made" "a block with a number after that name")
         (when (eq :autocad (%current-product))
           (setf clautolisp.autolisp-runtime:*entmake-failure-reason* :invalid-block-name)
           (return-from %entmake-open-block nil)))
       (when (if (and (%current-product) (char= #\* (char name 0)) (not (%layout-block-name-p name)))
                 (or (%bricscad-p) (not (cador-find-table-record host :block-record name)))
                 (and (integerp flags) (logbitp 0 flags) (string-equal name "*U")))
         (setf name (%allocate-anonymous-block-name host (if (%bricscad-p) name "*U"))
               pure (substitute-if (cons 2 name) (lambda (pair) (and (consp pair) (eql 2 (car pair)))) pure)))
       ;; Redefinition: the new run replaces the old definition — its
       ;; previous contents are erased now, so the entities entmade
       ;; before the ENDBLK are the whole new content.
       (when (cador-find-table-record host :block-record name)
         (loop for handle in (clautolisp.drawing:drawing-creation-order
                              (cador-active-drawing host))
               for entity = (gethash handle (cador-entities host))
               when (and entity
                         (entity-handle-block entity)
                         (string-equal (entity-handle-block entity) name))
                 do (setf (entity-handle-deleted-p entity) t)))
       ;; (NAME HEADER RECORD). The block-record is created NOW and added to
       ;; the table at ENDBLK: ENTMAKEX of the BLOCK must return the block's
       ;; ename at once (measured on AutoCAD and BricsCAD), and it has to be
       ;; the same ename TBLOBJNAME gives once the definition is closed.
       (setf (cador-open-block-definition host)
             (list name pure
                   (make-symbol-table-record
                    :kind :block-record :name name :data pure
                    ;; Its handle now, for that ename: a redefinition
                    ;; keeps the record's handle, as on the vendors.
                    :id (let ((old (cador-find-table-record
                                    host :block-record name)))
                          (if old
                              (symbol-table-record-id old)
                              (cador-allocate-handle host))))
                   ;; and its BLOCK entity's, which ENTMAKEX returns
                   (let ((old (cador-find-table-record host :block-record name)))
                     (if old
                         (%block-entity-handle host old)
                         (cador-allocate-handle host)))))
       (pure-data->al-view host pure)))))

(defun %open-block-ename (host)
  "The ename of the block definition being built, or NIL."
  (let ((open (cador-open-block-definition host)))
    (and open (handle->ename host (fourth open)))))

(defun %entmake-close-block (host)
  "ENTMAKE of (0 . \"ENDBLK\"): complete the open block definition.
Registers it in the :block-record table and the drawing's block
registry, and returns the block's name (the vendor contract); NIL when
no definition is open."
  (let ((open (cador-open-block-definition host)))
    (unless open
      (setf clautolisp.autolisp-runtime:*entmake-failure-reason* :no-open-block))
    (and open
         (let ((name (first open))
               (header (second open)))
           (cador-add-table-record host (third open))
           (clautolisp.drawing:add-block (cador-active-drawing host)
                                         name (%data-with-handle header (fourth open)))
           (setf (cador-open-block-definition host) nil)
           (clautolisp.autolisp-runtime:make-autolisp-string name)))))

(defparameter *entmake-table-record-kinds*
  ;; The symbol tables ENTMAKE / ENTMAKEX add a record to. BLOCK_RECORD is
  ;; not one: a block is defined by the BLOCK ... ENDBLK run above.
  '(("LAYER" . :layer) ("LTYPE" . :ltype) ("STYLE" . :style)
    ("VPORT" . :vport) ("DIMSTYLE" . :dimstyle) ("UCS" . :ucs)
    ("VIEW" . :view) ("APPID" . :appid)))

(defun %entmake-table-record-kind (pure)
  "The table kind PURE adds a record to -- its type names a symbol table --
or NIL (an ordinary entity). The subclass markers of the references'
examples are not needed: BricsCAD V25 / V27 add ((0 . \"LAYER\") (2 . NAME)
...) to the layer table without them (sr-probe.lsp section F, 2026-12-14)."
  (cdr (assoc (%data-type-string pure) *entmake-table-record-kinds*
              :test #'equalp)))

(defparameter *entmake-table-record-defaults*
  '((:layer (70 . 0) (62 . 7) (6 . "Continuous"))
    (:ltype (70 . 0) (3 . "") (72 . 65) (73 . 0) (40 . 0d0))
    (:style (70 . 0) (40 . 0.2d0) (41 . 1d0) (50 . 0d0) (71 . 0) (42 . 2.5d0)
            (3 . "") (4 . ""))
    (:ucs (70 . 0) (10 0d0 0d0 0d0) (11 1d0 0d0 0d0) (12 0d0 1d0 0d0) (79 . 0)
          (146 . 0d0))
    (:view (70 . 0) (40 . 1d0) (10 0d0 0d0) (41 . 1d0) (11 0d0 0d0 1d0)
           (12 0d0 0d0 0d0) (42 . 50d0) (43 . 0d0) (44 . 0d0) (50 . 0d0) (71 . 0)
           (72 . 0))
    ;; not the *Active view: fixed values (tr2-probe, the *Active at 344,148
    ;; / 297); :VPORT-ASPECT, the 41 that makes 40 x 41 = 17.7567...
    (:vport (70 . 0) (10 0d0 0d0) (11 1d0 1d0) (12 10.4299065420561d0 4.5d0)
            (13 0d0 0d0) (14 0.5d0 0.5d0) (15 0.5d0 0.5d0) (16 0d0 0d0 1d0)
            (17 0d0 0d0 0d0) (40 . 9d0) (41 . :vport-aspect) (42 . 50d0) (43 . 0d0)
            (44 . 0d0) (50 . 0d0) (51 . 0d0) (71 . 0) (72 . 100) (73 . 1) (74 . 3)
            (75 . 0) (76 . 0) (77 . 0) (78 . 0) (65 . 1) (110 0d0 0d0 0d0)
            (111 1d0 0d0 0d0) (112 0d0 1d0 0d0) (79 . 0) (146 . 0d0))
    (:dimstyle (70 . 0) (3 . "") (4 . "") (6 . "") (7 . "")
               (40 . 1d0) (41 . 0.18d0) (42 . 0.0625d0) (43 . 0.38d0)
               (44 . 0.18d0) (45 . 0d0) (46 . 0d0) (47 . 0d0) (48 . 0d0)
               (140 . 0.18d0) (141 . 0.09d0) (142 . 0d0) (143 . 25.4d0)
               (144 . 1d0) (145 . 0d0) (146 . 1d0) (147 . 0.09d0)
               (71 . 0) (72 . 0) (73 . 1) (74 . 1) (75 . 0) (76 . 0) (77 . 0)
               (78 . 0) (170 . 0) (171 . 2) (172 . 0) (173 . 0) (174 . 0)
               (175 . 0) (176 . 0) (177 . 0) (178 . 0) (270 . 2) (271 . 4)
               (272 . 4) (273 . 2) (274 . 2) (275 . 0) (280 . 0) (281 . 0)
               (282 . 0) (283 . 1) (284 . 0) (285 . 0) (286 . 0) (287 . 3)
               (288 . 0))
    (:appid (70 . 0)))
  "The groups a new KIND record holds, in the products' order, each taken
from the data when it has one: the TBLSEARCH view of a record ENTMAKE made
of its name alone (BricsCAD V25.2 fr_FR == V27.1 en_US, Windows, tr-probe,
2026-12-14; sr-probe.lsp section F for LAYER). The data's other groups
follow. DIMSTYLE's TBLSEARCH also shows (5 . \"\") and (340), which are
not stored (a 5 group is the record's handle): %TBLSEARCH-VIEW-GROUPS.")

(defparameter +autocad-table-record-markers+
  '(("LAYER" . "AcDbLayerTableRecord") ("LTYPE" . "AcDbLinetypeTableRecord")
    ("STYLE" . "AcDbTextStyleTableRecord") ("VPORT" . "AcDbViewportTableRecord")
    ("DIMSTYLE" . "AcDbDimStyleTableRecord") ("UCS" . "AcDbUCSTableRecord")
    ("VIEW" . "AcDbViewTableRecord") ("APPID" . "AcDbRegAppTableRecord")
    ("BLOCK_RECORD" . "AcDbBlockTableRecord"))
  "TYPE -> the subclass marker AutoCAD requires of a record ENTMAKE makes.")

(defun %shape-style-p (pure)
  "Whether the record PURE is the STYLE without a name that loads a shape file (70 has 1)."
  (flet ((value (code) (cdr (assoc code pure :test #'group-code-equal-p))))
    (and (equalp "STYLE" (%data-type-string pure)) (equal "" (value 2)) (stringp (value 3))
         (logtest 1 (or (value 70) 0)))))

(defun %refused-record-name-p (name &key bar)
  "True when neither product's ENTMAKE takes NAME for a symbol-table record: it
is empty, has one of <>/\\\":;?*|,=`, a character of control or a space at either end. BAR permits |. AutoCAD 2022
takes a \"*\" in front, \"*A9\"; BricsCAD V25 / V27 do not -- but for a VPORT's
\"*Active\". Measured 2026-12-22 (probe-catalogue-gaps-3.lsp and -4.lsp) and 2026-12-29 (probe-valid-names.lsp and -2)."
  (or (string= name "")
      (char= #\Space (char name 0))
      (char= #\Space (char name (1- (length name))))
      (find-if (lambda (c) (or (< (char-code c) 32) (find c (if bar "<>/\\\":;?*,=`" "<>/\\\":;?*|,=`"))))
               name :start (if (char= #\* (char name 0)) 1 0))))

(defun %autocad-table-record-refusal (host pure)
  "Under the AutoCAD dialects: the ERRNO with which AutoCAD 2022 refuses the
symbol-table record PURE describes, or NIL when it makes it (or PURE is no
record, or the dialect not AutoCAD's). Measured 2026-12-21 (accoreconsole fr,
trm-probe / trm2-probe / tr-probe), where BricsCAD takes far more:
  - both subclass markers, AcDbSymbolTableRecord and the kind's, are
    required: 1206 without either;
  - its 2 and its 70 must follow them: 1052 otherwise (a name alone, a name
    before the markers, no name);
  - an empty name, one with a forbidden character or a space at either end:
    1032 (1052 for a \"|\"); \"*A9\" is taken (2026-12-22);
  - a name already in the table: 1095 -- but a VPORT may repeat one;
  - a LAYER whose 6 names no linetype: 1173;
  - a BLOCK_RECORD row is never made: 1047 (1052 without a name after the
    markers)."
  (let* ((type (%data-type-string pure))
         (marker (and type (cdr (assoc type +autocad-table-record-markers+ :test #'equalp)))))
    (when (and marker (eq (%current-product) :autocad))
      (flet ((marker-at (name)
               (position-if (lambda (p) (and (consp p) (eql 100 (%group-code-integer (car p)))
                                             (equalp name (cdr p))))
                            pure))
             (after (code start)
               (find-if (lambda (p) (and (consp p) (eql code (%group-code-integer (car p)))))
                        pure :start (1+ start))))
        (let ((generic (marker-at "AcDbSymbolTableRecord"))
              (own (marker-at marker)))
          (if (not (and generic own))
              1206
              (let* ((start (max generic own))
                     (name-pair (after 2 start))
                     (name (and name-pair (stringp (cdr name-pair)) (cdr name-pair)))
                     (kind (cdr (assoc type *entmake-table-record-kinds* :test #'equalp))))
                (cond
                  ((and (eq kind :style) name (string/= name "") (char= #\* (char name 0))) 1032)
                  ((and name (%refused-record-name-p name) (not (%shape-style-p pure)))
                   (if (and (string/= name "") (not (%refused-record-name-p (remove #\| name))))
                       1052
                       1032))
                  ((equalp type "BLOCK_RECORD") (if name 1047 1052))
                  ((not (and name (after 70 start))) 1052)
                  ((and (not (eq kind :vport)) (cador-find-table-record host kind name)) 1095)
                  ((and (eq kind :layer)
                        (let ((ltype (cdr (find-if (lambda (p) (and (consp p) (eql 6 (%group-code-integer (car p)))))
                                                   pure))))
                          (and (stringp ltype)
                               (not (cador-find-table-record host :ltype ltype)))))
                   1173)))))))))

(defun %autocad-refuses-table-record-p (host pure)
  "True -- the ENTMAKE refused, its ERRNO set as its reason -- when AutoCAD
would refuse the record PURE describes (%AUTOCAD-TABLE-RECORD-REFUSAL)."
  (let ((errno (%autocad-table-record-refusal host pure)))
    (when errno
      (setf clautolisp.autolisp-runtime:*entmake-failure-reason* errno)
      t)))

(defparameter +autocad-view-width+ 15.8893d0
  "The 41 (width) of a VIEW record AutoCAD 2022 ENTMAKE makes, whatever its
40: 9.0 x the *Active's 1.76548 aspect (trm-probe, trm2-probe, 2026-12-21).")

(defun %autocad-table-record-defaults (host kind)
  "KIND's defaults for a record AutoCAD 2022's ENTMAKE makes, where they are
not BricsCAD's (trm-probe, 2026-12-21): a STYLE's 40 0.0; a VPORT's 12 the
current VIEWCTR, 14 (1 1), 15 (0 0), 41 0.0, 74 1; a VIEW's 40 9.0, 10 the
current VIEWCTR, 41 +AUTOCAD-VIEW-WIDTH+."
  (let ((defaults (cdr (assoc kind *entmake-table-record-defaults*)))
        (center (let ((pair (ignore-errors (vport-sysvar-pair host 12 "VIEWCTR"))))
                  (if (and (consp pair) (consp (cdr pair)))
                      (list (coerce (first (cdr pair)) 'double-float)
                            (coerce (second (cdr pair)) 'double-float))
                      (list 0d0 0d0)))))
    (flet ((with (pairs)
             (mapcar (lambda (d) (or (assoc (car d) pairs) d)) defaults)))
      (case kind
        (:style (with '((40 . 0d0))))
        (:vport (with (list (cons 12 center) (list 14 1d0 1d0) (list 15 0d0 0d0)
                            (cons 41 0d0) (cons 74 1))))
        (:view (with (list (cons 40 9d0) (cons 10 center) (cons 41 +autocad-view-width+))))
        (t defaults)))))

(defparameter +vport-view-width+ 17.75675675565297d0
  "The width (40 x 41) of a VPORT record ENTMAKE makes: 9.0 x 1.97297...,
5.0 x 3.55135... (BricsCAD V25 / V27, tr2-probe, 2026-12-14).")

(defun %entmake-table-record-data (host kind data)
  "DATA ((0 . TYPE) (2 . NAME) GIVEN...) with the KIND record's defaults
(*ENTMAKE-TABLE-RECORD-DEFAULTS*) in their order, a given group in place
of its default, then the given groups that have no default."
  (let ((head (subseq data 0 2))
        (given (copy-list (nthcdr 2 data)))
        (out '()))
    (dolist (default (if (eq (%current-product) :autocad)
                         (%autocad-table-record-defaults host kind)
                         (cdr (assoc kind *entmake-table-record-defaults*))))
      (let ((p (find-if (lambda (g) (and (consp g)
                                          (group-code-equal-p (car g) (car default))))
                        given)))
        (cond (p (setf given (remove p given :test #'eq :count 1))
                 (push p out))
              ((eq (cdr default) :vport-aspect)
               (let ((height (cdr (find 40 out :key (lambda (g) (and (consp g) (car g)))))))
                 (push (cons 41 (if (and (realp height) (plusp height))
                                    (/ +vport-view-width+ height)
                                    1d0))
                       out)))
              (t (push (copy-tree default) out)))))
    (let ((data (append head (nreverse out) given))) (if (eq kind :layer) (%with-recorded-names host data) data))))

(defun %entmake-table-record (host pure kind)
  "Add the KIND record PURE describes to its symbol table, so TBLSEARCH,
TBLNEXT and TBLOBJNAME find it (entmake-symbol-table-records.issue).
Returns the new record, or NIL -- setting the ENTMAKE failure reason --
when it has no name (group 2) or the table already has a record of that
name. A table record is not an entity: ENTLAST does not move. The record
keeps the groups given, without the subclass markers, handle, owner and
102 groups, which the record's views rebuild."
  (let ((name (cdr (find-if (lambda (pair)
                              (and (consp pair) (group-code-equal-p (car pair) 2)))
                            pure))))
    (cond
      ((%shape-style-p pure)
       (let ((file (cdr (assoc 3 pure))))
         (pushnew file (cador-shape-files host) :test #'equalp)
         (let ((data (list* (cons 0 "STYLE") (cons 2 "")
                            (remove-if (lambda (pair) (member (car pair) '(0 2 5 100 102 330))) pure))))
           (cador-add-table-record
            host (make-symbol-table-record
                  :kind kind :name "" :data (%entmake-table-record-data host kind data))))))
      ((or (not (and (stringp name) (plusp (length name))))
           (and (eq (%current-product) :bricscad)
                (or (%refused-record-name-p name)
                    (and (char= #\* (char name 0)) (not (eq kind :vport))))))
       ;; BricsCAD: ERRNO 1, but 0 for an APPID without its 2 (2026-12-22)
       (setf clautolisp.autolisp-runtime:*entmake-failure-reason*
             (if (and (eq kind :appid) (null name) (eq (%current-product) :bricscad))
                 :missing-group
                 :table-record-no-name))
       nil)
      ;; AutoCAD keeps a VPORT of a name already there; one record per name
      ;; here: the first stays, as AutoCAD's TBLSEARCH finds it (trm2-probe)
      ((and (eq kind :vport) (eq (%current-product) :autocad)
            (cador-find-table-record host kind name)))
      ((cador-find-table-record host kind name)
       (setf clautolisp.autolisp-runtime:*entmake-failure-reason* :invalid-value)
       nil)
      ;; an APPID needs its flags: ((0 . "APPID") (2 . NAME)) is refused,
      ;; ERRNO untouched (BricsCAD V25 / V27, tr-probe, 2026-12-14)
      ((and (eq kind :appid)
            (not (find-if (lambda (pair) (and (consp pair) (group-code-equal-p (car pair) 70)))
                          pure)))
       (setf clautolisp.autolisp-runtime:*entmake-failure-reason* :missing-group)
       nil)
      (t
       (let ((data (cons (cons 0 (string-upcase (%data-type-string pure)))
                         (cons (cons 2 name)
                               (remove-if (lambda (pair)
                                            (or (not (consp pair))
                                                (member (car pair) '(-1 0 2 5 100 102 330)
                                                        :test #'group-code-equal-p)))
                                          pure)))))
         (cador-add-table-record
          host (make-symbol-table-record
                :kind kind :name name
                :data (%entmake-table-record-data host kind data))))))))

(defun %entmake-block-record-row-p (host pure)
  "True -- the ENTMAKE refused, its reason set -- when PURE is a bare
BLOCK_RECORD row: the products define a block by BLOCK ... ENDBLK only.
BricsCAD V25 / V27 refuse ((0 . \"BLOCK_RECORD\") (2 . NAME) ...), ERRNO 510
when it has a 70, untouched otherwise (tr-probe, 2026-12-14) or when it has
its subclass markers (2026-12-22)."
  (declare (ignore host))
  (when (equalp "BLOCK_RECORD" (%data-type-string pure))
    (setf clautolisp.autolisp-runtime:*entmake-failure-reason*
          (if (and (find-if (lambda (pair) (and (consp pair) (group-code-equal-p (car pair) 70)))
                            pure)
                   (not (%marked-p pure "AcDbBlockTableRecord")))
              :block-record-row
              :missing-group))
    t))

(defmethod host-entmake :around ((host cador) data)
  "An entity refused inside a block definition loses the definition: ENDBLK is
then nil, ERRNO 46, on AutoCAD 2022 and BricsCAD V27 (2026-12-22)."
  (declare (ignore data))
  (let ((open (cador-open-block-definition host)))
    (or (call-next-method)
        (progn
          (when (and open (%current-product)
                     (eq open (cador-open-block-definition host)))
            (setf (cador-open-block-definition host) nil))
          nil))))

(defmethod host-entmake ((host cador) data)
  ;; ENTMAKE returns the entget-style view (the (-1 . ename) head +
  ;; wrapped data) on success, nil on failure. The AutoLISP builtin
  ;; layer decides what the user ultimately sees (see BUILTIN-ENTMAKE).
  ;; BLOCK / ENDBLK are the block-definition pseudo-entities, not
  ;; database entities — see above.
  (let* ((pure (al-data->pure data 'entmake host))
         (type (%data-type-string pure)))
    (cond
      ((and type (string-equal type "BLOCK"))
       (%entmake-open-block host pure))
      ((and type (string-equal type "ENDBLK"))
       (%entmake-close-block host))
      ((%autocad-refuses-table-record-p host pure) nil)
      ((%entmake-block-record-row-p host pure) nil)
      ((%entmake-table-record-kind pure)
       (let ((record (%entmake-table-record host pure (%entmake-table-record-kind pure))))
         (and record (table-record-al-view+extras host record))))
      (t
       (multiple-value-bind (entity ename) (%host-add-entity host data 'entmake)
         (declare (ignore ename))
         (when entity (%note-new-group host entity))
         (and entity (entity->al-view host entity)))))))

(defun %note-given-groups (host entity data)
  "ENTITY is made from DATA, that may list groups in its {ACAD_REACTORS: BricsCAD keeps them there, although the entity is
in none of them, AutoCAD does not (probe-group-reactors.lsp)."
  (let ((groups
          (loop with inside = nil
                for pair in data
                until (%subclass-marker-p pair)
                if (%reactor-group-start-p pair)
                  do (setf inside (equalp "{ACAD_REACTORS" (al->pure-value (cdr pair))))
                else if (%reactor-group-end-p pair)
                  do (setf inside nil)
                else if (and inside (consp pair) (group-code-equal-p (car pair) 330))
                  append (let* ((handle (al->pure-value (cdr pair)))
                                (group (and (stringp handle)
                                            (safe-find-entity (cador-active-drawing host) handle))))
                           (when (and group (eq :group (entity-handle-kind group))) (list handle))))))
    (when groups
      (funcall '%report-entity-group (%data-type-string (entity-handle-data entity)) "the groups of another entity as reactors"
               "the new entity has no reactors" "it has them, without being in the groups")
      (when (%bricscad-p) (funcall '%put-reactors entity groups)))))

(defun %note-new-group (host entity)
  "The entities of ENTITY, when it is a group, have it among their reactors."
  (when (eq :group (entity-handle-kind entity))
    (funcall '%note-group-members host (entity-handle-id entity) '() (funcall '%members-of-group (entity-handle-data entity))))
  (when (eq :hatch (entity-handle-kind entity))
    (funcall '%report-entity-group "HATCH" "an associative hatch" "it is not among the reactors of its objects"
             "it is among them")
    (when (%bricscad-p) (funcall '%associate host entity))))

(defmethod host-entmakex :around ((host cador) data)
  "An entity refused inside a block definition loses the definition: ENDBLK is
then nil, ERRNO 46, on AutoCAD 2022 and BricsCAD V27 (2026-12-22)."
  (declare (ignore data))
  (let ((open (cador-open-block-definition host)))
    (or (call-next-method)
        (progn
          (when (and open (%current-product)
                     (eq open (cador-open-block-definition host)))
            (setf (cador-open-block-definition host) nil))
          nil))))

(defmethod host-entmakex ((host cador) data)
  ;; ENTMAKEX's distinguishing contract: return the new entity's ENAME
  ;; (feedable straight into entget/entmod/entdel), not the DXF list.
  ;; See issues/closed/entmakex-returns-list.issue.
  ;;
  ;; BLOCK / ENDBLK open and close a block definition exactly as ENTMAKE
  ;; does -- MEASURED (probe-results 20261003T124252Z AutoCAD,
  ;; 20261003T124144Z / 124441Z BricsCAD; probes/sources/probe-block-walk.lsp):
  ;;   BLOCK  -> the block's ENAME on both vendors (the one TBLOBJNAME
  ;;             returns once it is closed);
  ;;   members-> their enames, inside the definition;
  ;;   ENDBLK -> NIL on AutoCAD, the block's NAME on BricsCAD -- a
  ;;             divergence, followed per the dialect's product.
  ;; This used to refuse both (nil), so no block was ever defined and the
  ;; members landed in model space.
  (let* ((pure (al-data->pure data 'entmakex host))
         (type (%data-type-string pure)))
    (cond
      ((and type (string-equal type "BLOCK"))
       (and (%entmake-open-block host pure)
            (%open-block-ename host)))
      ((and type (string-equal type "ENDBLK"))
       (let ((name (%entmake-close-block host)))
         (and name (%bricscad-dialect-for-entmakex-p) name)))
      ((%autocad-refuses-table-record-p host pure) nil)
      ((%entmake-block-record-row-p host pure) nil)
      ((%entmake-table-record-kind pure)
       (let ((record (%entmake-table-record host pure (%entmake-table-record-kind pure))))
         (and record (table-record->ename host record))))
      (t
       (multiple-value-bind (entity ename) (%host-add-entity host data 'entmakex)
         (when entity (%note-new-group host entity))
         ename)))))

(defun %bricscad-dialect-for-entmakex-p ()
  (let ((dialect (ignore-errors
                  (clautolisp.autolisp-runtime:current-evaluation-dialect))))
    (and dialect
         (eq :bricscad (clautolisp.autolisp-reader:autolisp-dialect-product dialect)))))

;;; --- Divergence D3: ENTMOD on a non-graphical object -----------
;;;
;;; ENTMOD on a non-graphical object (XRECORD, DICTIONARY — an AcDbObject,
;;; not an AcDbEntity) is a NO-OP on real AutoCAD, which DOCUMENTS the
;;; restriction ("Dictionary entry contents cannot be modified through
;;; entmod"); BricsCAD documents and applies the opposite. The
;;; autolisp-spec resolves this divergence in AutoCAD's favour (no-op is
;;; normative; BricsCAD's application is not condoned), so it is gated
;;; exactly like D1 via %RESOLVED-DIVERGENCE-ACTION: normative dialects
;;; (autocad, clautolisp) no-op; deviant/lenient (bricscad, lax) apply;
;;; strict signals.

(defun %entmod-object-groups (entity pure)
  "The groups of the object ENTITY, no entity, once ENTMOD gave it PURE, but for its XData. What is before its first
marker stays, its owner too. The data of an XRECORD come behind those it has on AutoCAD and in place of them on
BricsCAD (probe-entmod-objects.lsp)."
  (flet ((code-p (code) (lambda (pair) (and (consp pair) (group-code-equal-p (car pair) code)))))
    (let* ((old (remove-if (code-p -3) (entity-handle-data entity)))
           (new (remove-if (code-p -3) pure))
           (body (member-if (code-p 100) old)) (given (member-if (code-p 100) new)))
      (flet ((after-the-head (groups) (append (ldiff old body) groups)))
        (cond
          ((null body) (or new old))
          ((not (equalp "XRECORD" (%data-type-string old)))
           (if given
               (after-the-head
                ;; the entries of a dictionary that owns them are 360, on AutoCAD
                (if (and (equalp "DICTIONARY" (%data-type-string old)) (eq :autocad (%current-product)))
                    (let ((code (if (eql 1 (cdr (find-if (code-p 280) given))) 360 350)))
                      (loop for pair in given
                            collect (if (and (consp pair) (member (car pair) '(350 360))) (cons code (cdr pair)) pair)))
                    given))
               ;; without a marker: the groups that are there once
               (after-the-head (loop for pair in body
                                     for changed = (and (consp pair) (not (eql 100 (car pair)))
                                                        (= 1 (count-if (code-p (car pair)) body))
                                                        (find-if (code-p (car pair)) new :from-end t))
                                     collect (or changed pair)))))
          (t
           ;; 280, the flag of the cloning, is before the data
           (labels ((flag (groups) (and (funcall (code-p 280) (second groups)) (second groups)))
                    (data (groups) (if (flag groups) (cddr groups) (rest groups))))
             (let ((appends (eq :normative (%resolved-divergence-action
                                            (clautolisp.autolisp-runtime:current-evaluation-dialect-name)))))
               (when (data body)
                 (clautolisp.autolisp-runtime:report-dialect-warning
                  "entmod-nongraphical"
                  (list (if appends "adds them" "puts them in place of those"))
                  :operator "ENTMOD"))
               (let ((flag (or (flag given) (and appends (flag body)) (cons 280 1))))
                 (after-the-head
                  (append (list (first body))
                          ;; BricsCAD has no 0 there
                          (unless (and (eql 0 (cdr flag)) (eq :bricscad (%current-product))) (list flag))
                          (and appends (data body))
                          (data given))))))))))))


(defun %xdata-pair-valid-p (host code value)
  "Whether one xdata pair names something that exists, as the vendors
check on ENTMOD: a 1005 handle must name an object, a 1003 layer name a
layer. Other codes are not checked."
  (let ((string (if (typep value 'clautolisp.autolisp-runtime:autolisp-string)
                    (clautolisp.autolisp-runtime:autolisp-string-value value)
                    value)))
    (cond ((group-code-equal-p code 1005)
           (and (stringp string)
                (safe-find-entity (cador-active-drawing host) string)
                t))
          ((group-code-equal-p code 1003)
           (and (stringp string)
                (cador-find-table-record host :layer string)
                t))
          (t t))))

(defun %vet-entmod-xdata (host pure)
  "Apply the vendors' ENTMOD xdata checks to PURE. Measured
(probes/sources/probe-xdata.lsp, 2026-10-03): AutoCAD REJECTS the whole
ENTMOD -- returns nil, nothing changes -- when a 1005 handle names no
object or a 1003 names no layer. BricsCAD accepts the dangling handle,
and for the missing layer returns the list but silently drops that
application's xdata. Returns PURE (possibly with groups dropped), or
:REJECT."
  (let ((cell (find-if #'xdata-cell-p pure)))
    (if (null cell)
        pure
        (let* ((bricscad (eq :deviant
                             (%resolved-divergence-action
                              (clautolisp.autolisp-runtime:current-evaluation-dialect-name))))
               (kept '()))
          (dolist (group (cdr cell))
            (let ((bad-handle nil) (bad-layer nil))
              (when (consp group)
                (dolist (pair (cdr group))
                  (when (and (consp pair)
                             (not (%xdata-pair-valid-p host (car pair) (cdr pair))))
                    (if (group-code-equal-p (car pair) 1005)
                        (setf bad-handle t)
                        (setf bad-layer t)))))
              (cond ((and (not bricscad) (or bad-handle bad-layer))
                     (return-from %vet-entmod-xdata :reject))
                    ((and bricscad bad-layer))   ; dropped silently
                    (t (push group kept)))))
          (substitute (cons (car cell) (nreverse kept)) cell pure)))))

(defun %xrecord-marker-position (data)
  (position-if (lambda (pair)
                 (and (consp pair) (group-code-equal-p (car pair) 100)
                      (stringp (cdr pair))
                      (string-equal (cdr pair) "AcDbXrecord")))
               data))

(defun %bricscad-xrecord-drop-explicit-280 (supplied normalised)
  "BricsCAD V25 / V26 (MEASURED 2026-10-08, probe-entget-pointers.lsp, jobs
17026569912 / 17026569913): an XRECORD entmade with an explicit (280 . 0) right
after (100 . \"AcDbXrecord\") reads back with NO 280 at all -- the pair
is consumed as the cloning flag and not listed -- while one entmade without
it reads back with (280 . 1). AutoCAD lists the supplied value. Returns
NORMALISED without that 280 when SUPPLIED (the pure create data) had it. An explicit
(280 . 1) is listed (V25.2, V27.1, 2026-12-24, probe-entmake-objects.lsp)."
  (let ((type (%data-type-string supplied))
        (marker (%xrecord-marker-position supplied)))
    (if (and type (string-equal type "XRECORD") marker
             (let ((next (nth (1+ marker) supplied)))
               (and (consp next) (group-code-equal-p (car next) 280) (eql 0 (cdr next)))))
        (let ((at (%xrecord-marker-position normalised)))
          (if at
              (append (subseq normalised 0 (1+ at))
                      (nthcdr (+ 2 at) normalised))
              normalised))
        normalised)))

(defparameter *record-structural-group-codes*
  '(-2 -1 0 2 5 100 102 330 360)
  "Groups ENTMOD does not take from the data list of a table record: the
record's identity, type, name, ownership and subclass markers.")

(defun %entmod-table-record (host record pure)
  "Apply the groups of PURE (ENTMOD's data, as pure values) to table RECORD:
every group but the structural ones (*RECORD-STRUCTURAL-GROUP-CODES*) and
the pointers (330-369, 390-399), but for the material of a layer, replaces or
adds the record's own. Returns RECORD."
  ;; the colour of a layer with a true one is the nearest index (BricsCAD V26: probe-layer-states-2.lsp)
  (let ((true (and (eq :layer (symbol-table-record-kind record)) (%bricscad-p) (%last-group 420 pure))))
    (when (integerp true)
      (let ((index (clautolisp.autolisp-runtime:aci-nearest-index
                    (ldb (byte 8 16) true) (ldb (byte 8 8) true) (ldb (byte 8 0) true)))
            (given (%last-group 62 pure)))
        (setf pure (append pure (list (cons 62 (if (and (integerp given) (minusp given)) (- index) index))))))))
  ;; the dashes of a linetype, each with its groups, are taken as a whole
  (when (eq :ltype (symbol-table-record-kind record))
    (flet ((dashes (groups) (member-if (lambda (p) (and (consp p) (eql 49 (%group-code-integer (car p))))) groups)))
      (let ((given (remove-if-not (lambda (p) (and (consp p) (integerp (%group-code-integer (car p))) (< (%group-code-integer (car p)) 1000)))
                                  (dashes pure))))
        (when (and given (dashes (symbol-table-record-data record)))
          (setf pure (ldiff pure (dashes pure)))
          (setf (symbol-table-record-data record)
                (append (ldiff (symbol-table-record-data record) (dashes (symbol-table-record-data record)))
                        (mapcar (lambda (p) (cons (%group-code-integer (car p)) (cdr p))) given)))))))
  (dolist (pair (if (eq :layer (symbol-table-record-kind record)) (%with-recorded-names host pure) pure) record)
    (when (consp pair)
      (let ((code (%group-code-integer (car pair))))
        (when (and (integerp code)
                   (not (member code *record-structural-group-codes*))
                   ;; the material of a layer changes (BricsCAD V26: probe-more-commands-26.lsp)
                   (or (not (<= 330 code 369))
                       (and (= code 347) (eq :layer (symbol-table-record-kind record))
                            (stringp (cdr pair)) (safe-find-entity (cador-active-drawing host) (cdr pair))))
                   (not (<= 390 code 399))
                   (< code 1000))
          (let* ((data (symbol-table-record-data record))
                 (cell (find-if (lambda (p) (and (consp p)
                                                 (eql code (%group-code-integer (car p)))))
                                data)))
            (if cell
                (setf (cdr cell) (cdr pair))
                (setf (symbol-table-record-data record)
                      (append data (list (cons code (cdr pair))))))))))))

;;; --- ENTMOD of some of an entity's groups ---------------------------------
;;;
;;; Measured 2026-12-23 on AutoCAD 2022, BricsCAD V25.2 and V27.1
;;; (probe-catalogue-gaps-7.lsp, -8.lsp and -9.lsp):
;;;   - a group the list lacks keeps its value, in a list ENTGET gave as in one of
;;;     two groups; the last of two equal codes counts; an unknown layer is made;
;;;   - AutoCAD takes the entity's own groups without a subclass marker, BricsCAD
;;;     only those after it: without one, only the groups of AcDbEntity count;
;;;   - AutoCAD changes nothing of an LWPOLYLINE without the marker AcDbPolyline
;;;     (ENTMOD still returns the list; a 70 then adds two vertices at (0 0) each
;;;     time, which is not reproduced), and refuses one without AcDbEntity, 1170;
;;;   - refused, changing nothing: another type (ERRNO 24), an unknown linetype
;;;     (26), a layer name that is not valid (25, -1 on BricsCAD), and, on AutoCAD, a
;;;     40 for a LINE (30).
;;; Not reproduced: after the marker, BricsCAD takes the groups the list lacks as
;;; their defaults (a LINE's 11 becomes (0 0 0)); here they keep their values.

(defparameter +entity-common-groups+ '(6 8 48 60 62 67 284 347 370 390 410 420 430 440)
  "The groups of the AcDbEntity section, which every entity takes.")

(defun %last-group (code pure)
  (cdr (find-if (lambda (pair) (and (consp pair) (group-code-equal-p (car pair) code)))
                pure :from-end t)))

(defun %has-group-p (code pure)
  (find-if (lambda (pair) (and (consp pair) (group-code-equal-p (car pair) code))) pure))

(defun %last-common-groups (groups)
  "GROUPS of an entity with each common group once: where it is first, with the value given last.
A multileader has groups of its own with such codes."
  (if (equalp "MULTILEADER" (%data-type-string groups))
      groups
      (let ((seen '()))
        (loop for pair in groups
              for code = (and (consp pair) (car pair))
              if (not (member code +entity-common-groups+)) collect pair
              else unless (member code seen)
                     collect (progn (push code seen) (cons code (%last-group code groups)))))))

(defun %class-marked-p (pure)
  "Whether PURE has a subclass marker other than AcDbEntity's."
  (find-if (lambda (pair)
             (and (consp pair) (group-code-equal-p (car pair) 100)
                  (not (equalp (cdr pair) "AcDbEntity"))))
           pure))

(defun %entmod-refusal (host entity pure)
  "The ERRNO with which ENTMOD refuses PURE for ENTITY, or NIL (see above)."
  (let ((bricscad (eq (%current-product) :bricscad))
        (old-type (and entity (%data-type-string (entity-handle-data entity))))
        (type (%data-type-string pure))
        (layer (%last-group 8 pure))
        (linetype (%last-group 6 pure)))
    (cond
      ;; nothing of a viewport, not even its extended data (probe-entmod-viewport.lsp); BricsCAD's ERRNO stays 0
      ((equalp old-type "VIEWPORT") 54)
      ((and (stringp layer)
            (or (%refused-record-name-p layer :bar t) (and (char= #\* (char layer 0)) (not bricscad))))
       (if bricscad -1 25))
      ((null old-type) nil)
      ((and type (not (string-equal type old-type))) 24)
      ((and (stringp linetype) (clautolisp.drawing:graphical-entity-p entity)
            (not (member linetype '("ByLayer" "ByBlock" "Continuous") :test #'string-equal))
            (not (cador-find-table-record host :ltype linetype)))
       26)
      ((and (string-equal old-type "LINE") (%has-group-p 40 pure))
       (clautolisp.autolisp-runtime:report-vendor-divergence
        "entity-group" "ENTMOD" "a group 40 for a LINE" "nil, nothing changed" "accepted")
       (and (eq (%current-product) :autocad) 30))
      ((and (string-equal old-type "LWPOLYLINE")
            (%marked-p pure "AcDbPolyline") (not (%marked-p pure "AcDbEntity")))
       (clautolisp.autolisp-runtime:report-vendor-divergence
        "entity-group" "ENTMOD" "for an LWPOLYLINE the marker AcDbPolyline without AcDbEntity"
        "nil, nothing changed" "accepted")
       (and (eq (%current-product) :autocad) 1170)))))

(defun %with-vertex-count (data)
  "DATA with, for an LWPOLYLINE, the 90 its vertices make and a 70: BricsCAD counts
them itself, whatever the 90 given (probe-catalogue-gaps-9.lsp)."
  (if (not (equalp (%data-type-string data) "LWPOLYLINE"))
      data
      (let ((count (cons 90 (count-if (lambda (pair) (group-code-equal-p (car pair) 10)) data)))
            (at (position-if (lambda (pair)
                               (and (group-code-equal-p (car pair) 100)
                                    (equalp (cdr pair) "AcDbPolyline")))
                             data)))
        (cond
          ((%has-group-p 90 data)
           (setf data (substitute-if count (lambda (pair) (group-code-equal-p (car pair) 90))
                                     data)))
          (at (setf data (append (subseq data 0 (1+ at)) (list count) (subseq data (1+ at))))))
        (if (%has-group-p 70 data)
            data
            (let ((at (position-if (lambda (pair) (group-code-equal-p (car pair) 90)) data)))
              (if at
                  (append (subseq data 0 (1+ at)) (list (cons 70 0)) (subseq data (1+ at)))
                  data))))))

(defun %entmod-merged-groups (entity pure)
  "All the ordinary groups of ENTITY once ENTMOD gave it PURE, followed by PURE's
XData cell if any (see above)."
  (let* ((product (%current-product))
         (old (remove-if (lambda (pair)
                           (and (consp pair)
                                (member (car pair) '(-1 5 -3) :test #'group-code-equal-p)))
                         (entity-handle-data entity)))
         (xdata (remove-if-not (lambda (pair)
                                 (and (consp pair) (group-code-equal-p (car pair) -3)))
                               pure))
         (new (remove-if (lambda (pair)
                           (and (consp pair)
                                (member (car pair) '(-1 5 -3) :test #'group-code-equal-p)))
                         pure))
         (marked (%class-marked-p new)))
    ;; an index takes the true colour away (probe-express-drawing-3.lsp)
    (when (and (%has-group-p 62 new) (not (%has-group-p 420 new)))
      (setf old (remove-if (lambda (pair) (and (consp pair) (member (car pair) '(420 430)))) old)))
    (when (and (not marked) (clautolisp.drawing:graphical-entity-p entity))
      (cond ((equalp (%data-type-string old) "LWPOLYLINE")
             (when (find-if (lambda (pair)
                              (and (consp pair)
                                   (not (member (car pair) '(0 100 330)
                                                :test #'group-code-equal-p))))
                            new)
               (clautolisp.autolisp-runtime:report-vendor-divergence
                "entity-group" "ENTMOD" "for an LWPOLYLINE groups without the marker AcDbPolyline"
                "nothing changed" "the common groups changed")))
            ((find-if (lambda (pair)
                        (and (consp pair)
                             (not (member (car pair) '(0 100 102 330)
                                          :test #'group-code-equal-p))
                             (not (member (car pair) +entity-common-groups+
                                          :test #'group-code-equal-p))))
                      new)
             (clautolisp.autolisp-runtime:report-vendor-divergence
              "entity-group" "ENTMOD" "groups of the entity's class without its subclass marker"
              "the groups changed" "the groups ignored"))))
    (labels ((common-p (pair)
               (member (car pair) +entity-common-groups+ :test #'group-code-equal-p))
             (ignored-p (pair) (member (car pair) '(100 330) :test #'group-code-equal-p))
             (occurrences (code groups)
               (count-if (lambda (pair)
                           (and (consp pair) (group-code-equal-p (car pair) code)))
                         groups))
             (repeated-p (groups)
               (find-if (lambda (pair)
                          (or (group-code-equal-p (car pair) 102)
                              (and (not (ignored-p pair)) (not (common-p pair))
                                   (< 1 (occurrences (car pair) groups)))))
                        groups))
             (after-the-layer (groups added)
               (let ((at (position-if (lambda (pair) (group-code-equal-p (car pair) 8)) groups)))
                 (if at
                     (append (subseq groups 0 (1+ at)) added (subseq groups (1+ at)))
                     (append groups added))))
             (substituted (wanted-p)
               ;; OLD with the values of the groups of NEW that WANTED-P takes
               (let* ((given (remove-if-not wanted-p new))
                      (kept (mapcar (lambda (pair)
                                      (if (%has-group-p (car pair) given)
                                          (cons (car pair) (%last-group (car pair) given))
                                          pair))
                                    old))
                      (added (remove-duplicates
                              (remove-if (lambda (pair) (%has-group-p (car pair) old)) given)
                              :key #'car :test #'group-code-equal-p)))
                 (append (after-the-layer kept (remove-if-not #'common-p added))
                         (remove-if #'common-p added)))))
      (append
       ;; A colour BYLAYER is no 62.
       (remove-if
        (lambda (pair)
          (and (clautolisp.drawing:graphical-entity-p entity)
               ;; the 48 of a surface that was swept is another one
               (not (and (eql 48 (car pair)) (member (entity-handle-kind entity) '(:extrudedsurface :sweptsurface))))
               (funcall '%default-common-group-p pair)))
        (cond
         ((not (clautolisp.drawing:graphical-entity-p entity)) (%entmod-object-groups entity pure))
         ((and (eq product :autocad) (not marked)
               (equalp (%data-type-string old) "LWPOLYLINE"))
          old)
         ;; Repeated groups are one block, taken from NEW when it has the class
         ;; marker; the common groups it lacks stay.
         ((and marked (or (repeated-p old) (repeated-p new)))
          (let ((missing (remove-if-not (lambda (pair)
                                          (and (common-p pair)
                                               (not (%has-group-p (car pair) new))))
                                        old)))
            (%with-vertex-count
             (after-the-layer
              (%last-common-groups (if (%has-group-p 0 new)
                                       new
                                       (cons (cons 0 (%data-type-string old)) new)))
              missing))))
         ((and (eq product :bricscad) (not marked))
          (substituted #'common-p))
         (t
          (substituted (lambda (pair)
                         (and (not (ignored-p pair))
                              (>= 1 (occurrences (car pair) old))
                              (or (common-p pair)
                                  (group-code-equal-p (car pair) 0)
                                  (= 1 (occurrences (car pair) new))
                                  (not (repeated-p new)))))))))
       xdata))))

(defun %extension-dictionary-run (data)
  "The three groups of the extension dictionary in DATA, or NIL."
  (let ((from (member '(102 . "{ACAD_XDICTIONARY") data :test #'equal)))
    (and from (subseq from 0 (min 3 (length from))))))

(defmethod host-entmod ((host cador) data)
  (%vet-pointer-groups data 'entmod)
  (let* ((handle (extract-modified-handle data 'entmod host))
         (pure (%vet-entmod-xdata host (al-data->pure data 'entmod host)))
         (drawing (cador-active-drawing host)))
    (when (eq pure :reject)
      (return-from host-entmod nil))
    (let ((refusal (%entmod-refusal host (safe-find-entity drawing handle) pure)))
      (when refusal
        (setf clautolisp.autolisp-runtime:*entmake-failure-reason* refusal)
        (return-from host-entmod nil)))
    ;; AutoCAD 2022: a colour out of range is refused, ERRNO 27, and so is an
    ;; erased entity, 1080 (2026-12-22).
    (let ((color (%last-group 62 pure)))
      (when (and (integerp color) (not (<= 0 color 256)) (not (equal "XRECORD" (%last-group 0 pure)))
                   (not (%find-table-record-by-id host handle)))
        (clautolisp.autolisp-runtime:report-vendor-divergence
         "entity-group" "ENTMOD" "a colour outside 0 to 256" "nil, nothing changed" "accepted")))
    (when (eq (%current-product) :autocad)
      (let ((color (cdr (find-if (lambda (pair)
                                   (and (consp pair) (group-code-equal-p (car pair) 62)))
                                 pure :from-end t))))
        ;; a layer that is off has a negative one
        (when (and (integerp color) (not (<= 0 color 256)) (not (equal "XRECORD" (%last-group 0 pure)))
                   (not (%find-table-record-by-id host handle)))
          (setf clautolisp.autolisp-runtime:*entmake-failure-reason* 27)
          (return-from host-entmod nil)))
      (when (and (not (safe-find-entity drawing handle))
                 (safe-find-entity drawing handle :include-deleted t))
        (setf clautolisp.autolisp-runtime:*entmake-failure-reason* 1080)
        (return-from host-entmod nil)))
    ;; what HIDEOBJECTS hid stays hidden, though its list does not say it on AutoCAD
    (let ((entity (safe-find-entity drawing handle)))
      (when (and entity (eq (%current-product) :autocad) (%hidden-by-command-p host entity) (not (%last-group 60 pure)))
        (setf pure (append pure (list (cons 60 1))))))
    ;; A justified TEXT's 10 follows its 11 and its string, as on ENTMAKE.
    (setf pure (%normalise-text-alignment pure))
    (unless (%find-table-record-by-id host handle) (setf pure (funcall '%colors-in-order pure)))
    ;; A symbol-table record (an ename from TBLOBJNAME): its own groups
    ;; change, as AutoCAD 2022 does -- (entmod (subst '(70 . 4) ...)) locks
    ;; the layer (layer-record-entmod-and-layer-lock). It returned nil.
    (let ((record (%find-table-record-by-id host handle)))
      ;; a name that no layer can have (probe-valid-names-2.lsp)
      (when (and record (eq :layer (symbol-table-record-kind record)))
        (let ((name (%last-group 2 pure)))
          (when (and (stringp name) (not (string-equal name (symbol-table-record-name record))) 
                     (or (%refused-record-name-p name) (and (char= #\* (char name 0)) (%bricscad-p))))
            (return-from host-entmod nil))))
      (when record
        (return-from host-entmod
          (and (case (symbol-table-record-kind record)
                 (:layer (funcall '%call-noting-layers host (lambda () (%entmod-table-record host record pure))))
                 ;; its dimensions follow (BricsCAD V26: probe-more-commands-19.lsp)
                 (:dimstyle (prog1 (%entmod-table-record host record pure)
                              (funcall '%redraw-dimensions host (symbol-table-record-name record))))
                 (t (%entmod-table-record host record pure)))
               (%table-record-entget-view host record (handle->ename host handle))))))
    (let ((old (safe-find-entity drawing handle)))
      (when old
        (setf pure
              (if (eq :hatch (entity-handle-kind old))
                  (or (%entmodded-hatch host old pure) (return-from host-entmod nil))
                  (%entmod-merged-groups old (%normalise-mtext-direction
                                              host (%with-groups-once (or (%last-class-groups-once pure) (return-from host-entmod nil)))
                                              old))))
        (when (equalp "MULTILEADER" (%data-type-string pure))
          (setf pure (funcall '%with-landing-at-text pure)))
        (when (equalp "ACAD_TABLE" (%data-type-string pure))
          (setf pure (funcall '%entmodded-table host pure)))
        ;; the flags of a SPLINE are what its points are
        (when (equalp "SPLINE" (%data-type-string pure))
          (setf pure (or (funcall '%as-made-spline pure) pure)))
        (when (equalp "DIMENSION" (%data-type-string pure))
          (setf pure (or (%entmodded-dimension host old pure) (return-from host-entmod nil))))
        ;; a thickness of 0 is not written (probe-odd-group-values.lsp, 2026-12-29)
        (when (member (%data-type-string pure)
                      (if (%bricscad-p)
                          '("LINE" "POINT" "CIRCLE" "ARC" "TEXT" "ATTDEF" "ATTRIB" "SOLID" "TRACE")
                          '("LINE" "POINT" "CIRCLE" "ARC" "TEXT" "ATTDEF" "ATTRIB"))
                      :test #'equalp)
          (setf pure (remove-if (lambda (pair) (and (consp pair) (eql 39 (car pair)) (eql 0d0 (cdr pair)))) pure)))
        (unless (%object-data-p pure)
          (%ensure-entity-layer host pure)
          (setf pure (%with-recorded-names host pure)))))
    (let* ((old (safe-find-entity drawing handle)) (text (and old (%com-string (%entity-group-value old 1))))
           (reactors (and old (funcall '%reactors-of old)))
           (groupp (and old (eq :group (entity-handle-kind old))))
           (members (and groupp (funcall '%members-of-group (entity-handle-data old))))
           (dictionary (and old (%extension-dictionary-run (entity-handle-data old))))
           (entity (handler-case (clautolisp.drawing:modify-entity drawing handle pure)
                     (clautolisp.drawing:drawing-error () nil))))
      (when entity
        ;; its reactors and its extension dictionary stay, whatever the list says of them
        (when (and dictionary (not (%extension-dictionary-run (entity-handle-data entity))))
          (let ((data (entity-handle-data entity)))
            (setf (entity-handle-data entity) (list* (first data) (append dictionary (rest data))))))
        (when reactors (funcall '%put-reactors entity reactors))
        (unless (equal text (%com-string (%entity-group-value entity 1))) (funcall '%take-text-fields host entity :entmod))
        (when groupp
          (funcall '%note-group-members host (entity-handle-id entity) members
                   (funcall '%members-of-group (entity-handle-data entity))))
        (%follow-layer host entity)
        ;; BricsCAD says that the extended data changed on every ENTMOD, AutoCAD
        ;; when the list has some.
        (%signal-entity-changed entity :modified
                                (or (eq :bricscad (%current-product))
                                    (and (assoc -3 (remove-if-not #'consp pure)) t)))
        (entity->al-view host entity)))))

(defmethod clautolisp.autolisp-host:host-entity-erased-p ((host cador) ename)
  (let ((entity (safe-find-entity (cador-active-drawing host)
                                  (ename->handle ename 'entget host)
                                  :include-deleted t)))
    (and entity (entity-handle-deleted-p entity) t)))

(defun %entdel-of-object-p (host entity)
  "Prepare ENTDEL of the object ENTITY, that is no graphical one; NIL when it is refused. An object in a dictionary
loses its entry, which does not come back with it. AutoCAD erases a dictionary with all it holds, BricsCAD does not
erase any (probe-dictionary-functions-2.lsp)."
  (let* ((drawing (cador-active-drawing host)) (handle (entity-handle-id entity)))
    (cond ((entity-handle-deleted-p entity) t)
          ((equalp handle (clautolisp.drawing:drawing-root-dictionary-handle drawing)) nil)
          (t
           (let ((dictionaryp (clautolisp.drawing:dictionary-entity-p entity)))
             (when dictionaryp
               (funcall '%report-dictionary "ENTDEL" "a dictionary" "the dictionary erased with all it holds"
                        "nil, nothing erased"))
             (unless (and dictionaryp (%bricscad-p))
               (when dictionaryp
                 (loop for (nil . member) in (clautolisp.drawing:dictionary-object-entries drawing handle)
                       for object = (safe-find-entity drawing member)
                       when object
                         do (%entdel-of-object-p host object)
                            (setf (clautolisp.drawing:entity-deleted-status drawing member) t)))
               (multiple-value-bind (owner key) (funcall '%owning-dictionary host handle)
                 (when owner (clautolisp.drawing:dictionary-remove-entry drawing owner key)))
               (funcall '%forget-extension-dictionary host handle)
               t))))))

(defmethod host-entdel ((host cador) ename)
  (let* ((handle (ename->handle ename 'entdel host))
         (drawing (cador-active-drawing host))
         (entity (safe-find-entity drawing handle :include-deleted t)))
    ;; nil for the viewport of a sheet on both products
    (when (and entity (not (funcall '%sheet-viewport-p entity))
               (or (clautolisp.drawing:graphical-entity-p entity) (%entdel-of-object-p host entity)))
      ;; AutoLISP's entdel is a toggle: a second call undeletes.
      (let ((now (setf (clautolisp.drawing:entity-deleted-status drawing handle)
                       (not (clautolisp.drawing:entity-deleted-status
                             drawing handle)))))
        (when now (funcall '%hatch-after-entdel host entity))
        (funcall '%leaders-of-note host entity now t)
        (%signal-entity-changed entity (if now :erased :unerased)))
      ename)))

(defmethod host-entupd ((host cador) ename)
  (let* ((handle (ename->handle ename 'entupd host)))
    (and (safe-find-entity (cador-active-drawing host) handle)
         ename)))

(defmethod host-entlast ((host cador))
  ;; Most recently created main-space MAIN entity that is not deleted:
  ;; block-definition contents are never entlast, and neither are
  ;; subentities (ATTRIB / VERTEX / SEQEND) — the vendor contract, so
  ;; (entlast) after an attribute-bearing insert names the INSERT. Nor is
  ;; a non-graphical object: after an XRECORD or a DICTIONARY is made (and
  ;; dictadded) both CADs still name the last LINE (entget-pointers section
  ;; 14, AutoCAD 2022 job 17450023027, BricsCAD V25 17450023028).
  ;; creation-order is newest-first.
  (let ((drawing (cador-active-drawing host)))
    (loop for handle in (clautolisp.drawing:drawing-creation-order drawing)
          for entity = (clautolisp.drawing:find-entity drawing handle)
          when (and entity
                    (clautolisp.drawing:graphical-entity-p entity)
                    (main-space-entity-p entity)
                    (not (member (entity-handle-kind entity)
                                 '(:attrib :vertex :seqend))))
            return (handle->ename host handle)
          finally (return nil))))

(defun %entity-container-key (entity)
  "The container an ENTITY-HANDLE lives in, for the entnext walk:
:MAIN for model / paper space, the upcased block name for
block-definition contents."
  (if (main-space-entity-p entity)
      :main
      (string-upcase (entity-handle-block entity))))

(defun %find-table-record-by-id (host id)
  "The SYMBOL-TABLE-RECORD (any kind) whose handle is ID (an ename value
from tblobjname or handent), or NIL."
  (and (stringp id)
       (clautolisp.drawing:find-table-record-by-handle
        (cador-active-drawing host) id)))

(defun %find-block-record-by-id (host id)
  "The :block-record SYMBOL-TABLE-RECORD whose id matches ID (an ename
value from tblobjname), or NIL."
  (let ((record (%find-table-record-by-id host id)))
    (and record
         (eq (symbol-table-record-kind record) :block-record)
         record)))

(defmethod host-entnext ((host cador) ename)
  ;; (entnext)       -> first non-deleted main-space entity, or nil.
  ;; (entnext ENAME) -> next non-deleted entity in the SAME container
  ;;                    (main space, or the same block definition).
  ;; (entnext TBL)   -> TBL a block table-record ename (tblobjname
  ;;                    "BLOCK" name): the block's first entity — the
  ;;                    canonical ATTDEF walk. SPEC-UNCERTAIN: whether
  ;;                    the vendor walk ends on an ENDBLK entity; the
  ;;                    cador stores none and returns nil after the last
  ;;                    owned entity (deferred-spec-research.issue).
  (let* ((drawing (cador-active-drawing host))
         (order (reverse (clautolisp.drawing:drawing-creation-order drawing))))
    (flet ((first-live-in (handles container &optional before)
             ;; BEFORE is the entity they come after. The vertices of an erased POLYLINE and the attributes of an erased
             ;; INSERT are passed (probe-trim-extend-5.lsp, on the three products)
             (loop with erased = (and before (entity-handle-deleted-p before)
                                      (not (member (entity-handle-kind before) '(:attrib :vertex :seqend))))
                   for handle in handles
                   for any = (clautolisp.drawing:find-entity drawing handle :include-deleted t)
                   for part = (and any (member (entity-handle-kind any) '(:attrib :vertex :seqend)))
                   for entity = (and any (not (entity-handle-deleted-p any)) (not (and part erased)) any)
                   when (and any (not part)) do (setf erased (entity-handle-deleted-p any))
                   when (and entity
                             ;; no dictionary, xrecord or other object: the
                             ;; vendors walk the drawable entities only
                             (clautolisp.drawing:graphical-entity-p entity)
                             (equal container (%entity-container-key entity)))
                     return (handle->ename host handle)
                   finally (return nil))))
      (if (null ename)
          (first-live-in order :main)
          (let* ((needle (ename->handle ename 'entnext host))
                 ;; A table-record ename's value is not an entity
                 ;; handle (hex string) — don't feed it to the entity
                 ;; lookup, fall through to the block-record branch.
                 (entity (and (or (stringp needle) (integerp needle))
                              (safe-find-entity drawing needle
                                                :include-deleted t))))
            (if entity
                (first-live-in (rest (member needle order :test #'string=))
                               (%entity-container-key entity) entity)
                (let ((record (or (%find-block-record-by-id host needle)
                                  ;; the BLOCK entity tblobjname gives
                                  (%find-block-record-by-entity-handle host needle))))
                  (and record
                       (first-live-in
                        order
                        (string-upcase (symbol-table-record-name record)))))))))))

(defmethod host-handent ((host cador) handle-string)
  (let ((value
         (etypecase handle-string
           (string handle-string)
           (clautolisp.autolisp-runtime:autolisp-string
            (clautolisp.autolisp-runtime:autolisp-string-value handle-string)))))
    ;; A table record has a handle too (layer 0's is "10" on BricsCAD), and
    ;; HANDENT of it is EQ to TBLOBJNAME's ename (entget-pointers probe,
    ;; section 11).
    ;; an erased entity is found too, on both products (probe-point-functions.lsp)
    (cond ((safe-find-entity (cador-active-drawing host) value :include-deleted t)
           (handle->ename host value))
          ((let ((up (string-upcase value)))
             (or (%find-table-record-by-id host up)
                 (%find-block-record-by-entity-handle host up)
                 (%find-block-record-by-endblk-handle host up)
                 (find up *symbol-tables* :key #'second :test #'equal)))
           (handle->ename host (string-upcase value))))))
