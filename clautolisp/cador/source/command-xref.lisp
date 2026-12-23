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
;;;; block. Deferred (see the issue): XCLIP, XOPEN, the -XBIND / XBIND per-symbol binding
;;;; (meaningless until the xref's dependent symbols are namespaced xref|layer rather than
;;;; spliced straight into the host tables), overlay-vs-attach nesting semantics, and that
;;;; dependent-symbol prefixing itself. cador has no UCS, so the splice is in world
;;;; coordinates.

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

(defun %splice-xref-members (host name external)
  "Copy EXTERNAL's model-space entities into block NAME of HOST's active drawing (world
coordinates; the owner handle group 330 is stripped so it does not dangle). Model-space
entities are those whose owning block is NIL (the add-entity default) or \"*Model_Space\".
Returns the number copied."
  (let ((drawing (cador-active-drawing host))
        (count 0))
    (clautolisp.drawing:map-entities
     (lambda (e)
       (let ((blk (entity-handle-block e)))
         (when (and (not (clautolisp.drawing:entity-handle-object-p e))
                    (or (null blk) (string-equal blk "*Model_Space")))
           (clautolisp.drawing:add-entity
            drawing
            (remove 330 (clautolisp.drawing:entity-handle-data e) :key #'car)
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
block. Returns T when NAME was an xref, else NIL. (The dependent-symbol renaming the
vendors do -- xref|layer -> xref$0$layer -- is not modelled; cador's spliced symbols
already live in the host tables.)"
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
           (%xref-bind host name))))
      ((%command-option-p opt "?")
       (pop tokens))                    ; listing: accepted, not yet implemented
      (t nil)))
  tokens)

(define-cador-command "XATTACH" '%cmd-xattach)
(define-cador-command '("XREF" "-XREF") '%cmd-xref)
