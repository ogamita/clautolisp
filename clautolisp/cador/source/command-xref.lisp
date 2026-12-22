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
;;;; Deferred (see the issue): Reload / Unload / Bind / Path editing, XBIND, XCLIP,
;;;; XOPEN, overlay-vs-attach nesting semantics, and dependent-symbol prefixing
;;;; (xref|layer so the xref's layers / linetypes / styles stay namespaced). cador has no
;;;; UCS, so the splice is in world coordinates.

(defun %xref-block-name (path)
  "The xref block name for external drawing PATH: its file name without directory or
type (AutoCAD / BricsCAD name an xref after its file)."
  (let ((n (ignore-errors (pathname-name (pathname path)))))
    (if (and (stringp n) (plusp (length n))) n "XREF")))

(defun %splice-xref-block (host name path external overlay-p)
  "Create (or replace) the xref block record NAME in HOST's active drawing from the model
space of the EXTERNAL drawing, flagged xref (group-70 bit 4, +16 when OVERLAY-P) with
group 1 = PATH. The model-space entities are copied in as the block's members (world
coordinates; the owner handle group 330 is stripped so it does not dangle). Returns
NAME."
  (let* ((drawing (cador-active-drawing host))
         (flags (logior 4 (if overlay-p 16 0)))
         (header (list (cons 0 "BLOCK") (cons 2 name) (cons 70 flags)
                       (cons 10 (list 0.0d0 0.0d0 0.0d0)) (cons 1 path))))
    (cador-add-table-record host (make-symbol-table-record
                                  :kind :block-record :name name :data header))
    (clautolisp.drawing:add-block drawing name header)
    ;; EXTERNAL's model-space entities are those whose owning block is model space --
    ;; stored either as NIL (the add-entity default) or the "*Model_Space" name.
    (clautolisp.drawing:map-entities
     (lambda (e)
       (let ((blk (entity-handle-block e)))
         (when (and (not (clautolisp.drawing:entity-handle-object-p e))
                    (or (null blk) (string-equal blk "*Model_Space")))
           (clautolisp.drawing:add-entity
            drawing
            (remove 330 (clautolisp.drawing:entity-handle-data e) :key #'car)
            :block name))))
     external)
    name))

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
(attach overlaid), Detach <name> (remove an xref). Reload / Unload / Bind / Path / ? are
accepted but not yet implemented (first landing -- see command-xref.lisp header)."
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
      ((%command-option-p opt "r" "reload" "u" "unload" "b" "bind" "p" "path" "?")
       (pop tokens))                    ; accepted, not yet implemented
      (t nil)))
  tokens)

(define-cador-command "XATTACH" '%cmd-xattach)
(define-cador-command '("XREF" "-XREF") '%cmd-xref)
