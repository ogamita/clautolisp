;;;; view-picks.lisp -- what points, windows, fences and object snaps find when the view is not that of the world from above: each
;;;; object is taken where the screen shows it, and a window is a rectangle of the screen.
;;;; Measured in AutoCAD 2022, BricsCAD V25 and V27: probes/sunset/probe-picks-in-views.lsp.

(in-package #:clautolisp.cador)

(defun %screen-place (host)
  "The function from a point of the world to its place (X Y) on the screen; NIL when the world is seen from above and not turned."
  (let* ((direction (%3d (or (ignore-errors (host-getvar host "VIEWDIR")) '(0 0 1))))
         (twist (%num (or (ignore-errors (host-getvar host "VIEWTWIST")) 0))))
    (unless (or (zerop (%vlen direction))
                (and (null *laid-down*)
                     (plusp (third direction)) (< (%vlen (%xy direction)) 1d-12) (< (abs (sin (/ twist 2))) 1d-12)))
      (let ((axes (%screen-axes direction twist)))
        (when *laid-down*
          (let ((down (%frame-inverse *laid-down*))) (setf axes (mapcar (lambda (axis) (%move-vector down axis)) axes)))
          (when (every (lambda (axis plan) (< (%vlen (%v- axis plan)) 1d-9)) axes '((1 0 0) (0 1 0))) (return-from %screen-place nil)))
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
            ((:3dsolid :region :3dface :surface :planesurface :extrudedsurface :revolvedsurface :sweptsurface :loftedsurface)
             (loop for edge in (ignore-errors (%edges-to-pick host entity))
                   append (if (or (redge-centre edge) (redge-curve edge))
                              (let ((count (if (redge-curve edge) *outline-arc-steps* (max 2 (ceiling (* *outline-arc-steps* (/ (redge-sweep edge) +turn+)))))))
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

(defun %seen-from-its-edge-p (host entity)
  "Whether ENTITY lies in a plane that the view shows as a line: OFFSET then does nothing, nor does BREAK of a circle on AutoCAD."
  (and (member (entity-handle-kind entity) '(:circle :arc :ellipse :lwpolyline))
       (< (abs (%dot-product (%vunit (%view-way host)) (%vunit (%3d (%group (entity-handle-data entity) 210 '(0 0 1)))))) 1d-9)))

(defun %nearest-as-seen (host entity point)
  "The point of ENTITY that the view shows nearest to POINT; that nearest in space, on a line that it shows as a point."
  (when (eq :line (entity-handle-kind entity))
    (let* ((data (entity-handle-data entity)) (from (%3d (%group data 10))) (to (%3d (%group data 11))) (way (%v- to from))
           (size (%dot-product way way)))
      (when (and (plusp size) (< (%vlen (%cross-product way (%vunit (%view-way host)))) (* 1d-9 (sqrt size))))
        (return-from %nearest-as-seen
          (%v+ from (%v* (max 0.0d0 (min 1.0d0 (/ (%dot-product (%v- point from) way) size))) way))))))
  (let ((best nil) (least nil) (edge (%curve-edge entity)))
    (dolist (edge (if edge (list edge) (loop for (a b) in (%lines-in-space host entity) collect (%line-redge a b))) best)
      (multiple-value-bind (part distance) (%nearest-part edge point (%view-way host))
        (when (or (null least) (< distance least)) (setf best (%redge-at edge part) least distance))))))

;;; --- The points of commands --------------------------------------------------------------------------------------------------
;;;
;;; A point that picks an object, and one that breaks it, is carried along the view to the object, and the side of OFFSET to its
;;; plane: probes/sunset/probe-edits-in-views.lsp, the same on the three products.

(defun %place-as-seen (host entity point)
  "The place (X Y) in the plan of the point of ENTITY that the view shows at POINT."
  (%xy (or (and (%screen-place host) (%nearest-as-seen host entity (%3d point))) point)))

(defun %on-the-plane-as-seen (host entity point)
  "POINT carried along the view to the plane of ENTITY; POINT when the view is along that plane."
  (let ((from (and (%screen-place host) (first (first (%lines-in-space host entity))))))
    (if (null from)
        point
        (let* ((normal (%3d (%group (entity-handle-data entity) 210 '(0 0 1)))) (way (%view-way host)) (across (%dot-product way normal)))
          (if (< (abs across) (* 1d-9 (%vlen way) (%vlen normal)))
              point
              (%v+ (%3d point) (%v* (/ (%dot-product (%v- from (%3d point)) normal) across) way)))))))

(defun %leaf-distance-on-screen (host entity here seen)
  "From the place HERE of the screen to what ENTITY shows, where the function SEEN puts its points; 0 in a text. NIL when it shows
nothing."
  (let ((segments (loop for (a b) in (%lines-in-space host entity) collect (list (funcall seen a) (funcall seen b)))))
    (cond ((null segments) nil)
          ((and (member (entity-handle-kind entity) '(:text :attrib :attdef :mtext)) (%point-inside-outline-p here segments)) 0.0d0)
          (t (loop for (a b) in segments minimize (%point-segment-distance here a b))))))

(defun %fence-meetings (host entity from to place)
  "((ALONG . POINT) ...): where the fence between the places FROM and TO of the screen meets what ENTITY shows, as points of the
world, and how far along the fence."
  (flet ((cross (u v) (- (* (first u) (second v)) (* (second u) (first v)))))
    (let ((way (%v- to from)) (met '()))
      (loop for (a b) in (%lines-in-space host entity)
            for start = (funcall place a) for side = (%v- (funcall place b) start) for turn = (cross way side)
            unless (<= (abs turn) (* 1d-12 (%vlen way) (%vlen side)))
              do (let* ((gap (%v- start from)) (along (/ (cross gap side) turn)) (part (/ (cross gap way) turn)))
                   (when (and (<= -1d-9 along (+ 1 1d-9)) (<= -1d-9 part (+ 1 1d-9))
                              ;; the corner between two segments counts once
                              (not (find along met :key #'car :test (lambda (x y) (< (abs (- x y)) 1d-9)))))
                     (push (cons along (%v+ a (%v* part (%v- b a)))) met))))
      met)))

(defun %fence-picks-on-screen (host points place)
  "%FENCE-PICKS for a fence through POINTS, which are places of the screen."
  (let ((picks '()) (entities (%selectable-entities host)))
    (loop for (from to) on points while to
          do (let ((met (loop for entity in entities
                              append (loop for (along . point) in (%fence-meetings host entity from to place)
                                           collect (list along entity (%xy point))))))
               (loop for (nil entity point) in (stable-sort (reverse met) #'< :key #'first)
                     do (push (cons entity point) picks))))
    (nreverse picks)))
