;;;; bounding-box.lisp -- the box around an entity: GetBoundingBox, vle-getboundingbox, EXTMIN and EXTMAX, the
;;;; extents of ZOOM and the windows of selections.
;;;; Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-bounding-boxes.lsp and -2.lsp. The
;;;; products agree, but for what is said of the texts below.

(in-package #:clautolisp.cador)

(defvar *block-boxes* nil "The boxes of the blocks that were met, by name, while a drawing is measured.")

(defmacro with-block-boxes (() &body body)
  `(let ((*block-boxes* (or *block-boxes* (make-hash-table :test #'equalp)))) ,@body))

(defun %box-of-points (points)
  "((minx miny minz) (maxx maxy maxz)), or NIL without POINTS."
  (when points
    (list (reduce (lambda (a b) (mapcar #'min a b)) points)
          (reduce (lambda (a b) (mapcar #'max a b)) points))))

(defun %box-corners (box)
  (destructuring-bind ((x0 y0 z0) (x1 y1 z1)) box
    (loop for x in (list x0 x1)
          append (loop for y in (list y0 y1)
                       append (loop for z in (list z0 z1) collect (list x y z))))))

(defun %angle-in-ccw-sweep-p (angle start end)
  "True when ANGLE lies on the counter-clockwise sweep from START to END."
  (flet ((norm (a) (mod a (* 2 pi))))
    (<= (norm (- angle start)) (+ (norm (- end start)) 1d-12))))

(defun %elliptic-arc-points (centre u v start end)
  "The ends of the arc CENTRE + U cos t + V sin t, t from START to END, and its extreme points on each axis."
  (let ((full (>= (- end start) (- (* 2 pi) 1d-12))))
    (flet ((at (s) (%v+ centre (%v+ (%v* (cos s) u) (%v* (sin s) v)))))
      (list* (at start) (at end)
             (loop for ui in u for vi in v
                   for a = (if (and (zerop ui) (zerop vi)) 0.0d0 (atan vi ui))
                   append (loop for s in (list a (+ a pi))
                                when (or full (%angle-in-ccw-sweep-p s start end)) collect (at s)))))))

(defun %circle-points (centre radius start end)
  "Those of an arc in the plane of its entity."
  (%elliptic-arc-points centre (list radius 0.0d0 0.0d0) (list 0.0d0 radius 0.0d0) start end))

(defun %bulged-points (vertices closed)
  "The extreme points of the outline through VERTICES, each (POINT . BULGE), in the plane of the polyline."
  (loop for ((p . bulge) . more) on vertices
        for next = (cond (more (car (first more))) (closed (car (first vertices))))
        collect p
        when (and next (/= 0 bulge))
          append (let* ((dx (- (first next) (first p))) (dy (- (second next) (second p)))
                        (k (/ (- 1 (* bulge bulge)) (* 4 bulge)))
                        (centre (list (- (/ (+ (first p) (first next)) 2) (* k dy))
                                      (+ (/ (+ (second p) (second next)) 2) (* k dx)) (third p)))
                        (radius (%vlen (%v- p centre))))
                   (flet ((angle (q) (atan (- (second q) (second centre)) (- (first q) (first centre)))))
                     (cond ((zerop radius) '())
                           ((plusp bulge) (%circle-points centre radius (angle p) (angle next)))
                           (t (%circle-points centre radius (angle next) (angle p))))))))

(defun %curve-points (host entity)
  "Points all along the curve of ENTITY; NIL when it has no curve."
  (let ((curve (ignore-errors (%curve-of host entity))))
    (when curve
      (ignore-errors
       (let ((start (clautolisp.autolisp-host:curve-start-param curve))
             (end (clautolisp.autolisp-host:curve-end-param curve)))
         (loop for i from 0 to 512
               collect (%3d (clautolisp.autolisp-host:curve-point-at-param
                             curve (+ start (* (/ i 512) (- end start)))))))))))

;;; --- Texts ---------------------------------------------------------------------------------

(defun %constant-attdef-p (entity)
  (and (eq :attdef (entity-handle-kind entity)) (logtest 2 (or (%entity-group-value entity 70) 0))))

(defun %text-corners (entity &key (bricscad (%bricscad-p)) (margin 0))
  "The corners of a TEXT, ATTRIB or ATTDEF in its plane; NIL without a text. In BricsCAD it is the box of the ink, as
TEXTBOX has it; in AutoCAD it goes from the insertion point to where the next letter would begin. MARGIN, a part of
the height, is left around it."
  (let* ((kind (entity-handle-kind entity))
         ;; an ATTDEF shows its tag, a constant one its value
         (string (or (%com-string (%entity-group-value
                                   entity (if (and (eq kind :attdef) (not (%constant-attdef-p entity))) 2 1)))
                     ""))
         (height (%text-number entity 40 1.0d0))
         (turn (%text-number entity 50 0.0d0))
         (slant (tan (%text-number entity 51 0.0d0)))
         (flags (or (%entity-group-value entity 71) 0))
         (across (or (%entity-group-value entity 72) 0))
         (up (or (%entity-group-value entity (%text-vertical-code entity)) 0))
         (justified (or (/= 0 across) (/= 0 up)))
         ;; one between two points begins at the first
         (at (%3d (or (and justified (not (member across '(3 5))) (%entity-group-value entity 11)) (%entity-group-value entity 10)
                      '(0 0 0)))))
    (cond
      ((and (member kind '(:attrib :attdef)) (assoc 101 (entity-handle-data entity))) (funcall '%corners-of-lines entity))
      ((string= string "") '())
      ;; blanks have no ink: no box in BricsCAD, in AutoCAD the insertion point (probe-extents.lsp)
      ((every (lambda (char) (member char (list #\Space #\Tab (code-char 160)))) string)
       (unless bricscad (list at)))
      (t
      (multiple-value-bind (x0 y0 x1 y1 advance)
          (clautolisp.autolisp-runtime:text-ink-box string height :width-factor (%text-number entity 41 1.0d0)
                                                                  :bricscad bricscad)
        (let ((corners (if bricscad
                           ;; what the slant does to the first and to the last letter
                           (flet ((edge (index place)
                                    (nth place (multiple-value-list
                                                (clautolisp.autolisp-runtime:text-ink-box
                                                 (string (char string index)) height :bricscad t)))))
                             (let ((x0 (+ x0 (* slant (edge 0 1))))
                                   (x1 (+ x1 (* slant (edge (1- (length string)) 3)))))
                               (list (list x0 y0) (list x1 y0) (list x0 y1) (list x1 y1))))
                           (loop for (x y) in (list (list 0.0d0 y0) (list advance y0)
                                                    (list 0.0d0 y1) (list advance y1))
                                 collect (list (+ x (* slant y)) y))))
              (gap (* margin height)) (left x0) (low y0)
              (dx (case across ((1 4) (- (/ advance 2))) (2 (- advance)) (t 0.0d0)))
              (dy (cond ((eql across 4) (- (/ (+ y0 y1) 2)))
                        (t (case up (3 (- height)) (2 (- (/ height 2))) (1 (- y0)) (t 0.0d0)))))
              (c (cos turn)) (s (sin turn)))
          (loop for (u v) in (loop for (x y) in corners
                                   for (right up) in '((-1 -1) (1 -1) (-1 1) (1 1))
                                   collect (list (+ x (* gap right)) (+ y (* gap up))))
                collect (let ((x (+ u dx)) (y (+ v dy)))
                          ;; mirrored at the insertion point, or in BricsCAD at the corner of the ink
                          (when (logtest 2 flags) (setf x (if bricscad (- (* 2 (+ left dx)) x) (- x))))
                          (when (logtest 4 flags) (setf y (if bricscad (- (* 2 (+ low dy)) y) (- y))))
                          (list (+ (first at) (- (* x c) (* y s))) (+ (second at) (+ (* x s) (* y c)))
                                (third at))))))))))

(defun %mtext-corners (entity &key (margin 0) sides as-ink)
  "The corners of an MTEXT: as wide as it was given, or as its ink. MARGIN, a part of the height, is left around it, and
SIDES, lengths at its left, right, top and bottom."
  (let* ((height (%text-number entity 40 1.0d0))
         (given (%text-number entity 41 0.0d0))
         (attachment (or (%entity-group-value entity 71) 1))
         (at (%3d (or (%entity-group-value entity 10) '(0 0 0))))
         (axis (%entity-group-value entity 11))
         (normal (%3d (or (%entity-group-value entity 210) '(0 0 1))))
         (turn (%text-number entity 50 0.0d0)))
    (multiple-value-bind (width tall)
        (%mtext-extents (format nil "~{~A~}" (mapcar #'%com-string (append (%entity-groups entity 3)
                                                                           (%entity-groups entity 1))))
                        height given
                        :exact (eql 2 (%entity-group-value entity 73)) :factor (%text-number entity 44 1.0d0))
      (let* ((width (if (and (plusp given) (not (and as-ink width))) given (or width 0.0d0)))
             (gap (* margin height))
             (tall (if (and tall (plusp tall)) tall height))
             (u (if (and (consp axis) (/= 0 (%vlen (%3d axis))))
                    (%vunit (%3d axis))
                    (%plane->world (%plane-axes normal) (list (cos turn) (sin turn) 0.0d0))))
             (v (%cross-product normal u)))
        (multiple-value-bind (row column) (floor (1- (if (<= 1 attachment 9) attachment 1)) 3)
          (destructuring-bind (&optional (more-left 0) (more-right 0) (above 0) (below 0)) sides
            (let* ((left (- (* width (/ column 2)))) (top (* tall (/ row 2)))
                   (right (+ left width gap more-right)) (low (- top tall gap below))
                   (left (- left gap more-left)) (high (+ top gap above)))
              (loop for (x y) in (list (list left high) (list right high) (list left low) (list right low))
                    collect (%v+ at (%v+ (%v* x u) (%v* y v)))))))))))

;;; --- Hatches --------------------------------------------------------------------------------

(defun %hatch-loop-points (groups)
  "The points of one loop of a hatch, in its plane."
  (flet ((point (p) (list (%num (first p)) (%num (second p)) 0.0d0)))
    (if (logtest 2 (or (%group groups 92) 0))
        (let ((vertices '()))
          (dolist (pair groups)
            (case (car pair)
              (10 (push (cons (point (cdr pair)) 0.0d0) vertices))
              (42 (when vertices (setf (cdr (first vertices)) (%num (cdr pair)))))))
          (%bulged-points (nreverse vertices) t))
        (loop for ((code . value) . more) on groups
              when (eql code 72)
                append (let* ((edge (subseq more 0 (position 72 more :key #'car)))
                              (at (%group edge 10)))
                         (when at
                           (case value
                             (1 (list (point at) (point (%group edge 11))))
                             ((2 3)
                              (let* ((u (if (eql value 2)
                                            (list (%num (%group edge 40)) 0.0d0 0.0d0)
                                            (point (%group edge 11))))
                                     (ratio (if (eql value 2) 1.0d0 (%num (%group edge 40))))
                                     (v (list (- (* ratio (second u))) (* ratio (first u)) 0.0d0))
                                     (from (%num (%group edge 50 0.0d0))) (to (%num (%group edge 51 (* 2 pi)))))
                                ;; the angles of an edge that turns clockwise go the other way
                                (when (eql 0 (%group edge 73))
                                  (psetf from (- to) to (- from)))
                                (%elliptic-arc-points (point at) u v from to)))
                             (t (loop for (c . p) in edge when (eql c 10) collect (point p))))))))))

(defun %hatch-points (entity)
  (let ((z (%num (or (third (%entity-group-value entity 10)) 0.0d0))))
    (loop for groups in (%hatch-loops (entity-handle-data entity))
          append (loop for (x y) in (%hatch-loop-points groups) collect (list x y z)))))

;;; --- Blocks ---------------------------------------------------------------------------------

(defun %block-box (host name)
  "The box of what is in the block NAME, in its own coordinates; NIL without any. In AutoCAD a block with a RAY or an
XLINE has none, which is :UNBOUNDED."
  (multiple-value-bind (box found) (gethash name *block-boxes*)
    (if found
        box
        (progn
          ;; a block that holds itself ends here
          (setf (gethash name *block-boxes*) nil)
          (setf (gethash name *block-boxes*)
                (loop with points = '()
                      for handle in (%block-entity-handles host name)
                      for entity = (cador-find-entity-by-handle host handle)
                      for kind = (and entity (entity-handle-kind entity))
                      when (and entity (or (not (eq :attdef kind)) (%constant-attdef-p entity)))
                        do (if (and (not (%bricscad-p)) (%unbounded-p host entity))
                               (return :unbounded)
                               (setf points (append (%entity-bounding-box host entity) points)))
                      finally (return (%box-of-points points))))))))

(defun %unbounded-p (host entity)
  "Whether ENTITY goes on without an end."
  (case (entity-handle-kind entity)
    ((:ray :xline) t)
    (:insert (let ((name (%com-string (%entity-group-value entity 2))))
               (and name (not (%bricscad-p)) (eq :unbounded (%block-box host name)))))))

(defun %insert-points (host entity)
  "The corners of the box of the block where the INSERT puts them, and the attributes that are seen. (measured: a
block that is turned has the box of its box, and of several rows and columns only the first insert counts)"
  (let* ((data (entity-handle-data entity)) (name (%com-string (%group data 2)))
         (box (and name (%block-box host name))))
    (append (when (consp box)
              (let ((motion (%insert-motion host data)))
                (mapcar (lambda (corner) (%move-point motion corner)) (%box-corners box))))
            (loop for attribute in (%entity-parts host entity)
                  unless (logtest 1 (or (%entity-group-value attribute 70) 0))
                    append (%entity-bounding-box host attribute)))))

;;; --- Entities --------------------------------------------------------------------------------

(defun %all-group-points (entity codes)
  (loop for pair in (entity-handle-data entity)
        when (and (consp pair) (member (car pair) codes) (consp (cdr pair)))
          collect (%3d (cdr pair))))

(defun %polyline-points (host entity)
  "The points of an old POLYLINE, in its plane or, for one of space, a mesh or faces, in the world."
  (let ((flags (or (%entity-group-value entity 70) 0)) (vertices '()))
    (dolist (part (%entity-parts host entity))
      (let ((own (or (%entity-group-value part 70) 0)) (at (%entity-group-value part 10)))
        ;; neither what a face is made of nor the frame of a spline
        (when (and at (not (eql 128 (logand own 192))) (not (logtest 16 own)))
          (push (cons (%3d at) (%num (or (%entity-group-value part 42) 0.0d0))) vertices))))
    (setf vertices (nreverse vertices))
    (if (logtest 88 flags)
        (mapcar #'car vertices)
        (let ((z (%num (or (third (%entity-group-value entity 10)) 0.0d0))))
          (%bulged-points (loop for ((x y) . bulge) in vertices collect (cons (list x y z) bulge))
                          (logtest 1 flags))))))

(defun %lwpolyline-points (entity)
  (let ((z (%num (or (%entity-group-value entity 38) 0.0d0))) (vertices '()))
    (dolist (pair (entity-handle-data entity))
      (when (consp pair)
        (case (car pair)
          (10 (push (cons (list (%num (second pair)) (%num (third pair)) z) 0.0d0) vertices))
          (42 (when vertices (setf (cdr (first vertices)) (%num (cdr pair))))))))
    (%bulged-points (nreverse vertices) (logtest 1 (or (%entity-group-value entity 70) 0)))))

(defun %mline-points (entity)
  "The points of the lines of the MLINE at its vertices: the first distance 41 of each line, after its 74, along the
miter 13."
  (let ((at nil) (miter nil) (points '()) (next nil))
    (dolist (pair (entity-handle-data entity) points)
      (when (consp pair)
        (destructuring-bind (code . value) pair
          (case code
            (11 (setf at (%3d value)))
            (13 (setf miter (%3d value)))
            (74 (setf next t))
            (41 (when (and next at miter)
                  (push (%v+ at (%v* (%num value) miter)) points)
                  (setf next nil)))))))))

(defun %plane-points (host entity)
  "The points of an ENTITY whose coordinates are those of its plane; :WORLD for the others."
  (flet ((number (code default) (%num (or (%entity-group-value entity code) default))))
    (let ((centre (%entity-group-value entity 10)))
      (case (entity-handle-kind entity)
        ((:circle :arc)
         (and centre
              (if (eq :circle (entity-handle-kind entity))
                  (%circle-points (%3d centre) (number 40 0.0d0) 0.0d0 (* 2 pi))
                  (%circle-points (%3d centre) (number 40 0.0d0) (number 50 0.0d0) (number 51 (* 2 pi))))))
        (:lwpolyline (%lwpolyline-points entity))
        ((:solid :trace) (%all-group-points entity '(10 11 12 13)))
        ((:text :attrib :attdef) (%text-corners entity))
        (:hatch (%hatch-points entity))
        (:shape (%all-group-points entity '(10)))
        ((:pdfunderlay :pdfreference) (funcall '%underlay-corners host entity))
        (:polyline (if (logtest 88 (or (%entity-group-value entity 70) 0))
                       :world
                       (%polyline-points host entity)))
        (t :world)))))

(defun %world-points (host entity)
  (let ((data (entity-handle-data entity)))
    (case (entity-handle-kind entity)
      ((:line :3dface) (%all-group-points entity '(10 11 12 13)))
      (:point (%all-group-points entity '(10)))
      (:ellipse
       (let* ((centre (%3d (%group data 10))) (u (%3d (%group data 11)))
              (normal (%vunit (%3d (%group data 210 '(0 0 1)))))
              (v (%v* (%num (%group data 40 1.0d0)) (%cross-product normal u))))
         (%elliptic-arc-points centre u v (%num (%group data 41 0.0d0)) (%num (%group data 42 (* 2 pi))))))
      (:mtext (%mtext-corners entity))
      (:polyline (%polyline-points host entity))
      (:mline (%mline-points entity))
      ;; they have no end
      ((:ray :xline) '())
      (:leader (%all-group-points entity '(10)))
      (:tolerance (funcall '%tolerance-points host data))
      (:region (funcall '%region-box-points entity))
      (:sectionobject (funcall '%section-box-points entity))
      ((:3dsolid :body :surface :planesurface :extrudedsurface :revolvedsurface :sweptsurface :loftedsurface) (funcall '%solid-box-points entity))
      (:multileader (funcall '%multileader-points host data))
      (:acad_table (funcall '%table-points host data))
      (:insert (%insert-points host entity))
      ;; its place on the sheet, not what it shows
      (:viewport (mapcar (lambda (p) (append p (list 0.0d0))) (%viewport-corners entity)))
      ((:image :wipeout)
       ;; its boundary, when it is clipped: from the middle of the upper left pixel, down
       (let* ((at (%3d (%group data 10))) (size (%group data 13))
              (clip (and (eql 1 (%group data 280)) (logtest 4 (or (%group data 70) 0)) (not (eql 1 (%group data 290)))
                         (loop for (code . value) in data
                               when (eql code 14)
                                 collect (list (+ (first value) 0.5d0) (- (second size) (second value) 0.5d0))))))
         (loop for (x y) in (or clip (list '(0 0) (list (first size) 0) (list 0 (second size)) size))
               collect (%v+ at (%v+ (%v* x (%3d (%group data 11))) (%v* y (%3d (%group data 12))))))))
      ((:spline :helix)
       (or (%curve-points host entity) (%all-group-points entity '(10 11))))
      (t (or (let* ((name (and (%dimension-p entity) (%com-string (%group data 2))))
                    (box (and name (%block-box host name))))
               (and (consp box) box))
             (%all-group-points entity '(10 11 12 13)))))))

(defun %entity-points-of-box (host entity)
  (let* ((flat (%plane-points host entity))
         (normal (%3d (or (%entity-group-value entity 210) '(0 0 1))))
         (points (cond ((eq flat :world) (%world-points host entity))
                       ((equal normal '(0.0d0 0.0d0 1.0d0)) flat)
                       (t (let ((axes (%plane-axes normal)))
                            (mapcar (lambda (p) (%plane->world axes p)) flat)))))
         (thickness (and (or (listp flat) (member (entity-handle-kind entity) '(:line :point)))
                         (%entity-group-value entity 39))))
    (if (and (realp thickness) (/= 0 thickness))
        (append points (let ((up (%v* (%num thickness) normal))) (mapcar (lambda (p) (%v+ p up)) points)))
        points)))

(defun %entity-bounding-box (host entity)
  "((minx miny minz) (maxx maxy maxz)) in the world, or NIL for what has no box: a RAY, an XLINE, an empty text or block."
  (when (clautolisp.drawing:graphical-entity-p entity)
    (with-block-boxes () (%box-of-points (%entity-points-of-box host entity)))))

(defun %required-bounding-box (host entity)
  "What GetBoundingBox gives; without a box AutoCAD signals an error, and BricsCAD answers one that is inside out."
  (or (%entity-bounding-box host entity)
      (progn
        (clautolisp.autolisp-runtime:report-vendor-divergence
         "null-extents" "GetBoundingBox" "a RAY, an XLINE, an empty text or block" "it signals an error"
         "it gives 1e80 for the least and -1e80 for the greatest coordinates")
        (if (%bricscad-p)
            (list (make-list 3 :initial-element 1.0d80) (make-list 3 :initial-element -1.0d80))
            (%automation-error "Automation Error. ~A extents"
                               (if (with-block-boxes () (%unbounded-p host entity)) "Invalid" "Null"))))))
