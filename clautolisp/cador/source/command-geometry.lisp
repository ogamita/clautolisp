(in-package #:clautolisp.cador)

;;;; Geometry the command engine selects and edits by (alref Phase 4 S2).
;;;;
;;;; An entity's OUTLINE is a list of 2D segments: exact for lines and
;;;; straight polyline spans, a fine polygon for circles, arcs, ellipses
;;;; and bulged spans, and the bounding box as a last resort. Window
;;;; selection, crossing selection and picking an object by a point on it
;;;; are all answered from the outline.

(defmacro %with-triples (triples fast slow)
  "FAST where each of TRIPLES, (LIST X Y Z), is a list of three double floats, which X Y Z are then; SLOW otherwise. Points of solids are
such ones, and there are millions of them."
  (let ((tests '()) (bindings '()))
    (loop for (list x y z) in triples
          do (let ((rest (gensym)) (last (gensym)))
               (setf bindings (append bindings `((,x (car ,list)) (,rest (cdr ,list)) (,y (car ,rest)) (,last (cdr ,rest)) (,z (car ,last))))
                     tests (append tests `((typep ,x 'double-float) (typep ,y 'double-float) (typep ,z 'double-float) (null (cdr ,last)))))))
    `(let* ,bindings (if (and ,@tests) ,fast ,slow))))

(defun %v- (a b) (%with-triples ((a ax ay az) (b bx by bz)) (list (- ax bx) (- ay by) (- az bz)) (mapcar #'- a b)))

(defun %v+ (a b) (%with-triples ((a ax ay az) (b bx by bz)) (list (+ ax bx) (+ ay by) (+ az bz)) (mapcar #'+ a b)))

(defun %v* (k v)
  (if (typep k 'double-float)
      (%with-triples ((v x y z)) (list (* k x) (* k y) (* k z)) (mapcar (lambda (x) (* k x)) v))
      (mapcar (lambda (x) (* k x)) v)))

(defun %vlen (v)
  (%with-triples ((v x y z)) (sqrt (the (double-float 0.0d0) (+ (+ (* x x) (* y y)) (* z z)))) (sqrt (reduce #'+ (mapcar (lambda (x) (* x x)) v)))))

(defun %vunit (v)
  (let ((l (%vlen v)))
    (if (zerop l) v (%v* (/ 1.0d0 l) v))))

(defparameter *outline-arc-steps* 72
  "Segments per full turn when a curve is approximated by its outline.")

(defparameter *pick-tolerance* 1d-3
  "How far (drawing units) a picked point may lie from an object's outline.
The vendors use PICKBOX pixels; headless there are no pixels, and a point
ON the object -- what a driven command supplies -- is within this.")

(defun %num (x) (coerce x 'double-float))

(defun %xy (p) (list (%num (first p)) (%num (second p))))

(defun %arc-points (cx cy r a0 a1)
  "Points along the arc from A0 to A1 (radians, counter-clockwise)."
  (let* ((sweep (let ((s (- a1 a0))) (if (<= s 0) (+ s (* 2 pi)) s)))
         (n (max 2 (ceiling (* *outline-arc-steps* (/ sweep (* 2 pi)))))))
    (loop for i from 0 to n
          for a = (+ a0 (* sweep (/ i n)))
          collect (list (+ cx (* r (cos a))) (+ cy (* r (sin a)))))))

(defun %bulge-points (p q bulge)
  "Points along the span P->Q with BULGE (tan of a quarter of the sweep)."
  (if (< (abs bulge) 1d-12)
      (list p q)
      (let* ((sweep (* 4 (atan bulge)))
             (chord (%vlen (%v- q p)))
             (r (/ chord (* 2 (sin (/ sweep 2)))))
             (mid (%v* 0.5d0 (%v+ p q)))
             (dir (%vunit (%v- q p)))
             (normal (list (- (second dir)) (first dir)))
             (h (* r (cos (/ sweep 2))))
             (c (%v+ mid (%v* h normal)))
             (a0 (atan (- (second p) (second c)) (- (first p) (first c))))
             (n (max 2 (ceiling (* *outline-arc-steps* (/ (abs sweep) (* 2 pi)))))))
        (loop for i from 0 to n
              for a = (+ a0 (* sweep (/ i n)))
              collect (list (+ (first c) (* (abs r) (cos a)))
                            (+ (second c) (* (abs r) (sin a))))))))

(defun %polyline-outline-points (pairs closed)
  "Vertex/bulge PAIRS -> the outline's point chain."
  (let ((spans (if closed (append pairs (list (first pairs))) pairs))
        (points '()))
    (loop for ((p . b) (q . nil)) on spans while q
          do (let ((pts (%bulge-points p q (or b 0.0d0))))
               (setf points (append points (if points (rest pts) pts)))))
    (or points (mapcar #'car pairs))))

(defun %chain->segments (points)
  (loop for (a b) on points while b collect (list a b)))

(defun %long-segment (entity)
  "Two points far away on the RAY or XLINE ENTITY; a ray begins at its first point."
  (let ((from (%xy (%entity-group-value entity 10))) (way (%v* 1d6 (%xy (%entity-group-value entity 11)))))
    (list (if (eq :ray (entity-handle-kind entity)) from (%v- from way)) (%v+ from way))))

(defun %entity-outline (host entity)
  "ENTITY's outline as a list of 2D segments ((x y) (x y)), seen from above."
  (let* ((segments (%entity-plane-outline host entity))
         (normal (and segments (member (entity-handle-kind entity) '(:circle :arc :lwpolyline))
                      (%group (entity-handle-data entity) 210 nil))))
    (if (or (null normal) (and (zerop (first normal)) (zerop (second normal)) (plusp (third normal))))
        segments
        (let ((axes (%plane-axes (%vunit (%3d normal))))
              (height (%num (if (eq :lwpolyline (entity-handle-kind entity))
                                (%group (entity-handle-data entity) 38 0)
                                (or (third (%group (entity-handle-data entity) 10 nil)) 0)))))
          (flet ((world (point) (%xy (%plane->world axes (list (first point) (second point) height)))))
            (loop for (a b) in segments collect (list (world a) (world b))))))))

(defun %entity-plane-outline (host entity)
  "The outline of ENTITY in the coordinates of its groups."
  (let ((data (entity-handle-data entity)))
    (flet ((g (code &optional default)
             (let ((cell (assoc code data :test #'group-code-equal-p)))
               (if cell (cdr cell) default))))
      (case (entity-handle-kind entity)
        (:line (list (list (%xy (g 10)) (%xy (g 11)))))
        (:point (let ((p (%xy (g 10)))) (list (list p p))))
        ((:ray :xline) (list (%long-segment entity)))
        (:circle (let ((c (%xy (g 10))))
                   (%chain->segments (%arc-points (first c) (second c) (%num (g 40))
                                                  0.0d0 (* 2 pi)))))
        (:arc (let ((c (%xy (g 10))))
                (%chain->segments (%arc-points (first c) (second c) (%num (g 40))
                                               (%num (g 50)) (%num (g 51))))))
        (:lwpolyline
         (let ((pairs '()) (closed (logtest 1 (or (g 70) 0))))
           (dolist (pair data)
             (when (consp pair)
               (cond ((group-code-equal-p (car pair) 10)
                      (push (cons (%xy (cdr pair)) 0.0d0) pairs))
                     ((and pairs (group-code-equal-p (car pair) 42))
                      (setf (cdr (first pairs)) (%num (cdr pair)))))))
           (%chain->segments (%polyline-outline-points (nreverse pairs) closed))))
        ((:ellipse :spline :helix :polyline)
         (or (%chain->segments (mapcar #'%xy (%curve-points host entity)))
             (%box-outline host entity)))
        (:acad_table (or (funcall '%table-segments host data) (%box-outline host entity)))
        (:tolerance (or (funcall '%tolerance-outline host data) (%box-outline host entity)))
        ((:3dsolid :region :3dface :surface :planesurface :extrudedsurface :revolvedsurface :sweptsurface :loftedsurface)
         (funcall '%outline-of-sides host entity))
        (:multileader (or (funcall '%multileader-outline host data) (%box-outline host entity)))
        (t (%box-outline host entity))))))

(defun %box-outline (host entity)
  "The rectangle of the bounding box."
  (let ((box (%entity-bounding-box host entity)))
    (when box
      (destructuring-bind ((x0 y0 &rest r0) (x1 y1 &rest r1)) box
        (declare (ignore r0 r1))
        (%chain->segments (list (list x0 y0) (list x1 y0) (list x1 y1) (list x0 y1) (list x0 y0)))))))

(defun %point-in-rect-p (p x0 y0 x1 y1)
  (and (<= x0 (first p) x1) (<= y0 (second p) y1)))

(defun %segments-intersect-p (a b c d)
  "Whether the closed 2D segments AB and CD meet."
  (flet ((orient (p q r)
           (let ((v (- (* (- (first q) (first p)) (- (second r) (second p)))
                       (* (- (second q) (second p)) (- (first r) (first p))))))
             (cond ((> v 1d-12) 1) ((< v -1d-12) -1) (t 0))))
         (on (p q r)
           (and (<= (min (first p) (first q)) (first r) (max (first p) (first q)))
                (<= (min (second p) (second q)) (second r) (max (second p) (second q))))))
    (let ((o1 (orient a b c)) (o2 (orient a b d))
          (o3 (orient c d a)) (o4 (orient c d b)))
      (or (and (/= o1 o2) (/= o3 o4))
          (and (zerop o1) (on a b c)) (and (zerop o2) (on a b d))
          (and (zerop o3) (on c d a)) (and (zerop o4) (on c d b))))))

(defun %rect-corners (p1 p2)
  (values (min (first p1) (first p2)) (min (second p1) (second p2))
          (max (first p1) (first p2)) (max (second p1) (second p2))))

(defun %outline-in-window-p (outline p1 p2)
  "Window selection: the whole outline lies inside the rectangle."
  (multiple-value-bind (x0 y0 x1 y1) (%rect-corners p1 p2)
    (every (lambda (s) (and (%point-in-rect-p (first s) x0 y0 x1 y1)
                            (%point-in-rect-p (second s) x0 y0 x1 y1)))
           outline)))

(defun %outline-crosses-window-p (outline p1 p2)
  "Crossing selection: any of the outline inside, or crossing an edge."
  (multiple-value-bind (x0 y0 x1 y1) (%rect-corners p1 p2)
    (let ((edges (%chain->segments (list (list x0 y0) (list x1 y0) (list x1 y1)
                                         (list x0 y1) (list x0 y0)))))
      (some (lambda (s)
              (or (%point-in-rect-p (first s) x0 y0 x1 y1)
                  (%point-in-rect-p (second s) x0 y0 x1 y1)
                  (some (lambda (e) (%segments-intersect-p (first s) (second s)
                                                           (first e) (second e)))
                        edges)))
            outline))))

(defun %point-segment-distance (p a b)
  (let* ((ab (%v- b a)) (ap (%v- p a))
         (len2 (reduce #'+ (mapcar #'* ab ab)))
         (tt (if (zerop len2) 0 (max 0 (min 1 (/ (reduce #'+ (mapcar #'* ap ab)) len2))))))
    (%vlen (%v- p (%v+ a (%v* tt ab))))))

(defun %entity-point-distance (host entity p)
  "Distance from the point P to ENTITY as the view shows it:
exact for circles and arcs \(their outline is only a polygon), from the outline otherwise."
  (let ((place (funcall '%screen-place host)))
    (when place
      (return-from %entity-point-distance
        (or (funcall '%distance-on-screen host entity (%3d p) place) most-positive-double-float))))
  (let ((data (entity-handle-data entity)) (given p) (p (%xy p)))
    (flet ((g (code) (cdr (assoc code data :test #'group-code-equal-p))))
      (case (cond ((or (eq :insert (entity-handle-kind entity)) (%dimension-p entity)) :block)
                  ((funcall '%with-sides-p entity) :sides)
                  (t (let ((normal (g 210)))
                       (if (and normal (not (and (zerop (first normal)) (zerop (second normal)) (plusp (third normal)))))
                           :tilted
                           (entity-handle-kind entity)))))
        (:block (or (%nested-part host entity p) (%outline-distance host entity p)))
        (:sides (or (funcall '%distance-to-sides host entity (%3d given) (funcall '%view-way host)) (%outline-distance host entity p)))
        (:circle (abs (- (%vlen (%v- p (%xy (g 10)))) (%num (g 40)))))
        (:arc
         (let* ((c (%xy (g 10)))
                (a (atan (- (second p) (second c)) (- (first p) (first c))))
                (a0 (%num (g 50))) (a1 (%num (g 51)))
                (in (let ((s (mod (- a a0) (* 2 pi))) (e (mod (- a1 a0) (* 2 pi))))
                      (<= s e))))
           (if in
               (abs (- (%vlen (%v- p c)) (%num (g 40))))
               (reduce #'min (mapcar (lambda (s) (min (%vlen (%v- p (first s)))
                                                      (%vlen (%v- p (second s)))))
                                     (%entity-outline host entity))))))
        (t (%outline-distance host entity p))))))

(defun %outline-distance (host entity p)
  "From P to the outline of ENTITY; a text of one line is taken by its letters, that is anywhere in its box."
  (let ((outline (%entity-outline host entity)))
    (if (and (member (entity-handle-kind entity) '(:text :attrib :attdef)) (%point-inside-outline-p p outline))
        0.0d0
        (loop with least = most-positive-double-float
              for (a b) in outline
              do (setf least (min least (%point-segment-distance p a b)))
              finally (return least)))))

;;; --- The parts of blocks ----------------------------------------------------------------------------
;;;
;;; An affine map is (LINEAR . SHIFT): three rows and what is added.

(defun %motion-affine (motion &optional (shift '(0 0 0)))
  (cons (motion-linear motion)
        (%v+ shift (%v- (motion-target motion) (%move-vector motion (motion-base motion))))))

(defun %apply-affine (affine point)
  (%v+ (mapcar (lambda (row) (%dot-product row point)) (first affine)) (rest affine)))

(defun %compose-affine (outer inner)
  (let ((columns (apply #'mapcar #'list (first inner))))
    (cons (mapcar (lambda (row) (mapcar (lambda (column) (%dot-product row column)) columns)) (first outer))
          (%apply-affine outer (rest inner)))))

(defun %point-under (affine p)
  "The 2D point, at the height 0 of a block, that AFFINE puts above or below P; NIL when it stands upright."
  (destructuring-bind ((a b x) (c d y) row) (mapcar (lambda (row s) (list (first row) (second row) s))
                                                    (first affine) (rest affine))
    (declare (ignore row))
    (let ((area (- (* a d) (* b c))) (u (- (first p) x)) (v (- (second p) y)))
      (unless (< (abs area) 1d-12)
        (list (/ (- (* d u) (* b v)) area) (/ (- (* a v) (* c u)) area))))))

(defun %insert-affines (host data)
  "The maps of an INSERT, one for each of its rows and columns; the first one is that of its matrix."
  (let* ((motion (%insert-motion host data))
         (rows (max 1 (%group data 71 1))) (columns (max 1 (%group data 70 1)))
         (axes (%plane-axes (%vunit (%3d (%group data 210 '(0 0 1))))))
         (angle (%num (%group data 50 0))))
    (when (< 10000 (* rows columns)) (setf rows 1 columns 1))
    (loop for row below rows
          append (loop for column below columns
                       collect (let ((x (* column (%num (%group data 44 0)))) (y (* row (%num (%group data 45 0)))))
                                 (%motion-affine motion (%plane->world axes (list (- (* x (cos angle)) (* y (sin angle)))
                                                                                  (+ (* x (sin angle)) (* y (cos angle)))
                                                                                  0.0d0))))))))

(defun %nested-part (host entity p &optional (outer '(((1.0d0 0.0d0 0.0d0) (0.0d0 1.0d0 0.0d0) (0.0d0 0.0d0 1.0d0)) 0.0d0 0.0d0 0.0d0))
                                    (depth 0) (place (funcall '%screen-place host)))
  "(values DISTANCE PART CONTAINERS AFFINE): what of ENTITY is nearest to the point P, on the screen where PLACE, that of
%SCREEN-PLACE, puts the points of the world, or from above without one: a part of its block, one of
its attributes, or the vertex where the segment of an old polyline begins. OUTER puts ENTITY in the world, AFFINE
the PART, the CONTAINERS are the inserts around it, the innermost first. NIL when it shows nothing."
  (let ((best nil) (data (entity-handle-data entity)) (here (if place (funcall place p) (%point-under outer p))))
    (labels ((offer (distance part containers affine)
               (when (and distance (or (null best) (< distance (- (first best) 1d-12))))
                 (setf best (list distance part containers affine))))
             (scale (affine) (%vlen (mapcar #'first (first affine))))
             (seen (point) (funcall place (%apply-affine outer point)))
             (offer-leaf (leaf distance)
               ;; DISTANCE, a function, gives the one from above
               (if place
                   (offer (funcall '%leaf-distance-on-screen host leaf here #'seen) leaf '() outer)
                   (let ((distance (funcall distance)))
                     (unless (= distance most-positive-double-float) (offer (* (scale outer) distance) leaf '() outer)))))
             (parts-of-block (name affines)
               (let ((parts (reverse (loop for handle in (and name (%block-entity-handles host name))
                                           for part = (cador-find-entity-by-handle host handle)
                                           when (and part (not (entity-handle-deleted-p part))
                                                     (not (member (entity-handle-kind part) '(:attrib :vertex :seqend)))
                                                     (or (not (eq :attdef (entity-handle-kind part)))
                                                         (%constant-attdef-p part)))
                                             collect part))))
                 (dolist (affine affines)
                   (let ((affine (%compose-affine outer affine))
                         (first (%compose-affine outer (first affines))))
                     (dolist (part parts)
                       (multiple-value-bind (distance leaf containers inner)
                           (%nested-part host part p affine (1+ depth) place)
                         (when distance
                           (offer distance leaf (append containers (list entity)) (if containers inner first))))))))))
      (cond
        ((or (null here) (< 32 depth)))
        ((eq :insert (entity-handle-kind entity))
         (dolist (attribute (%entity-parts host entity))
           (unless (or (not (eq :attrib (entity-handle-kind attribute)))
                       (logtest 1 (or (%entity-group-value attribute 70) 0)))
             (offer-leaf attribute (lambda () (%outline-distance host attribute here)))))
         (parts-of-block (%com-string (%group data 2)) (%insert-affines host data)))
        ((%dimension-p entity)
         (parts-of-block (%com-string (%group data 2)) (list (%motion-affine (%translation 0 0 0)))))
        ((and (eq :polyline (entity-handle-kind entity)) (not (logtest 80 (or (%entity-group-value entity 70) 0))))
         (let* ((vertices (remove-if-not (lambda (part)
                                           (and (eq :vertex (entity-handle-kind part))
                                                (not (logtest 16 (or (%entity-group-value part 70) 0)))))
                                         (%entity-parts host entity)))
                (closed (logtest 1 (or (%entity-group-value entity 70) 0))))
           (loop for (vertex next) on vertices
                 for to = (or next (and closed (first vertices)))
                 when to
                   do (let ((chain (%polyline-outline-points
                                    (list (cons (%xy (%entity-group-value vertex 10))
                                                (%num (or (%entity-group-value vertex 42) 0)))
                                          (cons (%xy (%entity-group-value to 10)) 0.0d0))
                                    nil)))
                        (when place
                          (setf chain
                                (mapcar #'seen
                                        (if (logtest 8 (or (%entity-group-value entity 70) 0))
                                            (list (%3d (%entity-group-value vertex 10)) (%3d (%entity-group-value to 10)))
                                            (let ((axes (%plane-axes (%vunit (%3d (%group data 210 '(0 0 1))))))
                                                  (height (%num (or (third (%entity-group-value vertex 10)) 0))))
                                              (loop for (x y) in chain collect (%plane->world axes (list x y height))))))))
                        (loop for (a b) on chain
                              while b
                              do (offer (* (if place 1 (scale outer)) (%point-segment-distance here a b)) vertex '() outer))))))
        (t (offer-leaf entity (lambda () (%entity-point-distance host entity here))))))
    (values-list best)))

(defun %selectable-entities (host)
  "Live main-space entities (no subentities), NEWEST first -- the vendors
pick the topmost of objects under the pick point."
  (let ((drawing (cador-active-drawing host)))
    (loop for handle in (clautolisp.drawing:drawing-creation-order drawing)
          for entity = (clautolisp.drawing:find-entity drawing handle)
          when (and entity
                    (not (entity-handle-deleted-p entity))
                    (main-space-entity-p entity)
                    ;; not a LAYOUT or another object, which can have points
                    (clautolisp.drawing:graphical-entity-p entity)
                    (not (member (entity-handle-kind entity) '(:attrib :vertex :seqend))))
            collect entity)))

(defun %pick-entity (host point)
  "The newest entity whose outline passes within *PICK-TOLERANCE* of POINT."
  (find-if (lambda (e) (<= (%entity-point-distance host e point) *pick-tolerance*))
           (%selectable-entities host)))

;;; What a crossing window meets: the parts of an insert or a dimension, the letters of a text, not the box around
;;; them (AutoCAD 2022, probe-stretch-2.lsp and probe-stretch-3.lsp).

(defparameter *kinds-in-parts*
  '(:insert :dimension :arc_dimension :large_radial_dimension :text :mtext :attrib :attdef :leader :mline)
  "What shows less than its box.")

(defun %rows-of-letters (corners rows)
  "Lines along the text with these CORNERS, lower and upper ones in either order: four in each of its ROWS."
  (when corners
    (destructuring-bind (a b c d) (mapcar #'%xy corners)
      (let ((n (* 4 rows)))
        (loop for i from 0 to n
              for part = (/ i n)
              collect (list (%v+ a (%v* part (%v- c a))) (%v+ b (%v* part (%v- d b)))))))))

(defun %shown-segments (host entity &optional (depth 0))
  "The 2D segments ENTITY shows, seen from above."
  (labels ((mapped (segments affine)
             (flet ((at (p) (%xy (%apply-affine affine (list (first p) (second p) 0.0d0)))))
               (loop for (a b) in segments collect (list (at a) (at b)))))
           (block-parts (name affines)
             (let ((segments (loop for handle in (and name (%block-entity-handles host name))
                                   for part = (cador-find-entity-by-handle host handle)
                                   when (and part (not (entity-handle-deleted-p part))
                                             (not (member (entity-handle-kind part) '(:attrib :vertex :seqend)))
                                             (or (not (eq :attdef (entity-handle-kind part))) (%constant-attdef-p part)))
                                     append (%shown-segments host part (1+ depth)))))
               (loop for affine in affines append (mapped segments affine)))))
    (let ((data (entity-handle-data entity)))
      (case (and (< depth 32) (entity-handle-kind entity))
        (:insert
         (append (loop for attribute in (%entity-parts host entity)
                       when (and (eq :attrib (entity-handle-kind attribute))
                                 (not (logtest 1 (or (%entity-group-value attribute 70) 0))))
                         append (%shown-segments host attribute (1+ depth)))
                 (block-parts (%com-string (%group data 2)) (%insert-affines host data))))
        ((:dimension :arc_dimension :large_radial_dimension)
         (block-parts (%com-string (%group data 2)) (list (%motion-affine (%translation 0 0 0)))))
        ((:text :attrib :attdef)
         (let ((corners (%text-corners entity)))
           (if (fourth corners) (%rows-of-letters corners 1) (%entity-outline host entity))))
        (:mtext
         (let* ((corners (%mtext-corners entity :as-ink t)) (height (%text-number entity 40 1.0d0))
                (tall (if corners (%vlen (%v- (third corners) (first corners))) 0)))
           (%rows-of-letters corners (if (plusp height) (max 1 (min 100 (ceiling tall height))) 1))))
        (:leader (%chain->segments (mapcar #'%xy (%group-points data 10))))
        (:mline (or (ignore-errors
                     (loop for part in (%mline-parts-lines host data)
                           for from = (%group part 10) for to = (%group part 11)
                           when (and from to) collect (list (%xy from) (%xy to))))
                    (%entity-outline host entity)))
        (t (%entity-outline host entity))))))

(defun %crosses-window-p (host entity p1 p2)
  "Whether ENTITY shows something in the window with the corners P1 and P2, or on its edge."
  (if (or (member (entity-handle-kind entity) *kinds-in-parts*) (funcall '%with-sides-p entity))
      (%shown-in-window-p host entity p1 p2)
      (%outline-crosses-window-p (%entity-outline host entity) p1 p2)))

(defun %shown-in-window-p (host entity p1 p2)
  "The parts are looked at only when the box does not tell."
  (let ((box (%entity-bounding-box host entity)))
    (and box
         (multiple-value-bind (x0 y0 x1 y1) (%rect-corners p1 p2)
           (destructuring-bind ((bx0 by0 &rest r0) (bx1 by1 &rest r1)) box
             (declare (ignore r0 r1))
             (cond ((or (< x1 bx0) (< bx1 x0) (< y1 by0) (< by1 y0)) nil)
                   ((and (<= x0 bx0) (<= bx1 x1) (<= y0 by0) (<= by1 y1)) t)
                   (t (%outline-crosses-window-p (%shown-segments host entity) p1 p2))))))))

(defun %window-selection (host p1 p2 crossing &aux (place (funcall '%screen-place host)))
  (when place (setf p1 (funcall place p1) p2 (funcall place p2)))
  (remove-if-not (lambda (e)
                   (cond (place (funcall '%in-window-on-screen-p host e p1 p2 place crossing))
                         (crossing (%crosses-window-p host e p1 p2))
                         (t (%outline-in-window-p (if (funcall '%with-sides-p e) (%box-outline host e) (%entity-outline host e)) p1 p2))))
                 (reverse (%selectable-entities host))))
