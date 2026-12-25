;;;; command-trim-curves.lisp -- TRIM, EXTEND and BREAK of old polylines, splines and MLINEs, and the edges that are
;;;; made of several curves. Measured in AutoCAD 2022, BricsCAD V25.2 and V27: probes/sunset/probe-trim-extend-4.lsp.
;;;;
;;;; An old polyline and an MLINE have a twin, an entity that is not in the drawing: a light polyline through the
;;;; same points, for the places of command-trim.lisp. The place on a spline is its parameter.

(in-package #:clautolisp.cador)

(defun %made-entity (entity kind data)
  "An entity that is not in the drawing, with the name of ENTITY."
  (make-entity-handle :id (entity-handle-id entity) :kind kind :data data))

;;; --- Old polylines and MLINEs --------------------------------------------------------------------------------

(defun %twin-polyline (entity vertices closed elevation normal)
  "The light polyline through VERTICES, ((POINT BULGE FROM-WIDTH TO-WIDTH) ...)."
  (%made-entity entity :lwpolyline
                (append (list (cons 0 "LWPOLYLINE") (cons 100 "AcDbEntity") (cons 100 "AcDbPolyline")
                              (cons 90 (length vertices)) (cons 70 (if closed 1 0)) (cons 38 elevation))
                        (loop for (point bulge from to) in vertices
                              append (list (cons 10 (%xy point)) (cons 40 from) (cons 41 to) (cons 42 bulge)))
                        (list (cons 210 normal)))))

(defun %old-polyline-twin (host entity &optional opened)
  "The twin of the POLYLINE ENTITY, NIL for a mesh. OPENED: a closed one comes back to its start as an open one."
  (let* ((data (entity-handle-data entity)) (flags (%group data 70 0)) (three-d (logtest 8 flags)) (closed (logtest 1 flags)))
    (unless (logtest (+ 16 64) flags)
      (let ((vertices (loop for part in (%polyline-parts host entity)
                            collect (list (%group part 10) (if three-d 0.0d0 (%num (%group part 42 0.0d0)))
                                          (%num (%group part 40 0.0d0)) (%num (%group part 41 0.0d0))))))
        (when (rest vertices)
          (%twin-polyline entity
                          (if (and closed opened)
                              (append vertices (list (list (first (first vertices)) 0.0d0 0.0d0 0.0d0)))
                              vertices)
                          (and closed (not opened))
                          (if three-d 0.0d0 (%num (or (third (%group data 10)) 0)))
                          (if three-d (list 0.0d0 0.0d0 1.0d0) (%3d (%group data 210 '(0 0 1))))))))))

(defun %places-of-part (form from to)
  "The places of the vertices that %POLYLINE-PART gives."
  (multiple-value-bind (spans closed) (%spans-of form)
    (let* ((count (length spans))
           (first (if closed (floor from) (max 0 (min (1- count) (floor from)))))
           (last (if closed (1- (ceiling to)) (max 0 (min (1- count) (1- (ceiling to)))))))
      (append (loop for k from first to last
                    for start = (if (= k first) from k)
                    when (< 1d-9 (- (if (= k last) to (1+ k)) start)) collect start)
              (list to)))))

(defun %put-polyline-part (host target source form from to)
  "Make the POLYLINE TARGET the part of the POLYLINE SOURCE, whose twin is FORM, between two places."
  (let* ((parts (coerce (%polyline-parts host source) 'vector)) (count (length parts))
         (spans (length (%spans-of form))) (closed (nth-value 1 (%spans-of form)))
         (vertices (nth-value 1 (%split-lwpolyline (%polyline-part form from to))))
         (flags (%group (entity-handle-data source) 70 0)))
    (flet ((vertex (groups place)
             (let* ((i (if closed (floor place) (max 0 (min (1- spans) (floor place)))))
                    (template (aref parts (mod i count))) (next (aref parts (mod (1+ i) count)))
                    (z (%between-numbers (third (%3d (%group template 10))) (third (%3d (%group next 10))) (- place i))))
               (%put-group (%vertex-with (copy-tree template) (logand 32 (%group template 70 0))
                                         10 (append (%xy (%group groups 10)) (list (%num z)))
                                         40 (%num (%group groups 40 0.0d0)) 41 (%num (%group groups 41 0.0d0))
                                         42 (%num (%group groups 42 0.0d0)))
                           330 (entity-handle-id target)))))
      (let ((new (mapcar #'vertex vertices (%places-of-part form from to)))
            (data (%put-group (copy-tree (entity-handle-data source)) 70 (logandc2 flags 7))))
        (when (%group data 75) (setf data (%put-group data 75 0)))
        (%set-polyline-run host target new)
        (%become target :polyline data)))))

(defun %mline-parts (data)
  "(values HEAD VERTICES) of the groups of an MLINE: a vertex is its groups from its 11 on."
  (let ((from (member 11 data :key #'car)) (vertices '()))
    (dolist (pair from)
      (if (eql 11 (car pair)) (push (list pair) vertices) (push pair (first vertices))))
    (values (ldiff data from) (mapcar #'reverse (nreverse vertices)))))

(defun %mline-distances (vertex)
  "The distances of the lines of an MLINE along the miter of VERTEX."
  (loop for (pair next) on vertex when (and (eql 74 (car pair)) (eql 41 (car next))) collect (%num (cdr next))))

(defun %mline-twin (entity)
  "The twin of an MLINE, through its points; NIL for a closed one."
  (let* ((data (entity-handle-data entity)) (vertices (nth-value 1 (%mline-parts data))))
    (unless (or (logtest 2 (%group data 71 0)) (null (rest vertices)))
      (%twin-polyline entity (loop for vertex in vertices collect (list (%group vertex 11) 0.0d0 0.0d0 0.0d0))
                      nil 0.0d0 (list 0.0d0 0.0d0 1.0d0)))))

(defun %mline-lines (entity)
  "The lines of an MLINE, as entities that are not in the drawing."
  (let* ((data (entity-handle-data entity)) (vertices (nth-value 1 (%mline-parts data)))
         (rows (loop for vertex in vertices
                     collect (loop for distance in (%mline-distances vertex)
                                   collect (%v+ (%3d (%group vertex 11)) (%v* distance (%3d (%group vertex 13))))))))
    (loop for (from to) on (if (logtest 2 (%group data 71 0)) (append rows (list (first rows))) rows)
          while to
          append (loop for a in from for b in to collect (%made-line entity a b)))))

(defun %made-line (entity from to)
  (%made-entity entity :line (list (cons 0 "LINE") (cons 10 from) (cons 11 to))))

(defun %mline-part (entity from to)
  "The data of the MLINE ENTITY between two places. AutoCAD keeps the group 10; BricsCAD says of each line that is
cut at its start how long it is."
  (%report-edit-option "TRIM of an MLINE" "the group 10 stays, and a line that is cut at its start has two parameters"
                       "the group 10 is the new start, and a line that is cut has its length as a third parameter")
  (multiple-value-bind (head vertices) (%mline-parts (entity-handle-data entity))
    (let* ((vertices (coerce vertices 'vector)) (last-place (1- (length vertices)))
           (places (append (list from) (loop for k from (1+ (floor from)) below to collect k) (list to))))
      (labels ((point (i) (%3d (%group (aref vertices i) 11)))
               (segment (place) (min (1- last-place) (floor place)))
               (at (place)
                 (let ((i (segment place))) (%v+ (point i) (%v* (- place i) (%v- (point (1+ i)) (point i))))))
               (lines (distances count length)
                 (loop for distance in distances
                       append (append (list (cons 74 count) (cons 41 (%num distance)))
                                      (when (< 1 count) (list (cons 41 0.0d0)))
                                      (when (< 2 count) (list (cons 41 (%num length))))
                                      (list (cons 75 0)))))
               (square (place i)
                 ;; the vertex at PLACE inside the segment I: (values GROUPS DISTANCES)
                 (let* ((way (%vunit (%v- (point (1+ i)) (point i)))) (left (list (- (second way)) (first way) 0.0d0))
                        (vertex (aref vertices i)) (part (%dot-product (%3d (%group vertex 13)) left)))
                   (values (list (cons 11 (mapcar #'%num (at place))) (cons 12 way)
                                 (cons 13 (mapcar (lambda (x) (if (zerop x) 0.0d0 x)) left)))
                           (mapcar (lambda (distance) (* distance part)) (%mline-distances vertex))))))
        (let ((new (loop for (place next) on places
                         for cut-after = (and next (= next to) (< to last-place))
                         for length = (if next (%vlen (%v- (at next) (at place))) 0)
                         collect (cond
                                   ;; the end that is cut
                                   ((and (null next) (< to last-place))
                                    (multiple-value-bind (groups distances) (square place (1- (ceiling place)))
                                      (append groups (lines distances 1 0))))
                                   ((and (= place from) (< 0 from))
                                    (multiple-value-bind (groups distances) (square place (segment place))
                                      (append groups (lines distances (if (or cut-after (%command-bricscad-p)) 3 2) length))))
                                   (cut-after
                                    (let ((vertex (aref vertices place)))
                                      (append (ldiff vertex (member 74 vertex :key #'car))
                                              (lines (%mline-distances vertex) 3 length))))
                                   (t (aref vertices place))))))
          (setf head (%put-group (copy-tree head) 72 (length new)))
          (when (%command-bricscad-p) (setf head (%put-group head 10 (mapcar #'%num (at from)))))
          (append head (apply #'append new)))))))

;;; --- Splines -------------------------------------------------------------------------------------------------

(defstruct (spline-form (:conc-name sf-)) degree knots controls rational)

(defun %spline-form (entity)
  "The degree, the knots and the control points, (X Y Z W) with their weights, of a SPLINE; NIL without them."
  (%data-spline-form (entity-handle-data entity)))

(defun %data-spline-form (data)
  "%SPLINE-FORM of the groups DATA."
  (let* ((points (%group-values data 10)) (degree (%group data 71 3))
         (weights (mapcar #'%num (%group-values data 41))) (knots (map 'vector #'%num (%group-values data 40)))
         (weights (if (= (length weights) (length points)) weights (make-list (length points) :initial-element 1.0d0))))
    (when (and points (< 0 degree (length points)) (= (length knots) (+ 1 degree (length points))))
      (make-spline-form :degree degree :knots knots
                        :controls (map 'vector (lambda (point weight) (append (%v* weight (%3d point)) (list weight)))
                                       points weights)
                        :rational (notevery (lambda (weight) (= weight (first weights))) weights)))))

(defun %spline-ends (form)
  "(values FROM TO): the parameters where the spline begins and ends."
  (values (aref (sf-knots form) (sf-degree form)) (aref (sf-knots form) (length (sf-controls form)))))

(defun %spline-span (form u)
  "The index of the knot before U, of those where the spline is; the next one is after it."
  (let ((knots (sf-knots form)))
    (or (loop for k from (1- (length (sf-controls form))) downto (sf-degree form)
              when (and (<= (aref knots k) u) (< (aref knots k) (aref knots (1+ k)))) return k)
        (loop for k from (sf-degree form) when (< (aref knots k) (aref knots (1+ k))) return k))))

(defun %blossom (form span arguments)
  "The polar form of the piece SPAN of the spline at ARGUMENTS, as many as its degree: (X Y Z W)."
  (let* ((degree (sf-degree form)) (knots (sf-knots form))
         (points (make-array (1+ degree) :initial-contents (loop for j from (- span degree) to span
                                                                 collect (aref (sf-controls form) j)))))
    (loop for argument in arguments for r from 1
          do (loop for j from degree downto r
                   for i = (+ j (- span degree))
                   for low = (aref knots i) for high = (aref knots (+ i 1 (- degree r)))
                   for part = (/ (- argument low) (- high low))
                   do (setf (aref points j) (mapcar (lambda (a b) (+ (* (- 1 part) a) (* part b)))
                                                    (aref points (1- j)) (aref points j)))))
    (aref points degree)))

(defun %spline-point (form u)
  (let ((point (%blossom form (%spline-span form u) (make-list (sf-degree form) :initial-element u))))
    (mapcar (lambda (x) (/ x (fourth point))) (subseq point 0 3))))

(defun %spline-end-derivatives (form at-end)
  "(values POINT FIRST SECOND) at an end of a spline without weights."
  (multiple-value-bind (from to) (%spline-ends form)
    (let* ((u (if at-end to from)) (span (%spline-span form u)) (degree (sf-degree form))
           (a (aref (sf-knots form) span)) (b (aref (sf-knots form) (1+ span))) (h (- b a)))
      (flet ((at (&rest others)
               (subseq (%blossom form span (append others (make-list (- degree (length others)) :initial-element u))) 0 3)))
        (values (at)
                (%v* (/ degree h) (%v- (at b) (at a)))
                (if (< degree 2)
                    (list 0.0d0 0.0d0 0.0d0)
                    (%v* (/ (* degree (1- degree)) (* h h)) (%v+ (%v- (at b b) (%v* 2 (at a b))) (at a a)))))))))

(defun %spline-past-end (form at-end)
  "The function of the parameter past an end of the spline: both products go on with the first two derivatives."
  (multiple-value-bind (point first second) (%spline-end-derivatives form at-end)
    (multiple-value-bind (from to) (%spline-ends form)
      (let ((end (if at-end to from)))
        (lambda (u) (let ((h (- u end))) (%v+ point (%v+ (%v* h first) (%v* (* 0.5d0 h h) second)))))))))

(defun %spline-piece (form from to)
  "(values KNOTS CONTROLS) of the spline between two parameters inside it."
  (let* ((degree (sf-degree form))
         (knots (coerce (append (make-list (1+ degree) :initial-element from)
                                (loop for knot across (sf-knots form)
                                      when (< (+ from 1d-9) knot (- to 1d-9)) collect knot)
                                (make-list (1+ degree) :initial-element to))
                        'vector)))
    (values (coerce knots 'list)
            (loop for i from 0 below (- (length knots) degree 1)
                  for k = (loop for k from i to (+ i degree)
                                when (< (aref knots k) (aref knots (1+ k))) return k)
                  for middle = (/ (+ (aref knots k) (aref knots (1+ k))) 2)
                  collect (%blossom form (%spline-span form middle)
                                    (loop for j from 1 to degree collect (aref knots (+ i j))))))))

;;; What ENTMAKE makes of the groups of a SPLINE: probes/sunset/probe-curves-offset.lsp, -2.lsp.

(defun %as-made-spline (data)
  "The groups DATA of a SPLINE given to ENTMAKE as the products keep them: the knots are repeated at the ends, and
the flags say what the points are, not what was given. NIL when the points and the knots do not go together."
  (let ((points (%group-values data 10)))
    (if (null points)
        data
        (let ((form (%data-spline-form data)))
          (when (and form (every #'<= (sf-knots form) (subseq (sf-knots form) 1)))
            (multiple-value-bind (from to) (%spline-ends form)
              (when (< from to)
                (let* ((knots (coerce (sf-knots form) 'list)) (given (%group data 70 0))
                       (clamped (and (= from (first knots)) (= to (first (last knots))))))
                  (unless clamped
                    (multiple-value-bind (new-knots controls) (%spline-piece form from to)
                      (setf data (%with-spline-lists data new-knots
                                                     (mapcar (lambda (c) (%v* (/ (fourth c)) (subseq c 0 3))) controls)
                                                     (and (sf-rational form) (mapcar #'fourth controls))))
                      (setf points (%group-values data 10))))
                  (when (and (integerp given) (logtest 2 given) (not clamped))
                    (clautolisp.autolisp-runtime:report-vendor-divergence
                     "entity-group" nil "for a periodic SPLINE knots that are not repeated"
                     "the flags stay 11" "the flags are 9"))
                  (when (integerp given)
                    (let ((points (mapcar #'%3d points)))
                      (setf data
                            (%put-group data 70
                                        (logior (logandc2 given 31)
                                                (if (< (%vlen (%v- (first points) (first (last points)))) 1d-9) 1 0)
                                                (if (and (logtest 2 given) (not clamped) (not (%bricscad-p))) 2 0)
                                                (if (sf-rational form) 4 0)
                                                (%spline-plane-flags points))))))
                    (if (and (integerp given) (not (logtest 8 (%group data 70 0))))
                        (remove 210 data :key #'car)
                        data)))))))))

(defun %spline-plane-flags (points)
  "8 for a SPLINE in a plane, and 16 for a straight one."
  (cond ((%straight-points-p points) 24)
        ((nth-value 2 (clautolisp.autolisp-host:spline-curve
                       (append '((71 . 1)) (loop for i from -1 to (length points) collect (cons 40 (float i 1d0)))
                               (mapcar (lambda (p) (cons 10 p)) points))))
         8)
        (t 0)))

(defun %with-spline-lists (data knots controls weights)
  "The groups DATA of a SPLINE with other KNOTS, CONTROLS and WEIGHTS."
  (let ((rest (remove-if (lambda (pair) (member (car pair) '(40 41 10))) data))
        (at (position-if (lambda (pair) (member (car pair) '(40 41 10))) data)))
    (setf rest (%put-groups rest 72 (length knots) 73 (length controls)))
    (let ((at (min (- at (count-if (lambda (pair) (member (car pair) '(40 41 10))) data :end at)) (length rest))))
      (append (subseq rest 0 at)
              (mapcar (lambda (knot) (cons 40 knot)) knots)
              (mapcar (lambda (weight) (cons 41 weight)) weights)
              (mapcar (lambda (point) (cons 10 point)) controls)
              (nthcdr at rest)))))

(defun %spline-tail (form at-end place)
  "The control points after the end of the spline, up to PLACE, going away from it."
  (multiple-value-bind (point first second) (%spline-end-derivatives form at-end)
    (multiple-value-bind (from to) (%spline-ends form)
      (let ((h (- place (if at-end to from))) (degree (sf-degree form)))
        (loop for k from 1 to degree
              collect (append (%v+ point (%v+ (%v* (/ (* k h) degree) first)
                                              (if (= 1 degree)
                                                  (list 0 0 0)
                                                  (%v* (/ (* k (1- k) h h 0.5d0) (* degree (1- degree))) second))))
                              (list 1.0d0)))))))

(defun %spline-part (entity from to)
  "The data of the SPLINE ENTITY between two parameters, which can be past its ends. It has no fit points any more."
  (let* ((form (%spline-form entity)) (degree (sf-degree form)) (data (entity-handle-data entity)))
    (multiple-value-bind (low high) (%spline-ends form)
      (multiple-value-bind (knots controls) (%spline-piece form (max low from) (min high to))
        (when (< to low) (setf knots '() controls '()))
        (when (< high to)
          (setf controls (append controls (%spline-tail form t to))
                knots (append (butlast knots) (make-list (1+ degree) :initial-element to))))
        (when (< from low)
          (setf controls (append (reverse (%spline-tail form nil from)) controls)
                knots (append (make-list (1+ degree) :initial-element from) (rest knots))))
        (append (loop for (code . value) in data
                      unless (member code '(12 13 40 41 10 11 44))
                        collect (cons code (case code
                                             (70 (logandc2 value 3)) (72 (length knots)) (73 (length controls)) (74 0)
                                             (t value))))
                (loop for knot in knots collect (cons 40 (%num knot)))
                (when (sf-rational form) (loop for control in controls collect (cons 41 (%num (fourth control)))))
                (loop for control in controls
                      collect (cons 10 (mapcar (lambda (x) (%num (/ x (fourth control)))) (subseq control 0 3)))))))))

(defun %spline-closed-p (form)
  (multiple-value-bind (from to) (%spline-ends form)
    (< (%vlen (%v- (%spline-point form from) (%spline-point form to))) 1d-9)))

;;; --- where a curve that is a function of a number meets others -------------------------------------------------

(defun %root-between (function low high)
  "Where FUNCTION, which changes its sign between LOW and HIGH, is 0."
  (let ((below (minusp (funcall function low))))
    (loop repeat 100
          for middle = (/ (+ low high) 2)
          until (or (= middle low) (= middle high))
          do (if (eq below (minusp (funcall function middle))) (setf low middle) (setf high middle)))
    (/ (+ low high) 2)))

(defun %samples (low high count) (loop for i from 0 to count collect (+ low (* (- high low) (/ i count)))))

(defun %spline-samples (form)
  "Parameters that are near enough to each other, 32 for each piece."
  (multiple-value-bind (from to) (%spline-ends form)
    (let ((knots (remove-duplicates (loop for knot across (sf-knots form) when (<= from knot to) collect knot))))
      (append (loop for (a b) on knots while b append (butlast (%samples a b 32))) (list to)))))

(defun %crossings-with-curve (at samples curve)
  "The numbers between SAMPLES where the function AT meets the simple curve CURVE of intersect.lisp."
  (flet ((flat (u) (let ((point (funcall at u))) (list (first point) (second point) 0.0d0))))
    (let ((side (if (eq :line (iw-curve-shape curve))
                    (lambda (u) (%iw-cross2 (iw-curve-direction curve) (%iw- (flat u) (iw-curve-origin curve))))
                    (let ((implicit (%iw-implicit curve))) (lambda (u) (funcall implicit (flat u)))))))
      (loop for (u v) on samples
            for a = (funcall side u) then b
            for b = (and v (funcall side v))
            for root = (cond ((zerop a) u) ((and b (minusp (* a b))) (%root-between side u v)))
            when (and root (%iw-key curve (flat root))) collect root))))

(defun %crossings-with-path (at samples other other-samples)
  "The numbers between SAMPLES where the function AT meets the function OTHER between OTHER-SAMPLES."
  (let ((mine (loop for u in samples collect (cons u (%xy (funcall at u)))))
        (theirs (loop for v in other-samples collect (cons v (%xy (funcall other v))))) (roots '()))
    (loop for ((u . p) (u2 . p2)) on mine while u2
          do (loop for ((v . q) (v2 . q2)) on theirs while v2
                   do (let* ((r (%v- p2 p)) (s (%v- q2 q)) (way (%v- q p)) (cross (%iw-cross2 r s)))
                        (unless (zerop cross)
                          (let ((x (/ (%iw-cross2 way s) cross)) (y (/ (%iw-cross2 way r) cross)))
                            (when (and (<= 0 x 1) (<= 0 y 1))
                              (let ((root (%meet-near at (+ u (* x (- u2 u))) (* 1d-3 (- u2 u))
                                                      other (+ v (* y (- v2 v))) (* 1d-3 (- v2 v)))))
                                (when root (push root roots)))))))))
    (nreverse roots)))

(defun %meet-near (at u du other v dv)
  "The number near U where AT is the point that OTHER has near V, by the method of Newton; DU and DV are small steps."
  (loop repeat 30
        do (let* ((p (%xy (funcall at u))) (q (%xy (funcall other v))) (gap (%v- q p)))
             (when (< (%vlen gap) 1d-12) (return u))
             (let* ((r (%v* (/ 0.5d0 du) (%v- (%xy (funcall at (+ u du))) (%xy (funcall at (- u du))))))
                    (s (%v* (/ 0.5d0 dv) (%v- (%xy (funcall other (+ v dv))) (%xy (funcall other (- v dv))))))
                    (cross (%iw-cross2 r s)))
               (when (zerop cross) (return nil))
               (incf u (/ (%iw-cross2 gap s) cross))
               (incf v (/ (%iw-cross2 gap r) cross))))
        finally (return (and (< (%vlen (%v- (%xy (funcall at u)) (%xy (funcall other v)))) 1d-8) u))))

(defun %crossings (host at samples edge extended)
  "The numbers between SAMPLES where the function AT meets EDGE, a curve in the plane of the screen."
  (if (eq :spline (entity-handle-kind edge))
      (let ((form (%spline-form edge)))
        (when form
          (%crossings-with-path at samples (lambda (v) (%spline-point form v)) (%spline-samples form))))
      (loop for curve in (handler-case (entity-intersection-curves host edge extended)
                           (clautolisp.autolisp-runtime:autolisp-runtime-error () '()))
            append (%crossings-with-curve at samples curve))))

(defun %spline-place (entity point)
  "The parameter of the point of the SPLINE that is nearest to POINT."
  (let* ((form (%spline-form entity)) (point (%xy point)) (best nil) (least nil) (samples (%spline-samples form)))
    (labels ((at (u) (%xy (%spline-point form u))) (far (u) (%distance-2d (at u) point)))
      (loop for u in samples for distance = (far u)
            when (or (null least) (< distance least)) do (setf least distance best u))
      ;; by the golden section between its neighbours
      (let* ((i (position best samples)) (low (nth (max 0 (1- i)) samples)) (high (or (nth (1+ i) samples) best))
             (part (/ (- (sqrt 5d0) 1) 2)))
        (loop repeat 60
              for a = (- high (* part (- high low))) for b = (+ low (* part (- high low)))
              do (if (< (far a) (far b)) (setf high b) (setf low a)))
        (let ((found (/ (+ low high) 2)))
          ;; a corner, an end or a knot stays exact
          (cond ((<= least (+ (far found) 1d-12)) best) (t found)))))))

;;; --- the edges -----------------------------------------------------------------------------------------------

(defvar *insert-parts* nil
  "NIL when the frames of the texts in an insert are edges, :CURVES when not, :TEXTS for the texts themselves and nothing
else.")

(defun %insert-part-edges (host part)
  (let ((kind (entity-handle-kind part)))
    (cond ((or (null *insert-parts*) (eq :insert kind)) (%edge-curves host part))
          ((member kind '(:text :mtext)) (and (eq :texts *insert-parts*) (list part)))
          ((member kind '(:attdef)) '())
          ((eq :curves *insert-parts*) (%edge-curves host part)))))

(defun %insert-edges (host entity)
  "The curves of the block of the INSERT ENTITY where it shows them, in every row and column."
  (let* ((data (entity-handle-data entity)) (name (%group data 2)) (angle (%num (%group data 50 0.0d0)))
         (parts (loop for handle in (%block-entity-handles host name)
                      for part = (cador-find-entity-by-handle host handle)
                      when part append (%insert-part-edges host part))))
    (loop for row from 0 below (max 1 (%group data 71 1))
          append (loop for column from 0 below (max 1 (%group data 70 1))
                       append (let* ((x (* column (%num (%group data 44 0.0d0)))) (y (* row (%num (%group data 45 0.0d0))))
                                     (shift (list (- (* x (cos angle)) (* y (sin angle)))
                                                  (+ (* x (sin angle)) (* y (cos angle))) 0.0d0))
                                     (placed (if (and (zerop x) (zerop y))
                                                 data
                                                 (%put-group (copy-tree data) 10 (%v+ (%3d (%group data 10)) shift)))))
                                (multiple-value-bind (motion similar) (%insert-motion host placed)
                                  (loop for part in parts
                                        for squeezed = (and (not similar) (member (entity-handle-kind part) '(:circle :arc)))
                                        for groups = (entity-handle-data part)
                                        collect (%made-entity entity (if squeezed :ellipse (entity-handle-kind part))
                                                              (if squeezed
                                                                  (%squeezed-circle groups motion)
                                                                  (%moved-groups host groups motion))))))))))

(defun %edge-curves (host entity)
  "The curves that ENTITY is as an edge."
  (case (entity-handle-kind entity)
    (:insert (%insert-edges host entity))
    (:mline (%mline-lines entity))
    (:polyline (let ((twin (%old-polyline-twin host entity))) (and twin (list twin))))
    ((:solid :trace)
     (%report-edit-option "a SOLID or a TRACE for an edge" "it is no edge" "its sides are edges")
     (when (%command-bricscad-p)
       (let ((corners (loop for code in '(10 11 13 12)
                            for corner = (%entity-group-value entity code) when corner collect (%3d corner))))
         (loop for (a b) on (append corners (list (first corners))) while b
               when (< 0 (%distance-2d a b)) collect (%made-line entity a b)))))
    ((:text :mtext :attdef) (%text-frame host entity))
    (t (list entity))))

(defun %text-frame (host entity)
  "The sides of the frame that a text is as an edge: a quarter of its height around the ink; around an MTEXT, and what
it was given for its width, a third on AutoCAD."
  (let* ((bricscad (%command-bricscad-p)) (kind (entity-handle-kind entity))
         (corners (case kind
                    (:mtext
                     (%report-edit-option "an MTEXT for an edge" "its frame has its width and a third of its height more"
                                          "its frame has the width of its text and a quarter of its height more")
                     (%mtext-corners entity :margin (if bricscad 1/4 1/3) :as-ink bricscad))
                    (:attdef
                     (%report-edit-option "an ATTDEF for an edge" "it is no edge" "its frame is an edge")
                     (and bricscad (%text-corners entity :bricscad t :margin 1/4)))
                    (t (%text-corners entity :bricscad t :margin 1/4))))
         (motion (and corners (not (eq :mtext kind)) (%plane-axes (%3d (or (%entity-group-value entity 210) '(0 0 1)))))))
    (declare (ignore host))
    (when corners
      (destructuring-bind (a b d c) (if motion (mapcar (lambda (corner) (%plane->world motion corner)) corners) corners)
        (loop for (from to) on (list a b c d a) while to collect (%made-line entity from to))))))
