;;;; view-picks.lisp -- what points, windows, fences and object snaps find when the view is not that of the world from above: each
;;;; object is taken where the screen shows it, and a window is a rectangle of the screen.
;;;; Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-picks-in-views.lsp.

(in-package #:clautolisp.cador)

(defun %screen-place (host)
  "The function from a point of the world to its place (X Y) on the screen; NIL when the world is seen from above and not turned."
  (let* ((direction (%3d (or (ignore-errors (host-getvar host "VIEWDIR")) '(0 0 1))))
         (twist (%num (or (ignore-errors (host-getvar host "VIEWTWIST")) 0))))
    (unless (or (zerop (%vlen direction))
                (and (plusp (third direction)) (< (%vlen (%xy direction)) 1d-12) (< (abs (sin (/ twist 2))) 1d-12)))
      (let ((axes (%screen-axes direction twist)))
        (lambda (point) (let ((point (%3d point))) (mapcar (lambda (axis) (%dot-product axis point)) axes)))))))

;;; --- The lines of an object, in space ----------------------------------------------------------------------------------------

(defun %thick-segments (data segments)
  "SEGMENTS, with those at the other side of the thickness of DATA and the ones between."
  (let ((thickness (%num (%group data 39 0))))
    (if (zerop thickness)
        segments
        (let ((up (%v* thickness (%vunit (%3d (%group data 210 '(0 0 1)))))) (uprights '()))
          (loop for (a b) in segments
                do (pushnew a uprights :test #'equal) (pushnew b uprights :test #'equal))
          (append segments
                  (loop for (a b) in segments collect (list (%v+ a up) (%v+ b up)))
                  (loop for a in (nreverse uprights) collect (list a (%v+ a up))))))))

(defun %lines-in-space (host entity &key letters (depth 0))
  "The segments of the world that ENTITY shows. LETTERS: lines all along a text, not the box around it."
  (let ((data (entity-handle-data entity)) (kind (entity-handle-kind entity)))
    (labels ((group (code &optional default) (%group data code default))
             (chain (points) (%chain->segments (mapcar #'%3d points)))
             (from-plane (segments height)
               (let ((axes (%plane-axes (%vunit (%3d (group 210 '(0 0 1)))))))
                 (flet ((world (point) (%plane->world axes (list (first point) (second point) height))))
                   (loop for (a b) in segments collect (list (world a) (world b))))))
             (at-height (segments height)
               (loop for (a b) in segments collect (list (append (%xy a) (list height)) (append (%xy b) (list height)))))
             (height () (%num (or (third (group 10)) 0)))
             (from-above () (let ((box (%entity-bounding-box host entity)))
                              (at-height (%entity-outline host entity) (%num (or (third (first box)) 0)))))
             (parts (name affines)
               (let ((segments (loop for handle in (and name (< depth 32) (%block-entity-handles host name))
                                     for part = (cador-find-entity-by-handle host handle)
                                     when (and part (not (entity-handle-deleted-p part))
                                               (not (member (entity-handle-kind part) '(:attrib :vertex :seqend)))
                                               (or (not (eq :attdef (entity-handle-kind part))) (%constant-attdef-p part)))
                                       append (%lines-in-space host part :letters letters :depth (1+ depth)))))
                 (loop for affine in affines
                       append (loop for (a b) in segments collect (list (%apply-affine affine a) (%apply-affine affine b))))))
             (box-of (corners)
               (destructuring-bind (a b c d) corners (chain (list a b d c a)))))
      (or (case kind
            (:line (%thick-segments data (chain (list (group 10) (group 11)))))
            (:point (%thick-segments data (chain (list (group 10) (group 10)))))
            ((:ray :xline)
             (let ((from (%3d (group 10))) (way (%v* 1d6 (%3d (group 11)))))
               (chain (list (if (eq kind :ray) from (%v- from way)) (%v+ from way)))))
            ((:circle :arc) (%thick-segments data (from-plane (%entity-plane-outline host entity) (height))))
            (:lwpolyline (%thick-segments data (from-plane (%entity-plane-outline host entity) (%num (group 38 0)))))
            ((:solid :trace) (let ((corners (%plot-corners data)))
                               (%thick-segments data (chain (append corners (list (first corners)))))))
            ((:ellipse :spline :helix) (chain (%curve-points host entity)))
            (:polyline
             (if (logtest (+ 16 64) (group 70 0))
                 (loop for groups in (%mesh-faces host entity)
                       append (let ((corners (loop for code in '(10 11 12 13) for point = (%group groups code) when point collect point)))
                                (chain (append corners (list (first corners))))))
                 (chain (%curve-points host entity))))
            ((:3dsolid :region :3dface :surface :planesurface :extrudedsurface :revolvedsurface :sweptsurface)
             (loop for edge in (ignore-errors (%edges-to-pick host entity))
                   append (if (redge-centre edge)
                              (let ((count (max 2 (ceiling (* *outline-arc-steps* (/ (redge-sweep edge) +turn+))))))
                                (chain (loop for i from 0 to count collect (%redge-at edge (/ i count)))))
                              (chain (list (redge-from edge) (redge-to edge))))))
            (:insert
             (append (loop for attribute in (%entity-parts host entity)
                           when (and (eq :attrib (entity-handle-kind attribute))
                                     (not (logtest 1 (or (%entity-group-value attribute 70) 0))))
                             append (%lines-in-space host attribute :letters letters :depth (1+ depth)))
                     (parts (%com-string (group 2)) (%insert-affines host data))))
            ((:dimension :arc_dimension :large_radial_dimension)
             (parts (%com-string (group 2)) (list (%motion-affine (%translation 0 0 0)))))
            ((:text :attrib :attdef)
             (let ((corners (%text-corners entity)))
               (when (fourth corners)
                 (from-plane (if letters (%rows-of-letters corners 1) (box-of corners)) (height)))))
            (:leader (chain (%group-points data 10)))
            (:mline (loop for part in (ignore-errors (%mline-parts-lines host data))
                          for from = (%group part 10) for to = (%group part 11)
                          when (and from to) append (chain (list from to)))))
          (from-above)))))

;;; --- The screen --------------------------------------------------------------------------------------------------------------

(defun %segments-on-screen (host entity place &key letters)
  "What ENTITY shows, as segments of the screen, where PLACE puts them."
  (loop for (a b) in (%lines-in-space host entity :letters letters) collect (list (funcall place a) (funcall place b))))

(defun %curve-edge (entity)
  "The LINE, CIRCLE or ARC ENTITY without a thickness as an edge, or NIL."
  (let* ((data (entity-handle-data entity)) (axis (%vunit (%3d (%group data 210 '(0 0 1))))))
    (when (zerop (%num (%group data 39 0)))
      (case (entity-handle-kind entity)
        (:line (%line-redge (%3d (%group data 10)) (%3d (%group data 11))))
        ((:circle :arc)
         (let ((axes (%plane-axes axis)) (from (%num (%group data 50 0))) (arc (eq :arc (entity-handle-kind entity))))
           (%conic-redge (%plane->world axes (%3d (%group data 10))) (%v* (%num (%group data 40)) (first axes)) 1.0d0 axis
                         (if arc from 0.0d0)
                         (if arc (let ((sweep (mod (- (%num (%group data 51)) from) +turn+))) (if (zerop sweep) +turn+ sweep)) +turn+))))))))

(defun %distance-on-screen (host entity point place)
  "How far the place of POINT is on the screen from what ENTITY shows; 0 in a text."
  (let ((edge (%curve-edge entity)) (here (funcall place point)))
    (if edge
        (nth-value 1 (%nearest-part edge (%3d point) (%view-way host)))
        (let ((segments (%segments-on-screen host entity place)))
          (cond ((null segments) nil)
                ((and (member (entity-handle-kind entity) '(:text :attrib :attdef :mtext)) (%point-inside-outline-p here segments)) 0.0d0)
                (t (loop for (a b) in segments minimize (%point-segment-distance here a b))))))))

(defun %in-window-on-screen-p (host entity p1 p2 place crossing)
  "Whether ENTITY is in the window between the places P1 and P2 of the screen or, when CROSSING, shows something there."
  (let ((outline (%segments-on-screen host entity place :letters crossing)))
    (and outline (if crossing (%outline-crosses-window-p outline p1 p2) (%outline-in-window-p outline p1 p2)))))

(defun %nearest-as-seen (host entity point)
  "The point of ENTITY that the view shows nearest to POINT."
  (let ((best nil) (least nil) (edge (%curve-edge entity)))
    (dolist (edge (if edge (list edge) (loop for (a b) in (%lines-in-space host entity) collect (%line-redge a b))) best)
      (multiple-value-bind (part distance) (%nearest-part edge point (%view-way host))
        (when (or (null least) (< distance least)) (setf best (%redge-at edge part) least distance))))))
