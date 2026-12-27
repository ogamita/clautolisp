;;;; command-convert.lisp -- CONVERTPOLY, light and heavy polylines, and DXFIN, a DXF file into the drawing.
;;;; Measured on 2026-12-25 in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-convertpoly.lsp and -2.lsp,
;;;; probe-dxfin.lsp and -2.lsp.

(in-package #:clautolisp.cador)

;;; --- CONVERTPOLY --------------------------------------------------------------------------------------------------------

(defun %light-plane-normal (points)
  "The normal of the plane that BricsCAD gives the light polyline of POINTS, those of a 3D one, or NIL when they are in no
plane. A horizontal one looks up; of another the greatest coordinate is negative, whatever the way round."
  (flet ((level-p (axis) (loop for point in points always (< (abs (- (funcall axis point) (funcall axis (first points)))) 1d-9))))
    (let ((normal (%plane-normal points)))
      (cond ((level-p #'third) (list 0d0 0d0 1d0))
            ;; of the lines only an upright one was measured
            ((and (level-p #'first) (level-p #'second)) (list 0d0 1d0 0d0))
            ((null normal) nil)
            ((plusp (reduce (lambda (a b) (if (< (abs a) (abs b)) b a)) normal))
             (mapcar (lambda (x) (if (zerop x) x (- x))) normal))
            (t normal)))))

(defun %lighten-3d (host entity)
  "Make the 3D polyline ENTITY a light one in the plane of its points, on BricsCAD. One in no plane stays."
  (let* ((points (mapcar (lambda (vertex) (%3d (%entity-group-value vertex 10))) (%shown-vertices host entity)))
         (normal (and (rest points) (%light-plane-normal points))))
    (when normal
      (let* ((axes (%plane-axes normal)) (flat (mapcar (lambda (point) (%world->plane axes point)) points)))
        (setf (entity-handle-data entity)
              (%put-group (%put-group (entity-handle-data entity) 10 (list 0d0 0d0 (third (first flat)))) 210 normal))
        (%make-light host entity (loop for (x y) in flat collect (list (list x y) 0d0 0d0 0d0))
                     (logtest 1 (%group (entity-handle-data entity) 70 0)))))))

(defun %shown-vertices (host entity)
  "The vertices of the POLYLINE ENTITY that its line goes through: not the frame of a spline."
  (remove-if (lambda (vertex) (logtest 16 (or (%entity-group-value vertex 70) 0))) (%polyline-vertices host entity)))

(defun %lighten-polyline (host entity)
  "Make the POLYLINE ENTITY a light one; it keeps its handle. True when it is one now."
  (let* ((class (%pedit-class entity)) (data (entity-handle-data entity)) (curve (%polyline-curve data)))
    (when (and (member class '(:polyline-2d :polyline-3d)) (or curve (eq class :polyline-3d)))
      (%report-edit-option "CONVERTPOLY Light of a 3D polyline or of one with a curve" "it stays"
                           "it is a light one, with the points of the curve"))
    (cond ((eq class :polyline-3d) (when (%command-bricscad-p) (%lighten-3d host entity)))
          ((not (eq class :polyline-2d)) nil)
          ((null curve)
           (%make-light host entity (%pedit-vertices host entity) (logtest 1 (%group data 70 0))))
          ((%command-bricscad-p)
           (%make-light host entity
                        (loop for vertex in (%shown-vertices host entity)
                              for groups = (entity-handle-data vertex)
                              collect (list (%xy (%group groups 10)) (%num (%group groups 40 0d0)) (%num (%group groups 41 0d0))
                                            (%num (%group groups 42 0d0))))
                        (logtest 1 (%group data 70 0)))))
    (eq :lwpolyline (entity-handle-kind entity))))

(defun %cmd-convertpoly (host tokens)
  "CONVERTPOLY: Heavy or Light, then a selection. The polylines keep their handles and their places."
  (let ((heavy (%command-option-p (first tokens) "h" "heavy")))
    (unless (or heavy (%command-option-p (first tokens) "l" "light"))
      (return-from %cmd-convertpoly tokens))
    (multiple-value-bind (entities rest) (%command-selection host (rest tokens))
      (dolist (entity entities)
        (let ((light (eq :lwpolyline (entity-handle-kind entity))))
          (cond ((and heavy light) (%make-heavy host entity) (%note-entity-modified entity))
                ((and (not heavy) (not light) (%lighten-polyline host entity)) (%note-entity-modified entity)))))
      rest)))

(define-cador-command "CONVERTPOLY" '%cmd-convertpoly)

;;; --- DXFIN --------------------------------------------------------------------------------------------------------------

(defun %dxf-drawing-in-file (name)
  "The drawing in the DXF file NAME, with or without its type, or NIL."
  (let* ((name (substitute #\/ #\\ name)) (path (%find-support-file (list name (concatenate 'string name ".dxf")))))
    (and path (ignore-errors (clautolisp.drawing:read-drawing path)))))

(defun %cmd-dxfin (host tokens)
  "DXFIN: what is in a DXF file comes into the drawing, with all its layers, styles and blocks; one that the drawing has
already stays as it is, and so do the system variables. BricsCAD makes the old polylines light ones."
  (when (or (%note-input-end (first tokens)) (not (%file-answer-p (first tokens)))) (return-from %cmd-dxfin tokens))
  (let* ((name (pop tokens)) (source (%dxf-drawing-in-file name)) (before (first (cador-creation-order host))))
    (if (null source)
        (%say "~A is no DXF file that can be read." name)
        (dolist (space '("*Model_Space" "*Paper_Space"))
          (%copy-block-contents host space source space :everything t)))
    (when (and source (%command-bricscad-p) (not (eql 0 (%sysvar-value host "PLINETYPE" 2))))
      (dolist (handle (ldiff (cador-creation-order host) (member before (cador-creation-order host) :test #'equal)))
        (let ((entity (cador-find-entity-by-handle host handle)))
          (when (and entity (eq :polyline (entity-handle-kind entity)) (eq :polyline-2d (%pedit-class entity))
                     (null (%polyline-curve (entity-handle-data entity))))
            (%lighten-polyline host entity)))))
    tokens))

(define-cador-command "DXFIN" '%cmd-dxfin)
