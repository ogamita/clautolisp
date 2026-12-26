(in-package #:clautolisp.cador)

;;;; External references (xrefs) -- XATTACH / XREF / -XREF (Attach / Overlay / Detach).
;;;;
;;;; First landing for deferred-cadgui-xrefs. An xref is a BLOCK definition carrying the
;;;; group-70 external-reference bit (4, +16 when overlaid) and a group-1 external path;
;;;; a reference to it is an ordinary INSERT. XATTACH reads an external drawing file,
;;;; splices its MODEL SPACE as such a block, and INSERTs it; vlax IsXRef
;;;; (%block-record-xref-p, in vlax-api.lisp) then reports the truth; -XREF Detach drops
;;;; an xref (its block definition + record + every INSERT of it).
;;;;
;;;; Done (clautolisp 2.5.228): Reload / Unload / Path editing (pure model ops on the xref
;;;; block). Done (clautolisp 2.5.229): -XREF Bind -- convert a whole xref into an ordinary
;;;; block. Done (clautolisp 2.5.279): dependent-symbol namespacing -- a splice carries the
;;;; xref's layers / linetypes / text styles into the host tables as xrefname|symbol
;;;; (%xref-namespace-entity-data) rather than merging them, with the reserved symbols
;;;; (layer 0, BYLAYER / BYBLOCK / Continuous, Standard) shared. Done (clautolisp 2.5.280):
;;;; -XBIND / XBIND -- bind an individual dependent layer / linetype / text style
;;;; (xrefname|symbol -> xrefname$N$symbol, clear bit 16, rewrite references); Dimstyle
;;;; (group 3) and '*' bind-all followed (clautolisp 2.5.297). Done (clautolisp 2.5.301):
;;;; the whole-xref -XREF Bind now renames its dependent symbols too
;;;; (%xref-bind-dependent-symbols), the way per-symbol XBIND does. Done (clautolisp 2.5.302):
;;;; XATTACH splices nested block definitions under xrefname|blockname recursively. Done
;;;; (clautolisp 2.5.303): binding Block (group 2) -- XBIND Block and the whole-xref Bind
;;;; rename a nested dependent block (xrefname|block -> xrefname$N$block), moving the live
;;;; definition (clautolisp.drawing:rename-block) and rewriting INSERT references. Deferred
;;;; (see the issue): XCLIP, XOPEN, and overlay-vs-attach nesting semantics.
;;;; cador has no UCS, so the splice is in world coordinates.

(defun %xref-block-name (path)
  "The xref block name for external drawing PATH: its file name without directory or
type (AutoCAD / BricsCAD name an xref after its file)."
  (let ((n (ignore-errors (pathname-name (pathname path)))))
    (if (and (stringp n) (plusp (length n))) n "XREF")))

(defun %xref-set-data-group (data code value)
  "Return DATA (a group-code list) with the first (CODE . x) pair's value set to VALUE,
or with a fresh (CODE . VALUE) appended when none is present. Mutates an existing pair in
place."
  (let ((pair (find-if (lambda (p) (and (consp p) (eql (car p) code))) data)))
    (if pair
        (progn (setf (cdr pair) value) data)
        (append data (list (cons code value))))))

;;; --- dependent-symbol namespacing (xref|symbol) -----------------------------
;;;
;;; An xref's named-object-table symbols (layers, linetypes, text styles) are
;;; carried into the host drawing under an "xrefname|symbol" name so they do not
;;; merge with the host's own symbols -- AutoCAD / BricsCAD name every dependent
;;; symbol of a loaded xref that way, and -XBIND / XBIND bind them by that name.
;;; The RESERVED symbols (layer 0, the BYLAYER / BYBLOCK / Continuous linetypes,
;;; the Standard style) are SHARED with the host and merge, not namespaced.

(defparameter *xref-dependent-symbol-groups*
  ;; Entity group code -> symbol-table kind, for the dependent symbols that EVERY
  ;; entity references the same way: layer (8), linetype (6), text style (7). These
  ;; codes mean the same thing on every entity type. The dimension style (group 3)
  ;; is handled SEPARATELY (%xref-namespace-dimstyle): group 3 is context-dependent
  ;; -- the dimstyle name on a DIMENSION, but continuation text on MTEXT / ATTDEF --
  ;; so it is namespaced only on a DIMENSION. Nested block names (group 2, on INSERT
  ;; entities) are NOT namespaced yet: that needs a recursive copy of the referenced
  ;; block definition and its own members -- see the issue's Remaining.
  '((8 . :layer) (6 . :ltype) (7 . :style)))

(defun %xref-reserved-symbol-p (kind name)
  "True when NAME is a RESERVED/default symbol of KIND (layer 0, the BYLAYER /
BYBLOCK / Continuous linetypes, the Standard style). Such a symbol is shared
with the host drawing and is NOT namespaced when an xref is attached; every
other symbol the xref brings is carried as xrefname|symbol. Matched
case-insensitively, as symbol-table keys are."
  (and (stringp name)
       (member name (cdr (assoc kind *default-table-records*)) :test #'string-equal)
       t))

(defun %xref-dependent-name (xref sym)
  "The xref-dependent spelling of symbol SYM brought by xref XREF: xref|SYM."
  (format nil "~A|~A" xref sym))

(defun %xref-set-dependent-flag (data)
  "Return table-record DATA with the externally-dependent-on-xref bit (group-70
bit 16) set, preserving the other flag bits (0 when the group is absent)."
  ;; SPEC-UNCERTAIN: a loaded xref's dependent symbols carry bit 16 (externally
  ;; dependent); whether the resolved bit (group-70 bit 32) should accompany it
  ;; is not verified here -- tblsearch / XBIND key on bit 16. See
  ;; issues/open/deferred-spec-research.issue (xref dependent-symbol flags).
  (let ((flags (truncate (%num (or (cdr (assoc 70 data :test #'eql)) 0)))))
    (%xref-set-data-group data 70 (logior flags 16))))

(defun %xref-ensure-dependent-symbol (host external xref kind sym)
  "Return the name SYM should resolve to in HOST's KIND table once xref XREF is
attached. A reserved symbol merges, so SYM is returned unchanged. Otherwise the
dependent spelling xref|SYM is returned, and -- when EXTERNAL defines SYM in its
KIND table and HOST does not already carry the dependent record -- a copy of
EXTERNAL's record is added to HOST under the dependent name, its group 2 renamed
and the externally-dependent bit set (%xref-set-dependent-flag). When EXTERNAL
does not define SYM, SYM is returned unchanged -- no dependent record is
invented."
  (cond
    ((or (not (stringp sym)) (zerop (length sym))) sym)
    ((%xref-reserved-symbol-p kind sym) sym)
    (t (let ((ext-rec (clautolisp.drawing:find-table-record external kind sym)))
         (if (null ext-rec)
             sym
             (let ((dep (%xref-dependent-name xref sym)))
               (unless (cador-find-table-record host kind dep)
                 (let ((data (%xref-set-dependent-flag
                              (%xref-set-data-group
                               (copy-tree (symbol-table-record-data ext-rec))
                               2 dep))))
                   (cador-add-table-record
                    host (make-symbol-table-record :kind kind :name dep :data data))))
               dep))))))

(defun %xref-ensure-dependent-block (host external xref blockname)
  "The name an INSERT's block reference BLOCKNAME (brought by xref XREF) resolves to in HOST:
the dependent spelling xref|BLOCKNAME. When EXTERNAL defines that block and HOST does not
already carry the dependent block, EXTERNAL's block definition is copied in under the
dependent name -- the record and the live header (group 2 renamed), then its members with
their own references namespaced (%xref-namespace-entity-data, so nested INSERTs recurse) --
before this returns. The dependent record is created BEFORE its members are copied, so a
cyclic nesting (A inserts B inserts A) terminates. When EXTERNAL does not define BLOCKNAME
it is returned unchanged -- no dependent block is invented."
  (cond
    ((or (not (stringp blockname)) (zerop (length blockname))) blockname)
    (t (let ((dep (%xref-dependent-name xref blockname)))
         (cond
           ((cador-find-table-record host :block-record dep) dep)   ; already copied
           ((null (clautolisp.drawing:find-block external blockname)) blockname)
           (t (let* ((drawing (cador-active-drawing host))
                     (ext-header (clautolisp.drawing:find-block external blockname))
                     (header (%xref-set-dependent-flag
                              (%xref-set-data-group (copy-tree ext-header) 2 dep))))
                (cador-add-table-record
                 host (make-symbol-table-record :kind :block-record :name dep :data header))
                (clautolisp.drawing:add-block drawing dep header)
                (dolist (e (clautolisp.drawing:block-entities external blockname))
                  (clautolisp.drawing:add-entity
                   drawing
                   (%xref-namespace-entity-data
                    host external xref
                    (remove 330 (clautolisp.drawing:entity-handle-data e) :key #'car))
                   :block dep))
                dep)))))))

(defun %xref-namespace-insert-block (host external xref out)
  "Namespace the block reference (group 2) of entity group-list OUT, but only when OUT is an
INSERT -- group 2 is the block name there (it means something else on other entities). The
referenced block definition is copied into HOST under its dependent name
(%xref-ensure-dependent-block). OUT is modified in place. Returns OUT."
  (let ((type (cdr (assoc 0 out :test #'eql))))
    (when (and (stringp type) (string-equal type "INSERT"))
      (let ((pair (find-if (lambda (p) (and (consp p) (eql (car p) 2))) out)))
        (when (and pair (stringp (cdr pair)))
          (setf (cdr pair)
                (%xref-ensure-dependent-block host external xref (cdr pair)))))))
  out)

(defun %xref-namespace-dimstyle (host external xref out)
  "Namespace the dimension-style reference (group 3) of entity group-list OUT, but
only when OUT is a DIMENSION -- group 3 is the dimstyle name there, yet means
continuation text on MTEXT / ATTDEF, which must not be rewritten. OUT is modified in
place. Returns OUT."
  (let ((type (cdr (assoc 0 out :test #'eql))))
    (when (and (stringp type) (string-equal type "DIMENSION"))
      (let ((pair (find-if (lambda (p) (and (consp p) (eql (car p) 3))) out)))
        (when (and pair (stringp (cdr pair)))
          (setf (cdr pair)
                (%xref-ensure-dependent-symbol host external xref :dimstyle (cdr pair)))))))
  out)

(defun %xref-namespace-entity-data (host external xref data)
  "Return a copy of entity group-list DATA with its dependent-symbol references
rewritten to their xref-dependent spelling, ensuring the matching dependent records
in HOST's tables (%xref-ensure-dependent-symbol). The universal references -- layer
(8), linetype (6), text style (7) -- are rewritten on every entity; the dimension
style (group 3) is rewritten only on a DIMENSION (%xref-namespace-dimstyle); the block
reference (group 2) is rewritten only on an INSERT, copying the referenced block
definition in recursively (%xref-namespace-insert-block). A group absent from DATA is
simply skipped."
  (let ((out (copy-tree data)))
    (dolist (grp *xref-dependent-symbol-groups*)
      (destructuring-bind (code . kind) grp
        (let ((pair (find-if (lambda (p) (and (consp p) (eql (car p) code))) out)))
          (when (and pair (stringp (cdr pair)))
            (setf (cdr pair)
                  (%xref-ensure-dependent-symbol host external xref kind (cdr pair)))))))
    (%xref-namespace-dimstyle host external xref out)
    (%xref-namespace-insert-block host external xref out)))

(defun %external-block-overlaid-xref-p (external blockname)
  "True when BLOCKNAME names an OVERLAID xref block (group-70 bits 4 and 16 both set)
in the EXTERNAL drawing. An overlay is NOT carried into a drawing that references its
host: attachments nest, overlays do not (the vendors' overlay-vs-attach rule)."
  (let ((header (and (stringp blockname) (clautolisp.drawing:find-block external blockname))))
    (when header
      (let ((flags (cdr (assoc 70 header :test #'eql))))
        (and (integerp flags) (logtest 4 flags) (logtest 16 flags))))))

(defun %xref-member-overlaid-nested-xref-p (external e)
  "True when model-space member E is an INSERT referencing an overlaid nested xref block
in EXTERNAL (%external-block-overlaid-xref-p) -- such a member is dropped when EXTERNAL is
spliced into a host, so a nested overlay does not ride in on its host's attachment."
  (let* ((data (clautolisp.drawing:entity-handle-data e))
         (type (cdr (assoc 0 data :test #'eql))))
    (and (stringp type) (string-equal type "INSERT")
         (%external-block-overlaid-xref-p external (cdr (assoc 2 data :test #'eql))))))

(defun %splice-xref-members (host name external)
  "Copy EXTERNAL's model-space entities into block NAME of HOST's active drawing (world
coordinates; the owner handle group 330 is stripped so it does not dangle). Model-space
entities are those whose owning block is NIL (the add-entity default) or \"*Model_Space\".
Each member's dependent-symbol references (layer / linetype / text style) are namespaced
xref|symbol and the matching dependent records are added to HOST's tables
(%xref-namespace-entity-data); reserved symbols (layer 0, BYLAYER / BYBLOCK / Continuous,
Standard) merge. An INSERT of a nested OVERLAID xref is skipped -- an overlay is not carried
through its host's reference (%xref-member-overlaid-nested-xref-p). Returns the number copied."
  (let ((drawing (cador-active-drawing host))
        (count 0))
    (clautolisp.drawing:map-entities
     (lambda (e)
       (let ((blk (entity-handle-block e)))
         (when (and (not (clautolisp.drawing:entity-handle-object-p e))
                    (or (null blk) (string-equal blk "*Model_Space"))
                    (not (%xref-member-overlaid-nested-xref-p external e)))
           (clautolisp.drawing:add-entity
            drawing
            (%xref-namespace-entity-data
             host external name
             (remove 330 (clautolisp.drawing:entity-handle-data e) :key #'car))
            :block name)
           (incf count))))
     external)
    count))

(defun %splice-xref-block (host name path external overlay-p)
  "Create (or replace) the xref block record NAME in HOST's active drawing from the model
space of the EXTERNAL drawing, flagged xref (group-70 bit 4, +16 when OVERLAY-P) with
group 1 = PATH. Returns NAME."
  (let* ((drawing (cador-active-drawing host))
         (flags (logior 4 (if overlay-p 16 0)))
         (header (list (cons 0 "BLOCK") (cons 2 name) (cons 70 flags)
                       (cons 10 (list 0.0d0 0.0d0 0.0d0)) (cons 1 path))))
    (cador-add-table-record host (make-symbol-table-record
                                  :kind :block-record :name name :data header))
    (clautolisp.drawing:add-block drawing name header)
    (%splice-xref-members host name external)
    name))

(defun %xref-block-path (host name)
  "The external drawing path (BLOCK group 1) stored for xref block NAME, or NIL. Reads the
live block header, else the block-record's stored data (as %block-record-xref-p does)."
  (let ((header (or (clautolisp.drawing:find-block (cador-active-drawing host) name)
                    (let ((r (cador-find-table-record host :block-record name)))
                      (and r (symbol-table-record-data r))))))
    (and header (%data-group-value header 1))))

(defun %xref-clear-members (host name)
  "Mark every member entity of block NAME deleted (drop the spliced geometry). Returns the
count removed."
  (let ((n 0))
    (dolist (e (clautolisp.drawing:block-entities (cador-active-drawing host) name) n)
      (setf (entity-handle-deleted-p e) t)
      (incf n))))

(defun %xref-reload (host name)
  "Reload xref NAME: re-read its external file at the stored path and replace its spliced
members (picking up external edits, and restoring an unloaded xref). Returns the number of
members loaded, or NIL when NAME is not an xref or its file cannot be read."
  (when (%block-record-xref-p host name)
    (let* ((path (%xref-block-path host name))
           (external (and path (ignore-errors (clautolisp.drawing:read-drawing path)))))
      (when external
        (%xref-clear-members host name)
        (%splice-xref-members host name external)))))

(defun %xref-unload (host name)
  "Unload xref NAME: drop its spliced members (it renders nothing) but keep the reference
-- the block record, its group-1 path and every INSERT of it stay, so Reload restores it.
Returns T when NAME is an xref, else NIL."
  (when (%block-record-xref-p host name)
    (%xref-clear-members host name)
    t))

(defun %xref-set-path (host name new-path)
  "Change xref NAME's saved external path (BLOCK group 1) to NEW-PATH on both the block
record and the live block header, then Reload from it. Returns the reload result (member
count, or NIL when NAME is not an xref or NEW-PATH cannot be read). The xref keeps its
NAME; only the file it points at changes, as the vendors' -XREF Path does."
  (when (%block-record-xref-p host name)
    (let* ((drawing (cador-active-drawing host))
           (record (cador-find-table-record host :block-record name))
           (header (clautolisp.drawing:find-block drawing name)))
      (when record
        (setf (symbol-table-record-data record)
              (%xref-set-data-group (symbol-table-record-data record) 1 new-path)))
      (when header
        (clautolisp.drawing:add-block
         drawing name (%xref-set-data-group header 1 new-path))))
    (%xref-reload host name)))

(defun %xref-bind (host name)
  "Bind xref NAME into the drawing: convert the whole xref into an ordinary block. Clears
the external-reference flags (BLOCK group-70 bits 4 and 16) and drops the group-1 external
path on both the block record and the live block header, so IsXRef becomes false and the
block no longer resolves to a file; its members and every INSERT of it stay as a plain
block. Returns T when NAME was an xref, else NIL. This converts the block only; the
-XREF Bind handler then renames NAME's dependent symbols (xref|sym -> xref$N$sym) with
%xref-bind-dependent-symbols, the whole-xref equivalent of XBIND."
  (when (%block-record-xref-p host name)
    (let* ((drawing (cador-active-drawing host))
           (record (cador-find-table-record host :block-record name))
           (header (clautolisp.drawing:find-block drawing name)))
      (flet ((unbind (data)
               (let* ((flags (%data-group-value data 70))
                      (cleared (logandc2 (if (integerp flags) flags 0) (logior 4 16))))
                 (remove 1 (%xref-set-data-group data 70 cleared) :key #'car))))
        (when record
          (setf (symbol-table-record-data record) (unbind (symbol-table-record-data record))))
        (when header
          (clautolisp.drawing:add-block drawing name (unbind header)))))
    t))

;;; --- per-symbol binding (-XBIND / XBIND) ------------------------------------
;;;
;;; XBIND makes an individual dependent symbol of a loaded xref a permanent local
;;; symbol: xrefname|symbol becomes xrefname$N$symbol (the lowest free N), the
;;; externally-dependent bit is cleared, and every entity reference is rewritten.
;;; -XREF Bind binds the WHOLE xref; this binds one named symbol at a time.

(defparameter *xbind-symbol-kinds*
  ;; -XBIND symbol-type keyword (two spellings) -> table kind + the entity group
  ;; codes that reference it. These are the kinds the splice namespaces -- the leaf
  ;; symbols (%xref-dependent-symbol-groups) plus the dimstyle, and the nested block
  ;; name (group 2, on INSERTs), whose definition the splice copies in recursively
  ;; (%xref-ensure-dependent-block since clautolisp 2.5.302). Binding a block also
  ;; moves its live definition (%xref-bind-symbol special-cases :block-record).
  '(("la" "layer"    :layer        (8))
    ("lt" "ltype"    :ltype        (6))
    ("s"  "style"    :style        (7))
    ("d"  "dimstyle" :dimstyle     (3))
    ("b"  "block"    :block-record (2))))

(defun %xref-bound-name (host kind dep-name)
  "The bound spelling of a dependent symbol DEP-NAME (xrefname|symbol): xrefname$N$symbol
with the lowest N>=0 for which no KIND record already exists in HOST. NIL when DEP-NAME
carries no '|' (so is not a dependent name)."
  (let ((bar (position #\| dep-name)))
    (when bar
      (let ((xref (subseq dep-name 0 bar))
            (sym (subseq dep-name (1+ bar))))
        (loop for n from 0
              for cand = (format nil "~A$~D$~A" xref n sym)
              unless (cador-find-table-record host kind cand)
                return cand)))))

(defun %xref-rewrite-symbol-references (host codes old new)
  "Rewrite every entity in HOST's active drawing whose group in CODES equals OLD
(case-insensitively) to NEW. Returns the number of references rewritten."
  (let ((count 0))
    (clautolisp.drawing:map-entities
     (lambda (e)
       (dolist (code codes)
         (let ((pair (find-if (lambda (p) (and (consp p) (eql (car p) code)))
                              (clautolisp.drawing:entity-handle-data e))))
           (when (and pair (stringp (cdr pair)) (string-equal (cdr pair) old))
             (setf (cdr pair) new)
             (incf count)))))
     (cador-active-drawing host))
    count))

(defun %xref-bind-symbol (host kind codes name)
  "Bind the dependent symbol NAME (xrefname|symbol) of table KIND: rename its record to the
bound spelling (%xref-bound-name), clear the externally-dependent bit (group-70 bit 16),
and rewrite every entity reference (groups CODES) to the bound name. Returns the bound
name, or NIL when NAME is not a loaded dependent record of KIND."
  (let ((rec (cador-find-table-record host kind name)))
    (when (and rec (find #\| name))
      (let ((bound (%xref-bound-name host kind name)))
        (when bound
          (let* ((data (symbol-table-record-data rec))
                 (flags (truncate (%num (or (cdr (assoc 70 data :test #'eql)) 0)))))
            (setf (symbol-table-record-data rec)
                  (%xref-set-data-group data 70 (logandc2 flags 16))))
          (cador-rename-table-record host kind name bound)
          ;; a block carries a live definition (header + member entities) beside its
          ;; record: move it too, or the rewritten INSERTs would reference a bound name
          ;; the drawing has no block for, and clear the externally-dependent bit on the
          ;; live header as well (the record's copy was cleared above).
          (when (eq kind :block-record)
            (clautolisp.drawing:rename-block (cador-active-drawing host) name bound)
            (let ((h (clautolisp.drawing:find-block (cador-active-drawing host) bound)))
              (when h
                (%xref-set-data-group
                 h 70 (logandc2 (truncate (%num (or (cdr (assoc 70 h :test #'eql)) 0))) 16)))))
          (%xref-rewrite-symbol-references host codes name bound)
          bound)))))

(defun %xref-dependent-records-of-kind (host kind)
  "The names of every loaded xref-dependent record of table KIND in HOST -- those whose
name carries a '|' (xrefname|symbol) and whose group-70 externally-dependent bit (16) is
set. Sorted, so a bind-all is deterministic."
  (let ((names '()))
    (maphash (lambda (name rec)
               (when (and (stringp name) (find #\| name)
                          (logtest 16 (truncate
                                       (%num (or (cdr (assoc 70 (symbol-table-record-data rec)
                                                             :test #'eql))
                                                 0)))))
                 (push name names)))
             (cador-table host kind))
    (sort names #'string-lessp)))

(defun %xref-bind-all-of-kind (host kind codes)
  "Bind every loaded dependent symbol of table KIND (%xref-dependent-records-of-kind), the
'*' bind-all option. Returns the number bound."
  (let ((n 0))
    (dolist (name (%xref-dependent-records-of-kind host kind) n)
      (when (%xref-bind-symbol host kind codes name) (incf n)))))

(defun %xref-bind-dependent-symbols (host xref)
  "Bind every loaded dependent symbol brought by the one xref XREF: for each -XBIND
symbol kind (layer / linetype / style / dimstyle, and a nested block since clautolisp
2.5.303) rename this xref's XREF|sym records to XREF$N$sym, clear the externally-dependent
bit (group-70 bit 16) and rewrite the entity references, exactly as binding each with XBIND
would (a block also has its live definition moved). This is the symbol half of a whole-xref
-XREF Bind (%xref-bind converts the main xref block itself, which keeps its name). Only
records whose dependent prefix equals XREF are bound, so other loaded xrefs' symbols are
left alone. Returns the number bound."
  (let ((n 0))
    (dolist (spec *xbind-symbol-kinds* n)
      (destructuring-bind (short long kind codes) spec
        (declare (ignore short long))
        (dolist (name (%xref-dependent-records-of-kind host kind))
          (let ((bar (position #\| name)))
            (when (and bar (string-equal (subseq name 0 bar) xref)
                       (%xref-bind-symbol host kind codes name))
              (incf n))))))))

(defun %cmd-xbind (host tokens)
  "-XBIND / XBIND: bind individual dependent symbols of a loaded xref into the drawing.
Reads (symbol-type keyword, name) pairs -- type one of Block / LAyer / LType / Style /
Dimstyle, name an xrefname|symbol or '*' -- until RETURN. '*' binds every loaded dependent symbol of
that type (%xref-bind-all-of-kind); a specific name binds that one (%xref-bind-symbol).
Block (type keyword Block / b) binds a nested dependent block name too (clautolisp
2.5.303), moving its live definition as well as the record."
  (loop
    (let ((opt (first tokens)))
      (when (or (null opt) (equal opt ""))
        (when opt (pop tokens))
        (return))
      (let ((spec (find-if (lambda (s) (%command-option-p opt (first s) (second s)))
                           *xbind-symbol-kinds*)))
        (if (null spec)
            (return)                     ; an unrecognised type keyword stops the loop
            (destructuring-bind (short long kind codes) spec
              (declare (ignore short long))
              (pop tokens)
              (let ((name (%plain-string-token (first tokens))))
                (when (and name (plusp (length name)))
                  (pop tokens)
                  (if (string= name "*")
                      (%xref-bind-all-of-kind host kind codes)
                      (%xref-bind-symbol host kind codes name)))))))))
  nil)

(defun %xref-attach (host path point xscale yscale rotation overlay-p)
  "Read the external drawing PATH, splice its model space as an xref block and INSERT it
at 2D POINT with XSCALE / YSCALE and ROTATION (degrees). Returns the block name, or NIL
when PATH cannot be read as a drawing."
  (let ((external (ignore-errors (clautolisp.drawing:read-drawing path))))
    (when external
      (let ((name (%xref-block-name path)))
        (%splice-xref-block host name path external overlay-p)
        (%command-entity
         host
         (list (cons 0 "INSERT")
               (cons 100 "AcDbEntity") (cons 100 "AcDbBlockReference")
               (cons 8 (%current-layer-name host))
               (cons 2 name) (cons 10 (list (first point) (second point) 0.0d0))
               (cons 41 (coerce xscale 'double-float))
               (cons 42 (coerce yscale 'double-float))
               (cons 43 1.0d0)
               (cons 50 (* (coerce rotation 'double-float) (/ pi 180.0d0)))
               (cons 66 0)))
        name))))

(defun %xref-detach (host name)
  "Detach xref NAME: erase every INSERT that references it and drop its block definition
and block record. Returns T when NAME was an xref that was removed, else NIL."
  (when (%block-record-xref-p host name)
    (dolist (e (%selectable-entities host))
      (when (and (eq (entity-handle-kind e) :insert)
                 (let ((n (%entity-group-value e 2)))
                   (and (stringp n) (string-equal n name))))
        (%erase-entity-and-run host e)))
    (cador-remove-table-record host :block-record name)
    (remhash name (clautolisp.drawing:drawing-blocks (cador-active-drawing host)))
    t))

(defun %xref-read-placement (tokens)
  "Parse an optional [point [xscale [yscale [rotation]]]] off the front of TOKENS.
(values POINT XSCALE YSCALE ROTATION REST); defaults point (0,0), xscale 1, yscale =
xscale, rotation 0. Each number may be an empty RETURN token for its default."
  (let ((point (or (%command-token-point (first tokens)) (list 0.0d0 0.0d0))))
    (when (%command-token-point (first tokens)) (pop tokens))
    (flet ((num (default)
             (cond ((and (stringp (first tokens)) (string= (first tokens) ""))
                    (pop tokens) default)
                   ((%command-token-number (first tokens))
                    (prog1 (%command-token-number (first tokens)) (pop tokens)))
                   (t default))))
      (let* ((xs (num 1.0d0)) (ys (num xs)) (rot (num 0.0d0)))
        (values point xs ys rot tokens)))))

(defun %cmd-xattach (host tokens)
  "XATTACH path [point [xscale [yscale [rotation]]]] -- attach the external drawing PATH
as an xref block and INSERT it. See the file header for the first-landing scope."
  (let ((path (%plain-string-token (first tokens))))
    (when (and path (plusp (length path)))
      (pop tokens)
      (multiple-value-bind (point xs ys rot rest) (%xref-read-placement tokens)
        (setf tokens rest)
        (%xref-attach host path point xs ys rot nil))))
  tokens)

(defun %cmd-xref (host tokens)
  "XREF / -XREF: Attach <path> [placement] (attach an xref), Overlay <path> [placement]
(attach overlaid), Detach <name> (remove an xref), Reload <name> (re-read the external
file), Unload <name> (drop the spliced geometry, keep the reference), Path <name>
<new-path> (repoint the xref at a new file and reload). Bind / ? are accepted but not yet
implemented (see command-xref.lisp header)."
  (let ((opt (first tokens)))
    (cond
      ((null opt) nil)
      ((%command-option-p opt "a" "attach")
       (pop tokens)
       (let ((path (%plain-string-token (first tokens))))
         (when (and path (plusp (length path)))
           (pop tokens)
           (multiple-value-bind (point xs ys rot rest) (%xref-read-placement tokens)
             (setf tokens rest)
             (%xref-attach host path point xs ys rot nil)))))
      ((%command-option-p opt "o" "overlay")
       (pop tokens)
       (let ((path (%plain-string-token (first tokens))))
         (when (and path (plusp (length path)))
           (pop tokens)
           (multiple-value-bind (point xs ys rot rest) (%xref-read-placement tokens)
             (setf tokens rest)
             (%xref-attach host path point xs ys rot t)))))
      ((%command-option-p opt "d" "detach")
       (pop tokens)
       (let ((name (%plain-string-token (first tokens))))
         (when (and name (plusp (length name)))
           (pop tokens)
           (%xref-detach host name))))
      ((%command-option-p opt "r" "reload")
       (pop tokens)
       (let ((name (%plain-string-token (first tokens))))
         (when (and name (plusp (length name)))
           (pop tokens)
           (%xref-reload host name))))
      ((%command-option-p opt "u" "unload")
       (pop tokens)
       (let ((name (%plain-string-token (first tokens))))
         (when (and name (plusp (length name)))
           (pop tokens)
           (%xref-unload host name))))
      ((%command-option-p opt "p" "path")
       (pop tokens)
       (let ((name (%plain-string-token (first tokens))))
         (when (and name (plusp (length name)))
           (pop tokens)
           (let ((new (%plain-string-token (first tokens))))
             (when (and new (plusp (length new)))
               (pop tokens)
               (%xref-set-path host name new))))))
      ((%command-option-p opt "b" "bind")
       (pop tokens)
       (let ((name (%plain-string-token (first tokens))))
         (when (and name (plusp (length name)))
           (pop tokens)
           (when (%xref-bind host name)
             (%xref-bind-dependent-symbols host name)))))
      ((%command-option-p opt "?")
       (pop tokens))                    ; listing: accepted, not yet implemented
      (t nil)))
  tokens)

(define-cador-command "XATTACH" '%cmd-xattach)
(define-cador-command '("XREF" "-XREF") '%cmd-xref)
(define-cador-command '("XBIND" "-XBIND") '%cmd-xbind)
