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

(defun %mline-gaps (vertex)
  "Where each line of an MLINE begins and ends after VERTEX, ((START END) ...) along it from the miter; END may be NIL."
  (loop for tail on vertex
        when (eql 74 (car (first tail)))
          collect (let ((numbers (loop for (code . value) in (rest tail) while (eql 41 code) collect (%num value))))
                    (list (or (second numbers) 0.0d0) (third numbers)))))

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

(defun %mline-line-place (host entity from way distance near)
  "How far from the point FROM, along the unit vector WAY, the line of an MLINE at DISTANCE to the left meets the cutting curve
that is nearest to NEAR, also a distance along it; NEAR itself when there is none."
  (let* ((base (%v+ from (%v* distance (list (- (second way)) (first way) 0.0d0))))
         (line (%flat-copy (%made-line entity base (%v+ base (%v* (if (< (abs near) 1d-6) 1 near) way))))) (best near) (least nil))
    (dolist (curve *cutting-curves* best)
      (dolist (point (%points-in-common host line curve 1))
        (let* ((place (%dot-product (%v- (%3d point) base) way)) (gap (abs (- place near))))
          (when (or (null least) (< gap least)) (setf least gap best place)))))))

(defun %mline-part (host entity from to)
  "The data of the MLINE ENTITY between two places, which may be past its ends. Each line begins and ends where the edge meets
it. AutoCAD puts the vertex where the longest line ends, and leaves the group 10; BricsCAD puts it in the middle."
  (%report-edit-option "TRIM or EXTEND of an MLINE" "the vertex is at the end of the longest line, and the group 10 stays"
                       "the vertex is on the edge, and the group 10 is the new start")
  (multiple-value-bind (head vertices) (%mline-parts (entity-handle-data entity))
    (let* ((vertices (coerce vertices 'vector)) (last-place (1- (length vertices))) (bricscad (%command-bricscad-p))
           (places (append (list from) (loop for k from (max 1 (1+ (floor from))) below (min to last-place) collect k) (list to)))
           (longer (or (< from 0) (< last-place to))))
      (labels ((point (i) (%3d (%group (aref vertices i) 11)))
               (segment (place) (max 0 (min (1- last-place) (floor place))))
               (way (i) (%vunit (%v- (point (1+ i)) (point i))))
               (distances (i)
                 (let* ((way (way i)) (vertex (aref vertices i))
                        (part (%dot-product (%3d (%group vertex 13)) (list (- (second way)) (first way) 0.0d0))))
                   (mapcar (lambda (distance) (* distance part)) (%mline-distances vertex))))
               (along (i place) (* (- place i) (%vlen (%v- (point (1+ i)) (point i)))))
               (offsets (i)
                 ;; how far along the way the miter of the vertex I is, for each line
                 (let ((part (%dot-product (%3d (%group (aref vertices i) 13)) (way i))))
                   (mapcar (lambda (distance) (* distance part)) (%mline-distances (aref vertices i)))))
               (old-ends (i)
                 ;; where the lines ended, that were cut before
                 (loop for (start end) in (%mline-gaps (aref vertices i)) for offset in (offsets i)
                       collect (if end (+ offset end (if bricscad (min 0 start) 0)) (along i (1+ i)))))
               (ends (i place)
                 ;; how far from the vertex I each line is cut near PLACE, and where the vertex goes
                 (let* ((near (along i place))
                        (cuts (mapcar (lambda (distance) (%mline-line-place host entity (point i) (way i) distance near)) (distances i))))
                   (values cuts near)))
               (lines (distances starts lengths counts)
                 (loop for distance in distances for start in starts for length in lengths for count in counts
                       append (append (list (cons 74 count) (cons 41 (%num distance)))
                                      (when (< 1 count) (list (cons 41 (%num start))))
                                      (when (< 2 count) (list (cons 41 (%num length))))
                                      (list (cons 75 0)))))
               (vertex-groups (place-point way next-way)
                 (list (cons 11 (mapcar #'%num place-point)) (cons 12 next-way)
                       (cons 13 (mapcar (lambda (x) (if (zerop x) 0.0d0 (%num x))) (list (- (second way)) (first way) 0.0d0))))))
        (let ((new '()) (start-point nil))
          (loop for (place next) on places
                for i = (segment place)
                for start-cut = (and (= place from) (/= 0 from))
                for end-cut = (and next (= next to) (/= to last-place))
                do (cond
                     ((null next)
                      (if (= to last-place)
                          (push (aref vertices last-place) new)
                          (let ((i (max 0 (min (1- last-place) (1- (ceiling to))))))
                            (multiple-value-bind (cuts near) (ends i to)
                              (let* ((far (reduce #'max cuts)) (at (if bricscad near far)))
                                (push (append (vertex-groups (%v+ (point i) (%v* at (way i))) (way i)
                                                             (if bricscad (way i) (%3d (%group (aref vertices (1+ i)) 12))))
                                              (lines (distances i) (mapcar (constantly 0.0d0) cuts) cuts
                                                     (mapcar (lambda (cut) (if (and longer (not bricscad) (< (- far cut) 1d-9)) 2 1))
                                                             cuts)))
                                      new))))))
                     ((not (or start-cut end-cut)) (push (aref vertices place) new))
                     (t
                      (let* ((distances (if start-cut (distances i) (%mline-distances (aref vertices i))))
                             (begins (if start-cut (ends i place) (mapcar #'+ (offsets i) (mapcar #'first (%mline-gaps (aref vertices i))))))
                             ;; the lines are measured from the vertex, or from their point on its miter
                             (origins (if start-cut
                                          (mapcar (constantly (if bricscad (along i place) (reduce #'min begins))) begins)
                                          (offsets i)))
                             (starts (mapcar #'- begins origins))
                             (finishes (if end-cut (ends i to) (old-ends i)))
                             (far (reduce #'max finishes))
                             (counts (mapcar (lambda (finish)
                                               (cond (bricscad 3) ((not end-cut) 2) ((and longer (< (- far finish) 1d-9)) 2) (t 3)))
                                             finishes))
                             (lengths (mapcar (lambda (finish start origin) (- finish origin (if bricscad (min 0 start) 0)))
                                              finishes starts origins))
                             (groups (if start-cut
                                         (vertex-groups (%v+ (point i) (%v* (first origins) (way i))) (way i) (way i))
                                         (ldiff (aref vertices i) (member 74 (aref vertices i) :key #'car)))))
                        (when start-cut (setf start-point (cdr (first groups))))
                        (push (append groups (lines distances starts lengths counts)) new)))))
          (setf new (nreverse new) head (%put-group (copy-tree head) 72 (length new)))
          (when (and bricscad start-point) (setf head (%put-group head 10 (copy-list start-point))))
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
  "(values POINT FIRST SECOND) at an end of a spline: the derivatives of the curve, with its weights."
  (multiple-value-bind (from to) (%spline-ends form)
    (let* ((u (if at-end to from)) (span (%spline-span form u)) (degree (sf-degree form))
           (a (aref (sf-knots form) span)) (b (aref (sf-knots form) (1+ span))) (h (- b a)))
      (flet ((at (&rest others)
               (%blossom form span (append others (make-list (- degree (length others)) :initial-element u))))
             (mix (scale &rest terms)
               ;; the sum of TERMS, each a factor and (X Y Z W)
               (mapcar (lambda (x) (* scale x))
                       (reduce (lambda (a b) (mapcar #'+ a b))
                               (loop for (factor point) on terms by #'cddr
                                     collect (mapcar (lambda (x) (* factor x)) point))))))
        (let* ((point (at)) (weight (fourth point))
               (first (mix (/ degree h) 1 (at b) -1 (at a)))
               (second (if (< degree 2)
                           (list 0.0d0 0.0d0 0.0d0 0.0d0)
                           (mix (/ (* degree (1- degree)) (* h h)) 1 (at b b) -2 (at a b) 1 (at a a))))
               (place (%v* (/ weight) (subseq point 0 3)))
               (speed (%v* (/ weight) (%v- (subseq first 0 3) (%v* (fourth first) place)))))
          (values place speed
                  (%v* (/ weight) (%v- (subseq second 0 3)
                                       (%v+ (%v* (* 2 (fourth first)) speed) (%v* (fourth second) place))))))))))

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
  (let ((points (%group-values data 10)) (weights (%group-values data 41)))
    (when (and points weights (not (logtest 4 (let ((flags (%group data 70 0))) (if (integerp flags) flags 0)))))
      (when (notevery (lambda (weight) (= weight (first weights))) weights)
        (%report-entity-group "SPLINE" "weights, and flags (70) without 4" "the weights are dropped" "the weights are kept"))
      (unless (%bricscad-p)
        (setf data (remove 41 data :key #'car))))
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
  "The control points after the end of the spline, up to PLACE, going away from it. They have the weight of the end."
  (multiple-value-bind (point first second) (%spline-end-derivatives form at-end)
    (multiple-value-bind (from to) (%spline-ends form)
      (let* ((h (- place (if at-end to from))) (degree (sf-degree form)) (controls (sf-controls form))
             (weight (fourth (aref controls (if at-end (1- (length controls)) 0)))))
        (loop for k from 1 to degree
              collect (append (%v* weight
                                   (%v+ point (%v+ (%v* (/ (* k h) degree) first)
                                                   (if (= 1 degree)
                                                       (list 0 0 0)
                                                       (%v* (/ (* k (1- k) h h 0.5d0) (* degree (1- degree))) second)))))
                              (list weight)))))))

(defun %fitted-spline-flags (entity)
  "The flags 256 and 1024 that a SPLINE made through points has after EXTEND, and on AutoCAD after BREAK."
  (if (logtest 1024 (%group (entity-handle-data entity) 70 0)) 1280 0))

(defun %with-spline-parts-joined (entity before after)
  "The data of a closed SPLINE that begins at the place AFTER, goes over its start, and ends at the place BEFORE."
  (multiple-value-bind (low high) (%spline-ends (%spline-form entity))
    (let* ((degree (sf-degree (%spline-form entity)))
           (one (%data-spline-form (%spline-part entity after high))) (two (%data-spline-form (%spline-part entity low before)))
           (ratio (/ (fourth (aref (sf-controls one) (1- (length (sf-controls one))))) (fourth (aref (sf-controls two) 0))))
           (controls (append (coerce (sf-controls one) 'list)
                             (mapcar (lambda (point) (mapcar (lambda (x) (* ratio x)) point)) (rest (coerce (sf-controls two) 'list)))))
           (knots (append (butlast (coerce (sf-knots one) 'list))
                          (loop for knot in (nthcdr (1+ degree) (coerce (sf-knots two) 'list)) collect (+ knot (- high low))))))
      (%with-spline-lists (%spline-part entity after high) (mapcar #'%num knots)
                          (mapcar (lambda (point) (mapcar (lambda (x) (%num (/ x (fourth point)))) (subseq point 0 3))) controls)
                          (and (sf-rational (%spline-form entity)) (mapcar (lambda (point) (%num (fourth point))) controls))))))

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
          (setf controls (append (reverse (%spline-tail form nil from)) controls))
          ;; AutoCAD makes the weight of the start 1 then
          (unless (%command-bricscad-p)
            (let ((weight (fourth (first controls))))
              (setf controls (mapcar (lambda (point) (mapcar (lambda (x) (/ x weight)) point)) controls))))
          (setf
           knots (append (make-list (1+ degree) :initial-element from) (rest knots))))
        (append (loop for (code . value) in data
                      unless (member code '(12 13 40 41 10 11 44))
                        collect (cons code (case code
                                             (70 (logior (logand value 28) (if (or (< high to) (< from low)) (%fitted-spline-flags entity) 0))) (72 (length knots)) (73 (length controls)) (74 0)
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
