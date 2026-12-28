;;;; solid-picks.lisp -- what picks, windows and object snaps find of solids, surfaces, regions and 3D faces: their edges, and the
;;;; isolines of round sides, not the box around them.
;;;; Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-picks-of-solids.lsp.

(in-package #:clautolisp.cador)

(defun %with-sides-p (entity) (or (%solid-p entity) (%surface-p entity) (%region-p entity) (eq :3dface (entity-handle-kind entity))))

(defun %edges-of-face-entity (entity)
  "The edges that the 3DFACE ENTITY shows."
  (let ((corners (loop for code in '(10 11 12 13) for point = (%entity-group-value entity code) when point collect (%3d point)))
        (hidden (or (%entity-group-value entity 70) 0)))
    (loop for (from . more) on corners for bit = 1 then (* 2 bit)
          for to = (or (first more) (first corners))
          unless (or (logtest bit hidden) (< (%vlen (%v- to from)) 1d-12)) collect (%line-redge from to))))

(defun %edges-to-snap (entity)
  "The edges between the sides of ENTITY, each once."
  (if (eq :3dface (entity-handle-kind entity))
      (%edges-of-face-entity entity)
      (%distinct-pieces (loop for face in (%faces-to-draw-on entity)
                              append (loop for loop in (sface-loops face) append loop)))))

(defun %edges-to-pick (host entity)
  "The edges of ENTITY and the isolines on its round sides."
  (if (or (%solid-p entity) (%surface-p entity))
      (%solid-line-edges host (entity-handle-data entity))
      (%edges-to-snap entity)))

(defun %segments-of-edge (edge)
  "EDGE seen from above, as lines."
  (if (%straight-p edge)
      (list (list (%xy (redge-from edge)) (%xy (redge-to edge))))
      (let ((count (if (redge-curve edge) *outline-arc-steps* (max 2 (ceiling (* *outline-arc-steps* (/ (redge-sweep edge) +turn+)))))))
        (%chain->segments (loop for i from 0 to count collect (%xy (%redge-at edge (/ i count))))))))

(defun %outline-of-sides (host entity)
  (or (ignore-errors (loop for edge in (%edges-to-pick host entity) append (%segments-of-edge edge))) (%box-outline host entity)))

(defun %distance-to-sides (host entity point way)
  "How far POINT is from what ENTITY shows, seen along WAY; NIL when that is not known."
  (let ((edges (ignore-errors (%edges-to-pick host entity))))
    (when edges (loop for edge in edges minimize (nth-value 1 (%nearest-part edge point way))))))

;;; --- object snaps -------------------------------------------------------------------------------------------------

(defun %foot-on-edge (edge from)
  "The point of the line or the circle of EDGE where the way from FROM meets it at a right angle."
  (when (redge-curve edge)
    (let ((part (%nearest-part edge from))) (return-from %foot-on-edge (when (< 1d-9 part (- 1 1d-9)) (%redge-at edge part)))))
  (if (null (redge-centre edge))
      (let* ((way (%v- (redge-to edge) (redge-from edge))) (square (%dot-product way way)))
        (when (plusp square) (%v+ (redge-from edge) (%v* (/ (%dot-product way (%v- from (redge-from edge))) square) way))))
      (when (< (abs (- 1 (redge-ratio edge))) 1d-9)
        (let* ((axis (redge-axis edge)) (out (%v- from (redge-centre edge))) (flat (%v- out (%v* (%dot-product out axis) axis))) (radius (%vlen (redge-major edge))))
          (cond ((< 1d-9 (%vlen flat)) (%v+ (redge-centre edge) (%v* radius (%vunit flat))))
                ;; from the middle: BricsCAD finds nothing
                ((%bricscad-p) nil)
                (t (%v+ (redge-centre edge) (redge-major edge))))))))

(defun %touching-points (edge from)
  "The points of the circle of EDGE where a line from FROM touches it."
  (when (and (redge-centre edge) (< (abs (- 1 (redge-ratio edge))) 1d-9))
    (let* ((axis (redge-axis edge)) (out (%v- from (redge-centre edge))) (flat (%v- out (%v* (%dot-product out axis) axis)))
           (radius (%vlen (redge-major edge))) (distance (%vlen flat)))
      (when (< radius distance)
        (let* ((x (%vunit flat)) (y (%cross-product axis x)) (turn (acos (/ radius distance))))
          (loop for side in '(1 -1)
                collect (%v+ (redge-centre edge) (%v+ (%v* (* radius (cos turn)) x) (%v* (* side radius (sin turn)) y)))))))))

(defun %quadrants-of-edge (edge)
  "The points of a circle in the directions of the axes of its plane, or the ends of the axes of an ellipse, that are on EDGE."
  (when (redge-centre edge)
    (let* ((centre (redge-centre edge)) (axes (%plane-axes (redge-axis edge))) (radius (%vlen (redge-major edge)))
           (ways (if (< (abs (- 1 (redge-ratio edge))) 1d-9)
                     (loop for way in '((1 0 0) (0 1 0)) collect (%v* radius (%plane->world axes way)))
                     (list (redge-major edge) (%redge-minor edge)))))
      (loop for way in (append ways (mapcar (lambda (way) (%v* -1 way)) ways)) for point = (%v+ centre way)
            when (or (%whole-redge-p edge) (< (nth-value 1 (%nearest-part edge point)) 1d-6)) collect point))))

(defun %snap-points-of-sides (host entity mode point from)
  "The points that the snap MODE gives on the edges of ENTITY that are near POINT; the first ones first where several look the same."
  (let* ((way (%view-way host)) (aperture (%snap-aperture host)) (solid (%solid-p entity))
         (edges (remove-if (lambda (edge) (< aperture (nth-value 1 (%nearest-part edge point way)))) (%edges-to-snap entity)))
         (points (loop for edge in edges
                       for line = (null (redge-centre edge)) for whole = (%whole-redge-p edge)
                       append (case mode
                                (:end (unless whole (list (redge-from edge) (redge-to edge))))
                                (:mid (unless (or whole (and line (< (%vlen (%v- (redge-to edge) (redge-from edge))) +region-gap+))) (list (%redge-at edge 1/2))))
                                (:cen (unless line (list (redge-centre edge))))
                                (:qua (%quadrants-of-edge edge))
                                (:nea (list (%redge-at edge (%nearest-part edge point way))))
                                (:per (let ((foot (and from (%foot-on-edge edge from)))) (and foot (list foot))))
                                (:tan (unless solid (and from (%touching-points edge from))))))))
    (when (and (eq mode :cen) solid)
      (loop for face in (%solid-faces (entity-handle-data entity))
            when (and (eq :round (sface-kind face)) (zerop (sface-ring face))) do (push (sface-centre face) points)))
    ;; of a box seen from above, AutoCAD gives the points below, BricsCAD those on its top; both the circle below
    (let ((sign (if (and (%bricscad-p) (notany #'redge-centre edges)) -1 1)))
      (stable-sort points #'< :key (lambda (point) (* sign (%dot-product way point)))))))
