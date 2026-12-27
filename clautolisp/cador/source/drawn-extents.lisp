;;;; drawn-extents.lisp -- the box of what a drawing shows: EXTMIN, EXTMAX, ZOOM Extents and the header of DXF files.
;;;;
;;;; GetBoundingBox (bounding-box.lisp) takes an entity as it is; here only what is drawn counts: neither what is hidden
;;;; (group 60) or on a frozen layer, also inside of blocks, nor blanks. The letters of an MTEXT count, not the width it was
;;;; given, and of a block that is turned its entities, not its box. The same on AutoCAD 2022 and BricsCAD V27 and V25
;;;; (probe-extents, 2026-12-26), but for what AutoCAD leaves of earlier views until ZOOM Extents.

(in-package #:clautolisp.cador)

(defvar *drawn-blocks* nil
  "While a box is computed, by name of a block the points of what it shows.")

(defvar *drawn-unmeasured* nil
  "Whether something was met that is drawn and whose form is not known here, as a solid.")

(defun %outer-points (points)
  "The corners of the outline of POINTS when they are at one height, which have the box of all of them wherever they are
moved to; else POINTS."
  (if (or (< (length points) 16) (/= (reduce #'min points :key #'third) (reduce #'max points :key #'third)))
      points
      (let ((sorted (sort (copy-list points) (lambda (a b) (or (< (first a) (first b))
                                                               (and (= (first a) (first b)) (< (second a) (second b))))))))
        (flet ((side (points)
                 (let ((kept '()))
                   (dolist (p points kept)
                     (loop while (and (rest kept)
                                      (destructuring-bind ((x1 y1 &rest a) (x0 y0 &rest b) &rest more) kept
                                        (declare (ignore a b more))
                                        (<= (- (* (- x1 x0) (- (second p) y0)) (* (- y1 y0) (- (first p) x0))) 0)))
                           do (pop kept))
                     (push p kept)))))
          (append (side sorted) (side (reverse sorted)))))))

(defun %drawn-p (host entity insidep)
  "Whether ENTITY is shown; INSIDEP, that it is in a block, where the layer 0 is the one of the insert."
  (let ((data (entity-handle-data entity)))
    (and (not (eql 1 (%group data 60)))
         (let ((layer (%com-string (%group data 8))))
           (or (null layer) (and insidep (string= layer "0")) (not (%layer-frozen-p host layer)))))))

(defun %blank-string-p (string)
  (every (lambda (char) (member char (list #\Space #\Tab #\Newline #\Return (code-char 160)))) string))

(defun %blank-entity-p (entity)
  "Whether ENTITY is a text without a letter."
  (let ((string (format nil "~{~A~}" (mapcar #'%com-string (append (%entity-groups entity 3) (%entity-groups entity 1))))))
    (case (entity-handle-kind entity)
      ((:text :attrib) (%blank-string-p string))
      (:mtext (handler-case
                  (loop for line in (%mtext-runs string 1.0d0)
                        always (loop for run in line
                                     always (every (lambda (part) (or (not (stringp part)) (%blank-string-p part))) run)))
                (unknown-mtext-code () nil))))))

(defun %drawn-block-points (host name)
  (multiple-value-bind (points found) (gethash name *drawn-blocks*)
    (if found
        points
        (progn
          ;; a block that holds itself ends here
          (setf (gethash name *drawn-blocks*) '())
          (setf (gethash name *drawn-blocks*)
                (%outer-points
                 (loop for handle in (%block-entity-handles host name)
                       for entity = (cador-find-entity-by-handle host handle)
                       when (and entity (or (not (eq :attdef (entity-handle-kind entity))) (%constant-attdef-p entity)))
                         append (%drawn-points host entity t))))))))

(defun %drawn-insert-points (host entity)
  (let* ((data (entity-handle-data entity)) (name (%com-string (%group data 2)))
         (points (and name (%drawn-block-points host name))) (motion (and points (%insert-motion host data)))
         (axes (%plane-axes (%3d (%group data 210 '(0 0 1))))) (turn (%num (%group data 50 0.0d0))))
    (append (loop with columns = (max 1 (or (%group data 70) 1)) and rows = (max 1 (or (%group data 71) 1))
                  for column in (remove-duplicates (list 0 (1- columns)))
                  append (loop for row in (remove-duplicates (list 0 (1- rows)))
                               for x = (* column (%num (%group data 44 0.0d0))) and y = (* row (%num (%group data 45 0.0d0)))
                               for shift = (%plane->world axes (list (- (* x (cos turn)) (* y (sin turn)))
                                                                     (+ (* x (sin turn)) (* y (cos turn))) 0.0d0))
                               append (loop for point in points collect (%v+ shift (%move-point motion point)))))
            (loop for attribute in (%entity-parts host entity)
                  unless (logtest 1 (or (%entity-group-value attribute 70) 0))
                    append (%drawn-points host attribute)))))

(defun %drawn-points (host entity &optional insidep)
  "Points whose box is the one of what ENTITY shows; NIL when it shows nothing or nothing that ends."
  (when (and (clautolisp.drawing:graphical-entity-p entity) (%drawn-p host entity insidep) (not (%blank-entity-p entity)))
    (let ((name (and (%dimension-p entity) (%com-string (%entity-group-value entity 2)))) (kind (entity-handle-kind entity)))
      (cond ((eq :insert kind) (%drawn-insert-points host entity))
            ((member kind '(:ray :xline :seqend)) '())
            ((eq :mtext kind) (%mtext-corners entity :as-ink t))
            ((and name (%drawn-block-points host name)))
            ((ignore-errors (%entity-points-of-box host entity)))
            (t (setf *drawn-unmeasured* t) '())))))

(defun %known-extents (drawing low high)
  "The box that the variables LOW and HIGH of DRAWING have from its file, or NIL."
  (flet ((point (name)
           (let* ((cell (clautolisp.drawing:drawing-variable-cell drawing name)) (value (and cell (sysvar-cell-value cell))))
             (and (consp value) (%3d value)))))
    (let ((least (point low)) (most (point high)))
      (when (and least most (every #'<= least most) (notevery #'zerop (append least most)))
        (list least most)))))

(defun %space-extents (host belongs-p known)
  "The box of what the entities that BELONGS-P takes show, or NIL. With one whose form is not known here, as a solid, the
box KNOWN counts too."
  (let ((*drawn-blocks* (make-hash-table :test #'equalp)) (*drawn-unmeasured* nil) (points '()))
    (with-block-boxes ()
      (dolist (entity (%selectable-entities host))
        (when (and (funcall belongs-p entity) (not (funcall '%sheet-viewport-p entity)))
          (setf points (append (%box-of-points (%drawn-points host entity)) points)))))
    (%box-of-points (if *drawn-unmeasured* (append known points) points))))

(defun %drawing-extents (host)
  "The least and the greatest coordinates of what the active space shows."
  (let ((drawing (cador-active-drawing host)))
    (values-list (or (%space-extents host (lambda (entity) (%in-active-space-p host entity))
                                     (if (funcall '%in-model-space-p host)
                                         (%known-extents drawing "EXTMIN" "EXTMAX")
                                         (%known-extents drawing "PEXTMIN" "PEXTMAX")))
                     (list (list 1d20 1d20 1d20) (list -1d20 -1d20 -1d20))))))

(defun %put-extents (host drawing changed-p)
  "Give the header of DRAWING, before it is saved, the boxes of the model and of the current sheet. Those of its file stay
unless CHANGED-P."
  (flet ((put (low high belongs-p)
           (when (or changed-p (null (clautolisp.drawing:drawing-variable-cell drawing low)))
             (loop for name in (list low high)
                   for corner in (or (%space-extents host belongs-p (%known-extents drawing low high))
                                     (list (list 1d20 1d20 1d20) (list -1d20 -1d20 -1d20)))
                   do (setf (sysvar-cell-value (clautolisp.drawing:ensure-drawing-variable drawing name :kind :point))
                            corner)))))
    (%call-in-drawing host drawing
                      (lambda ()
                        (put "EXTMIN" "EXTMAX" (lambda (entity) (not (%ss-paper-space-entity-p entity))))
                        (put "PEXTMIN" "PEXTMAX"
                             (lambda (entity) (equalp (entity-handle-block entity) "*Paper_Space")))))))
